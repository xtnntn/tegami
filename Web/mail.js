'use strict';
let page={},letters=[],drafts={},selected,reference,openingItem;
let view='home',filter='all',fromList=false,listY=0,current=0,key='',sealed=false;
let saving=Promise.resolve(),busy=false,dirty=false,revision=0,finishing=null;
const paper=$('paper'),fields=Array.from(paper.querySelectorAll('textarea,input'));
const list=$('register'),sample=$('sample');
const editing=()=>view==='reply'||view==='new';
const draftKey=()=>key;
const visibleLetters=()=>letters.filter(l=>filter==='all'||l.received===(filter==='in'));
const previousSent=()=>letters.slice(letters.indexOf(selected)+1).find(l=>!l.received);
const incoming=()=>letters.find(l=>l.unread)||letters.find(l=>l.received);
const outgoing=()=>letters.find(l=>!l.received);
function postalMark(node,status){
 if(node.dataset.state===status)return;
 node.dataset.state=status;
 node.textContent=status;
 const icon={未拆:'sealed',草稿:'drafts',已寄出:'envelope',运输中:'travelling',已送达:'delivered'}[status];
 if(icon){
  const c=document.createElement('canvas');
  c.className='icon';c.dataset.icon=icon;c.setAttribute('aria-hidden','true');node.prepend(c)
 }
}
function updateDelivery(){
 const item=reference||selected;
 $('delivery').hidden=item.received;
 postalMark($('delivery'),item.status)
}
function pauseRoute(){
 $('outgoing').classList.toggle('paused',document.hidden||!!opening||active)
}
function showRoute(item){
 const route=$('outgoing');
 route.hidden=!item;
 if(!item)return;
 const letter=route.querySelector('.traveller');
 // Finish the current drift from its visible position while the outer group lands.
 const landing=route.dataset.state==='运输中'&&item.status==='已送达'&&!reduce.matches;
 const transform=landing?getComputedStyle(letter).transform:'none';
 route.dataset.state=item.status;
 if(transform!=='none')letter.animate([{transform},{transform:'none'}],{duration:340,easing:'ease-out'});
 if($('postStatus').textContent!==item.status)$('postStatus').textContent=item.status;
 route.title='查看寄件　'+item.stamp;
 route.setAttribute('aria-label','查看最近寄件，'+item.stamp+'，'+item.status);
 pauseRoute()
}
document.addEventListener('visibilitychange',pauseRoute);
function failure(e){
 $('error').textContent=String(e.message||e);
 $('error').hidden=false;
 if(document.querySelector('dialog[open]'))document.querySelector('dialog[open]').close()
}
$('error').onclick=()=>$('error').hidden=true;
addEventListener('unhandledrejection',e=>failure(e.reason));
function bridge(msg){
 if(window.tegami)return window.tegami.post(msg);
 return window.webkit.messageHandlers.post.postMessage(typeof msg==='string'?msg:JSON.stringify(msg)).then(JSON.parse)
}
function update(data){
 page=data;
 const old=new Map(letters.map(l=>[l.id,l]));
 letters=data.letters.map((l,i)=>{
  const [year,month,day]=l.stamp.slice(0,10).split('-').map(Number);
  return Object.assign(old.get(l.id)||{scroll:0},l,{year,month,day,kind:l.received?'来信':'寄件',number:data.letters.length-i})
 });
 const keep=drafts[key];
 drafts=Object.fromEntries(data.drafts.map(d=>[d.key,d]));
 if(editing()&&dirty){if(keep)drafts[key]=keep;else delete drafts[key]}
 $('home').hidden=!data.address;
 if(!editing())$('switch').hidden=!data.address;
 $('new').hidden=!letters.some(l=>l.received&&!l.unread);
 const provider=!data.models?'':data.configured?new URL(data.models.baseURL).host+' · '+data.models.model+(data.models.overrides?'（部分任务另设）':''):'请检查模型配置';
 $('usage').textContent=(provider?provider+'\n':'')+'今日模型调用 '+data.used+' / '+data.limit+' 次，已统计 '+data.tokens+' 词元。'+(data.missing?'\n另有 '+data.missing+' 次用量未返回。':'');
 $('problem').textContent=data.issue;
 $('issue').textContent=data.issue;
 if(view==='home')homePage();
 if(view==='history'){listY=list.scrollTop;renderIndex()}
 if(view==='read'||view==='reply')updateDelivery();
 redrawMarks()
}
async function change(op,params={}){
 const data=await bridge({op,...params});
 update(data);
 return data
}
const placeFields=[$('country'),$('region'),$('city')];
const originScope=()=>placeFields.map(f=>f.value).filter(Boolean);
let locationList='';
function renderPlaces(resetFrom=3){
 const paths=page.locations||[];
 let options=paths;
 const keys=['country','region','id'];
 const placeholders=['交给缘分','不限地区','不限城市'];
 placeFields.forEach((field,i)=>{
  const values=new Map(options.map(p=>[p[keys[i]],p.labels[i]]));
  field.disabled=i>0&&!placeFields[0].value;
  const selected=!field.disabled&&i<resetFrom&&values.has(field.value)?field.value:'';
  field.replaceChildren(new Option(placeholders[i],''));
  if(!field.disabled)for(const [key,label] of values)field.add(new Option(label,key));
  field.value=selected;
  if(selected)options=options.filter(p=>p[keys[i]]===selected)
 });
 const depth=originScope().length;
 if(!options.length){$('range').textContent='暂时没有可选城市';return}
 const prefix=depth?options[0].labels[depth-1]+' · ':'';
 $('range').textContent=depth===3?options[0].labels.filter((s,i,a)=>i!==1||s!==a[2]+'市').join(' · '):
  prefix+(options.length===1?'目前仅开放'+options[0].labels[2]:'从 '+options.length+' 座城市中随机相遇')
}
placeFields.forEach((field,i)=>field.onchange=()=>{
 // Knowing the city is enough. Resolve its parent before submitting the full path.
 if(field.id==='city'&&field.value){
  const path=page.locations.find(p=>p.country===$('country').value&&p.id===field.value);
  if(path)$('region').value=path.region
 }
 renderPlaces(i+1)
});
function homePage(){
 const item=incoming(),out=outgoing();
 $('welcome').hidden=!!item;
 $('open').hidden=!item;
 if(item){
  const unread=letters.filter(l=>l.unread).length;
  $('open').querySelector('span').textContent=item.unread?(unread>1?'拆信 · '+unread+' 封未拆':'拆信'):'重读来信';
  $('postdate').textContent=item.postedFrom+'寄出　'+item.month+' 月 '+item.day+' 日 '+item.stamp.slice(11);
  $('postdate').dateTime=item.stamp.replace(' ','T');
  $('postdate').title=item.postedFrom+'当地时间　'+item.stamp;
  $('envelope').dataset.stamp=item.stamp;
  $('envelope').dataset.unread=String(item.unread)
 }
 $('historyLink').hidden=!page.address;
 $('issue').hidden=!page.issue;
 $('account').hidden=!page.address;
 $('account').textContent='通信地址　〒 '+page.address;
 $('inbox').classList.toggle('hasPost',!!out);
 showRoute(out);
 $('onboard').hidden=$('disclosure').hidden=!!page.address;
 const regional=Array.isArray(page.locations);
 $('origin').hidden=!!page.address||!regional;
 const available=JSON.stringify(page.locations);
 if(!page.address&&available!==locationList)renderPlaces();
 locationList=available;
 $('headline').textContent=page.address?'你的通信地址已经登记在邮局。':regional?'你希望收到从哪里寄来的信？':'登记一处通信地址';
 $('notice').textContent=page.address?'或许，有人会给你写信。':!page.configured?'请先打开模型配置，填写你的服务地址和模型信息。':regional?'她在当地长大，现在也住在那里。信件以中文呈现。':'配置已就绪。登记后，邮局会为你分配一个信箱。';
 $('configure').textContent=page.configured?'查看模型配置':'打开模型配置';
 $('enroll').disabled=!page.configured||(regional&&!page.locations.length);
 if(!item){
  const p=fitDrawing($('station'),330,222);
  if(p)stationery(p)
 }
}
function renderIndex(){
 const records=visibleLetters();
 $('total').textContent=records.length+' 封';
 for(const b of $('filters').children)b.setAttribute('aria-pressed',String(filter===b.dataset.filter));
 list.replaceChildren();
 let month='';
 if(!records.length)list.textContent='还没有信件。';
 for(const item of records){
  const label=item.year+' 年 '+item.month+' 月';
  if(month!==label){
   month=label;const h=document.createElement('h3');h.textContent=label;list.append(h)
  }
  const row=document.createElement('button');row.className='entry';row.dataset.id=item.id;
  const status=item.received?(item.unread?'未拆':drafts['reply'+item.id]?'草稿':''):item.status;
  row.innerHTML='<time></time><canvas class="icon" aria-hidden="true"></canvas><span class="kind"></span><span class="position"></span><span class="post"></span><i class="arrow"></i>';
  const hour=document.createElement('span');
  hour.className='hour';hour.textContent=item.stamp.slice(11);
  row.children[0].append(item.day+' 日',hour);
  row.children[0].dateTime=item.stamp.replace(' ','T');
  row.children[1].dataset.icon=item.received?'envelope':'pen';
  row.children[2].textContent=item.received?item.postedFrom+'来信':item.kind;
  row.children[3].textContent='第 '+item.number+' 封';
  postalMark(row.children[4],status);
  row.onclick=()=>readLetter(item,true);list.append(row)
 }
 list.scrollTop=listY
}
async function readLetter(item,inHistory){
 if(!item||busy)return;
 busy=true;
 try{
  if(item.unread)await change('read',{id:item.id});
  selected=item;fromList=inHistory;show('read')
 }finally{busy=false}
}
function readHeader(){
 const item=reference||selected,group=visibleLetters(),k=group.indexOf(selected);
 $('lookup').hidden=view!=='reply'||!previousSent();
 $('lookupLabel').hidden=!!reference;
 $('backLabel').hidden=!reference;
 $('lookup').title=reference?'回到原信，继续写（Esc）':'查阅上次寄出（Alt + R）';
 $('letterKind').textContent=item.kind;
 $('stamp').textContent=(item.received?item.postedFrom+'　':'')+item.stamp;
 $('stamp').dateTime=item.stamp.replace(' ','T');
 $('stamp').title=item.received?item.postedFrom+'当地时间':'寄信地当地时间';
 updateDelivery();
 displayText(item);
 sample.scrollTop=item.scroll;
 $('reply').hidden=!item.received||view==='reply';
 $('pager').hidden=view==='reply'||!fromList;
 $('older').disabled=k>=group.length-1;
 $('newer').disabled=k<=0;
 $('older').onclick=()=>readLetter(group[k+1],true);
 $('newer').onclick=()=>readLetter(group[k-1],true);
 $('returnLabel').textContent=fromList?'全部信件':'信箱';
 $('return').querySelector('canvas').dataset.icon=fromList?'archive':'envelope'
}
sample.onscroll=()=>{if(view==='read'||view==='reply')(reference||selected).scroll=sample.scrollTop};
function toggleReference(){
 if(view!=='reply'||$('lookup').hidden)return;
 (reference||selected).scroll=sample.scrollTop;
 reference=reference?null:previousSent();
 readHeader();
 if(!reference)focusField(fields[current],paper.scrollTop)
}
function historyPage(){
 show('history');
 if(fromList&&selected){
  const row=list.querySelector('[data-id="'+selected.id+'"]');
  if(row)row.focus({preventScroll:true})
 }
}
function stash(){
 if(!editing())return saving;
 const d=fields[current],values=fields.map(f=>f.value);
 const draft={key,values,current,start:d.selectionStart,end:d.selectionEnd,direction:d.selectionDirection||'none',scroll:paper.scrollTop,sealed};
 const empty=!values.some(v=>v.trim());
 if(empty)delete drafts[key];else drafts[key]=draft;
 $('seal').disabled=empty;
 $('discard').disabled=empty;
 dirty=true;
 const gen=++revision;
 $('local').textContent='保存中';
 saving=bridge({op:'save',draft}).then(()=>{
  if(gen===revision){dirty=false;$('local').textContent=empty?'本机草稿':'已存本机'}
 });
 saving.catch(e=>{if(gen===revision){$('local').textContent='未保存';failure(e)}});
 return saving
}
window.flushDraft=()=>finishing|| (editing()?stash():saving);
paper.addEventListener('input',stash);
function show(v){
 reference=null;
 if(view==='history')listY=list.scrollTop;
 view=v;
 const home=v==='home',edit=editing(),pair=v==='reply';
 $('inbox').hidden=!home;$('letter').hidden=home||v==='history';$('archive').hidden=v!=='history';
 $('historyLink').hidden=!(home||v==='read'&&!fromList);$('top').hidden=edit;$('switch').hidden=edit||!page.address;
 for(const id of ['account','issue'])$(id).hidden=!home;
 $('home').setAttribute('aria-current',String(!edit));
 if(v==='history')renderIndex();
 else if(home)homePage();
 else{
  $('letter').className=pair?'pair':edit?'alone':'solo';
  document.querySelector('.original').hidden=v==='new';document.querySelector('.response').hidden=!edit;
  if(v==='read'||pair)readHeader();
  if(edit){
   $('title').textContent=pair?'回信':'写信';
   $('replyAnchor').hidden=!pair;
   $('replyAnchor').textContent=pair?selected.month+' 月 '+selected.day+' 日的来信':'';
   sealed=!!drafts[key]?.sealed;
   restore(v);
   $('local').textContent=drafts[key]?'已存本机':'本机草稿';
   $('seal').disabled=$('discard').disabled=!drafts[key];
   if(sealed)showSeal()
  }
 }
 redrawMarks();
 if(!reduce.matches&&!opening)(v==='history'?$('archive'):home?$('inbox'):$('letter')).animate([{opacity:.05},{opacity:1}],{duration:360,easing:'ease-out'})
}
function newSheet(k){
 $('chooser').close();
 key=k||'new-'+crypto.randomUUID();show('new')
}
function choose(){
 const sheets=Object.values(drafts).filter(d=>d.key.startsWith('new-'));
 if(!sheets.length)return newSheet();
 $('sheets').replaceChildren();
 for(const d of sheets){
  const b=document.createElement('button');
  b.textContent=(d.sealed?'已封好　':'草稿　')+d.values.filter(Boolean).join('　').slice(0,50);
  b.onclick=()=>newSheet(d.key);$('sheets').append(b)
 }
 $('chooser').showModal()
}
function showSeal(){
 $('sealed').showModal();
 const p=fitDrawing($('packet'),330,222);
 if(p)stationery(p)
}
async function leave(target){
 if(busy)return;
 busy=true;
 try{
  await stash();
  $('sealed').close();
  if(target==='history')historyPage();else show(target)
 }finally{busy=false}
}
function finishDraft(op){
 if(finishing)return finishing;
 finishing=commit(op).finally(()=>{finishing=null});
 return finishing
}
async function commit(op){
 if(busy)return;
 busy=true;
 try{
  await saving;
  const data=await bridge({op,key});
  $('sealed').close();$('confirm').close();
  const next=op==='discard'&&view==='reply'?'read':'home';
  key='';dirty=false;sealed=false;
  update(data);show(next)
  if(op==='post'&&!reduce.matches){
   document.querySelector('.traveller').animate([
    {transform:'translate(-32px,11px) scale(.3)',opacity:0},
    {transform:'translate(-12px,-5px) rotate(-12deg)',opacity:1,offset:.55},
    {transform:'none',opacity:1}
   ],{duration:740,easing:'cubic-bezier(.25,1,.5,1)'})
  }
 }finally{busy=false}
}
for(const b of $('filters').children)b.onclick=()=>{
 filter=b.dataset.filter;listY=0;renderIndex();redrawMarks()
};
for(const b of document.querySelectorAll('[data-close]'))b.onclick=()=>b.closest('dialog').close();
$('switch').onclick=()=>{const q=document.body.classList.toggle('quiet');$('switch').setAttribute('aria-checked',String(q));redrawMarks()};
$('home').onclick=()=>view==='home'?historyPage():show('home');
$('historyLink').onclick=historyPage;
$('outgoing').onclick=()=>readLetter(outgoing(),false);
$('latest').onclick=()=>show('home');
$('return').onclick=()=>editing()?leave(fromList?'history':'home'):fromList?historyPage():show('home');
$('lookup').onclick=toggleReference;
$('open').onclick=()=>{
 openingItem=incoming();
 if(openingItem.unread)beginOpening();else readLetter(openingItem,false)
};
$('new').onclick=choose;
$('fresh').onclick=()=>newSheet();
$('reply').onclick=()=>{key='reply'+selected.id;show('reply')};
$('save').onclick=$('putAway').onclick=()=>leave(view==='reply'?'read':'home');
$('discard').onclick=()=>$('confirm').showModal();
$('remove').onclick=()=>finishDraft('discard');
$('seal').onclick=async()=>{
 if(busy)return;
 sealed=true;
 showSeal();
 await stash()
};
$('sealed').oncancel=e=>{e.preventDefault();$('unseal').click()};
$('unseal').onclick=()=>{sealed=false;$('sealed').close();stash();focusField(fields[current],paper.scrollTop)};
$('post').onclick=()=>finishDraft('post');
let choosingModel=false,returnToSettings=false,connection;
function connectionHint(message,problem=false){
 const hint=$('providerHint');
 hint.textContent=message;
 hint.classList.toggle('problem',problem)
}
function renderConnection(){
 const address=$('baseURL').value.trim().replace(/\/+$/,'');
 const same=address===connection.baseURL;
 let local=false;
 try{local=['127.0.0.1','[::1]','localhost'].includes(new URL(address).hostname)}catch{}
 const saved=same&&connection.hasKey;
 $('clearKeyRow').hidden=!(saved&&local);
 if(!saved||!local)$('clearKey').checked=false;
 $('apiKey').disabled=$('clearKey').checked;
 $('apiKey').placeholder=$('clearKey').checked?'保存后移除密钥':saved?'已保存，留空保持不变':local?'本机服务无需认证时可留空':'填写该服务的 API Key';
 const notice=connection.overrides
  ?(same?'配置文件中另有按任务指定的型号。':'更换地址会清除原服务的分任务型号。')
  :'密钥仅保存在这台 Mac 上。';
 connectionHint(notice+'\n已拆信件和相关经历可能发给此服务。')
}
function showModelSettings(){
 if(!page.models)return bridge('config');
 if($('models').open)return;
 if(active)finish();
 returnToSettings=$('settings').open;
 if(returnToSettings)$('settings').close();
 connection=page.models;
 $('baseURL').value=connection.baseURL;
 $('modelName').value=connection.model;
 $('apiMode').value=connection.mode;
 $('apiKey').value='';
 $('clearKey').checked=false;
 renderConnection();
 $('models').showModal();
 $('baseURL').focus()
}
$('models').onclose=()=>{
 $('apiKey').value='';
 if(returnToSettings)$('settings').showModal();
 returnToSettings=false
};
$('models').oncancel=e=>{if(choosingModel)e.preventDefault()};
$('connectionFields').oninput=renderConnection;
$('editFile').onclick=()=>{ $('models').close();return bridge('config') };
$('applyModel').onclick=async()=>{
 if(choosingModel)return;
 const baseURL=$('baseURL').value.trim(),model=$('modelName').value.trim();
 if(!baseURL){connectionHint('请填写服务商提供的接口根地址。',true);$('baseURL').focus();return}
 if(!model){connectionHint('请填写服务商提供的模型名称。',true);$('modelName').focus();return}
 const edit={revision:connection.revision,baseURL,model,mode:$('apiMode').value,
  key:$('apiKey').value.trim(),clearKey:$('clearKey').checked};
 choosingModel=true;
 for(const id of ['connectionFields','editFile','cancelModel','applyModel'])$(id).disabled=true;
 connectionHint('正在保存…');
 try{
  update(await bridge('connection:'+JSON.stringify(edit)));
  $('apiKey').value='';
  $('models').close()
 }catch(error){
  connectionHint(String(error.message||error),true)
 }finally{
  choosingModel=false;
  for(const id of ['connectionFields','editFile','cancelModel','applyModel'])$(id).disabled=false
 }
};
$('configure').onclick=$('editConfig').onclick=showModelSettings;
$('folder').onclick=()=>bridge('directory');
$('account').onclick=$('issue').onclick=()=>$('settings').showModal();
$('retry').onclick=async()=>{await change('retry');$('settings').close()};
let checkingUpdate=false;
async function checkUpdates(){
 const dialog=$('updates');
 if(!dialog.open)dialog.showModal();
 if(checkingUpdate)return;
 checkingUpdate=true;
 $('updateTitle').textContent='正在检查更新…';
 $('versions').textContent='';
 $('updateHint').textContent='正在连接 GitHub，查询 Tegami 最新公开版。';
 $('downloadUpdate').hidden=$('retryUpdate').hidden=true;
 try{
  const {current,latest,status}=await bridge('checkUpdate');
  $('versions').textContent='本机 v'+current+'　·　最新公开版 v'+latest;
  $('updateTitle').textContent={
   ahead:'本机版本比公开版更新',current:'已是最新公开版',
   pending:'新版安装包暂未就绪',available:'发现新版本'
  }[status];
  $('updateHint').textContent={
   ahead:'可以继续使用当前版本。',current:'',
   pending:'请稍后再检查适用于这台电脑的安装包。',
   available:'将在浏览器中下载安装包。下载完成后，请完全退出 Tegami，再手动安装。'
  }[status];
  $('retryUpdate').hidden=status!=='pending';
  $('downloadUpdate').hidden=status!=='available';
  $('downloadUpdate').textContent=window.tegami?'下载 Windows 版':'下载 Mac 版'
 }catch{
  $('updateTitle').textContent='暂时无法检查更新';
  $('updateHint').textContent='未能从 GitHub 确认版本，请检查网络或稍后重试。';
  $('retryUpdate').hidden=false
 }finally{checkingUpdate=false}
}
$('checkUpdate').onclick=$('retryUpdate').onclick=checkUpdates;
$('downloadUpdate').onclick=async()=>{
 try{await bridge('downloadUpdate')}
 catch{$('updateHint').textContent='无法打开下载链接，请检查默认浏览器或重新检查版本。';$('retryUpdate').hidden=false}
};
$('enroll').onclick=async()=>{
 if(busy||page.address)return;
 busy=true;$('enroll').disabled=true;
 try{await change('start',{scope:originScope()});show('home')}
 finally{busy=false;if(!page.address)homePage()}
};
$('intro').onclick=finish;$('logo').onclick=()=>start(true);
addEventListener('keydown',e=>{
 if(e.isComposing||e.keyCode===229||document.querySelector('dialog[open]'))return;
 if(view==='reply'&&e.altKey&&e.code==='KeyR'){e.preventDefault();if(!e.repeat)toggleReference();return}
 if(opening){if(e.key==='Escape'||e.code==='Space'||e.key==='Enter'){e.preventDefault();endOpening()}return}
 if(active){if(e.key==='Escape'||e.code==='Space'){e.preventDefault();finish()}return}
 if(e.key==='Escape'&&!e.repeat){
  if(reference)toggleReference();
  else if(editing())leave(view==='reply'?'read':'home');
  else if(view==='read'&&fromList)historyPage();
  else show('home')
 }
});
addEventListener('resize',resize);
change('state').then(()=>{show('home');start()}).catch(e=>{finish();failure(e)});

// An explicit shortcut can leave the current paper only after its save succeeds.
// The regular “打开信箱” action just brings the window back, with selection intact.
window.menuAction=async destination=>{
 if(destination==='updates')return checkUpdates();
 if(opening||finishing||busy||!page.address)return;
 if(destination==='write'&&$('new').hidden)return;
 if(active)finish();
 if(destination==='history'){filter='all';listY=0;fromList=false}
 if(editing()){
  await leave(destination==='history'?'history':'home');
  if(editing())return
 }else if(destination==='history')historyPage();
 document.querySelector('dialog[open]')?.close();
 if(destination==='write')choose()
};
window.tegami?.listen(update,window.menuAction,failure);

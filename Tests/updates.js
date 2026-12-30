const ok=(value,why)=>{if(!value)throw Error(why)};
finish();
await document.fonts.ready;
const original=window.bridge;
const snapshot=JSON.stringify(page);
let calls=0,downloads=0,status='current';
window.bridge=async msg=>{
 if(msg==='downloadUpdate'){downloads++;return {}}
 if(msg!=='checkUpdate')return original(msg);
 calls++;
 if(status==='failure')throw Error('offline');
 return {current:'0.4.4',latest:status==='current'?'0.4.4':status==='ahead'?'0.3.0':'0.4.10',status}
};
try{
 $('account').click();
 ok($('settings').open&&$('checkUpdate').getClientRects().length,'settings update button');
 $('checkUpdate').click();
 await window.menuAction('updates');
 ok(calls===1&&$('updates').open&&$('updateTitle').textContent==='已是最新公开版'&&$('downloadUpdate').hidden,'duplicate check');
 $('updates').close();
 ok($('settings').open,'return to settings');
 $('settings').close();
 status='failure';
 await window.menuAction('updates');
 ok(!$('retryUpdate').hidden&&$('downloadUpdate').hidden,'offline retry');
 status='pending';
 await $('retryUpdate').onclick();
 ok(!$('retryUpdate').hidden&&$('downloadUpdate').hidden,'missing package');
 status='available';
 await $('retryUpdate').onclick();
 ok(!$('downloadUpdate').hidden&&downloads===0,'explicit download only');
 await $('downloadUpdate').onclick();
 ok(downloads===1,'download');
 status='ahead';
 await checkUpdates();
 ok($('downloadUpdate').hidden&&$('updateTitle').textContent.includes('比公开版更新'),'no downgrade');
 ok(JSON.stringify(page)===snapshot,'mailbox unchanged');
 return 'update states, retry, explicit download, no downgrade'
}finally{window.bridge=original}

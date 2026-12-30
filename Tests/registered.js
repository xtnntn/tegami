finish();
await document.fonts.ready;
if(!window.tegami){
const pick=(id,value)=>{const f=$(id);f.value=value;f.dispatchEvent(new Event('change'))};
pick('country','cn');pick('region','gd');pick('city','guangzhou');
if($('range').textContent!=='中国 · 广东 · 广州')throw Error('city select');
pick('region','yn');
if($('city').value||!$('range').textContent.includes('仅开放大理市'))throw Error('single candidate');
pick('country','fr');
if($('region').value||$('city').value||$('city').options.length!==3)throw Error('stale parent');
pick('region','ara');pick('city','lyon');
await change('state');
if($('city').value!=='lyon')throw Error('selection lost on refresh');
}
$('enroll').click();
await new Promise(done=>setTimeout(done,350));
if(!page.address||!$('new').hidden||$('notice').textContent!=='或许，有人会给你写信。')throw Error('register');
if(! $('origin').hidden||page.locations||JSON.stringify(page).includes('里昂'))throw Error('leak');
return ['registered',page.address];

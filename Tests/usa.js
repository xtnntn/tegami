finish();
await document.fonts.ready;
const choose=(id,value)=>{
 const f=$(id);
 if(f.disabled)throw Error('disabled '+id);
 f.value=value;
 if(f.value!==value)throw Error('unknown '+value);
 f.dispatchEvent(new Event('change'))
};
choose('country','us');
if($('city').options.length!==6||$('region').value)throw Error('US list');
choose('city','chicago');
if(originScope().join('/')!=='us/il/chicago')throw Error('automatic state');
choose('region','ca');
if($('city').value||$('city').options.length!==3)throw Error('California list');
choose('city','san-francisco');
choose('country','cn');
if(originScope().join('/')!=='cn')throw Error('stale US choice');
choose('city','beijing');
if($('range').textContent!=='中国 · 北京')throw Error('municipality');
choose('country','us');
choose('city','new-york');
await change('state');
if(originScope().join('/')!=='us/ny/new-york'||$('range').textContent!=='美国 · 纽约州 · 纽约')throw Error('New York');
return $('range').textContent;

finish();
await document.fonts.ready;
for(const [i,key] of ['fr','ara','lyon'].entries()){
 const field=placeFields[i];
 field.value=key;
 field.dispatchEvent(new Event('change'))
}
const row=$('origin').querySelector('.places');
if($('city').value!=='lyon'||row.scrollWidth>row.clientWidth||$('onboard').getBoundingClientRect().bottom>innerHeight)throw Error('location layout');
return $('range').textContent;

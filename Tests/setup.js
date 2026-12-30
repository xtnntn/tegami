finish();
await document.fonts.ready;
if(page.address||!page.configured||$('enroll').disabled||!$('new').hidden)throw Error('setup');
if(window.tegami){if(!$('origin').hidden)throw Error('fixed location')}
else if(!$('region').disabled||!$('city').disabled||originScope().length||!$('range').textContent.includes('20 座'))throw Error('default location');
return ['configured',page.configured];

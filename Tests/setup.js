finish();
await document.fonts.ready;
if(page.address||!page.configured||$('enroll').disabled||!$('new').hidden)throw Error('setup');
return ['configured',page.configured];

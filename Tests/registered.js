finish();
await document.fonts.ready;
$('enroll').click();
await new Promise(done=>setTimeout(done,350));
if(!page.address||!$('new').hidden||$('notice').textContent!=='或许，有人会给你写信。')throw Error('register');
return ['registered',page.address];

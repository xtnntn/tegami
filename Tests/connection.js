const ok=(value,why)=>{if(!value)throw Error(why)};
await document.fonts.ready;
finish();
ok(!page.configured&&$('enroll').disabled,'no provider by default');
$('configure').click();
ok($('models').open&&!$('apiKey').value&&!$('baseURL').value&&!$('modelName').value,'empty initial form');
ok(!/magpie|deepseek|qwenwork|ai.pixel|千问/i.test(JSON.stringify(page.models)+$('models').textContent),'personal provider settings');
ok($('models').scrollHeight<=$('models').clientHeight,'compact form fits');
return 'blank provider-neutral setup';

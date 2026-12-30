'use strict'
const { app } = require('electron')
const { mkdtempSync, writeFileSync, readFileSync } = require('node:fs')
const { resolve, join } = require('node:path')
const { setTimeout: wait } = require('node:timers/promises')
const assert = require('node:assert/strict')
const { openDesktop } = require('../../.build/windows/desktop')

const root = mkdtempSync(resolve('.build/ui-'))
// Keep animation frames running if another window covers the test mailbox.
app.commandLine.appendSwitch('disable-backgrounding-occluded-windows')
app.commandLine.appendSwitch('disable-features', 'CalculateNativeWinOcclusion')
app.setPath('userData', join(root, 'Runtime'))
writeFileSync(join(root, '.env'), 'DEEPSEEK_API_KEY=offline-fixture\n')
console.log(root)
const timeout = setTimeout(() => app.exit(1), 60000)
app.whenReady().then(async () => {
  const { win, box, tray, present } = await openDesktop(root, { offline: true })
  const web = win.webContents
  const js = script => web.executeJavaScript(script)
  web.setBackgroundThrottling(false)
  present()
  web.on('console-message', details => { if (details.level === 'error') console.error(details.message) })
  async function scenario(name) {
    if (name !== 'setup') {
      await js('window.flushDraft()')
      await win.loadFile(resolve('.build/windows/Web/index.html'))
    }
    await wait(400)
    assert.equal(await js("typeof require === 'undefined' && !!window.tegami && !window.process"), true)
    const test = readFileSync(join(__dirname, '..', name + '.js'), 'utf8')
    try {
      console.log(name, await js(`(async () => { ${test}\n })()`))
    } catch (error) {
      console.error(await js("({view,active,opening,error:$('error').textContent})"))
      throw error
    }
    if (name === 'writing') {
      await js("document.execCommand('insertLineBreak');document.execCommand('insertText',false,'只好又用手机拍了一张。')")
      assert.equal(await js("fields[current].value.endsWith('了。\\n\\n只好又用手机拍了一张。')"), true)
      await js("fields[current].setSelectionRange(2,7,'backward');window.flushDraft()")
    }
    await wait(400)
    assert.equal(await js("$('error').hidden"), true)
    writeFileSync(join(root, name + '.png'), (await web.capturePage()).toPNG())
  }
  await scenario('setup')
  await scenario('registered')
  await scenario('updates')
  box.db.exec(`INSERT INTO mail(received,stamp,sent,due,opened,text) VALUES
    (1,'2026-11-12 11:11',1600000000,1600003600,1600003700,'秋天的第一封信。'),
    (0,'2026-11-18 18:12',1600100000,1600104000,NULL,'上一封寄件。'),
    (1,'2026-12-22 08:31',1600200000,1600205000,NULL,'今天寄来的第二封信。
这张纸上，留了一片叶子。');`)
  for (const name of ['inbox', 'reopen', 'archive', 'writing', 'dispatch']) await scenario(name)
  box.db.exec(`UPDATE mail SET sent=unixepoch()-8000,due=unixepoch()-6000,stamp='2026-12-25 09:11' WHERE id=4;
    UPDATE mail SET sent=unixepoch()-600,due=unixepoch()+3500,stamp='2026-12-25 11:50' WHERE id=5;
    INSERT INTO mail(received,stamp,sent,due,opened,text) VALUES
      (1,'2026-12-25 11:35',unixepoch()-5100,unixepoch()-30,NULL,'未拆的正文不应出现在菜单里。');`)
  await scenario('transit')
  box.run('UPDATE mail SET due=unixepoch()-1 WHERE id=5')
  await scenario('delivered')
  assert.equal(box.overview().unread, 1)
  assert.equal(box.overview().drafts, 2)
  assert.equal(box.one('SELECT count(*) n FROM calls').n, 0)
  assert.equal(box.one('SELECT count(*) n FROM mail_layout').n, 2)
  present()
  win.close()
  assert.ok(!win.isVisible() && !tray.isDestroyed())
  tray.emit('click')
  assert.ok(win.isVisible())
  console.log('PASS tray hide and restore, no network calls')
  clearTimeout(timeout)
  app.quit()
}).catch(error => {
  console.error(error)
  app.exit(1)
})

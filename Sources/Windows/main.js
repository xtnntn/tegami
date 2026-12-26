'use strict'
const { app, dialog } = require('electron')
const { join } = require('node:path')
const { openDesktop } = require('./desktop')

app.setAppUserModelId('Tegami.Mailbox')
const root = join(process.env.LOCALAPPDATA || app.getPath('appData'), 'Tegami')
app.setPath('userData', join(root, 'Runtime'))
if (!app.requestSingleInstanceLock()) {
  app.quit()
} else {
  let desktop
  app.on('second-instance', () => desktop?.present())
  app.whenReady().then(async () => {
    desktop = await openDesktop(root)
  }).catch(() => {
    dialog.showErrorBox('无法打开本机信箱', '请检查应用是否完整，以及个人目录的读写权限。原有信件不会被重置。')
    app.exit(1)
  })
}

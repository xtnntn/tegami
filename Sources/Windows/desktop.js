'use strict'
const { app, BrowserWindow, Tray, Menu, nativeImage, ipcMain, dialog, powerMonitor, shell } = require('electron')
const { execFile } = require('node:child_process')
const { join } = require('node:path')
const { copyFileSync, existsSync, mkdirSync, readFileSync } = require('node:fs')
const { setTimeout: wait } = require('node:timers/promises')
const { Mailbox, day } = require('./mailbox')
const { Engine } = require('./engine')
const { settings, Problem } = require('./model')
const { checkUpdate } = require('./updates')
const { version } = require('./package.json')

async function openDesktop(root, { offline = false } = {}) {
  mkdirSync(root, { recursive: true })
  const config = join(root, '.env')
  if (!existsSync(config)) copyFileSync(join(__dirname, 'settings.example'), config)
  function reload() {
    try { return settings(readFileSync(config, 'utf8')) } catch { return settings('') }
  }
  const box = new Mailbox(join(root, 'post.sqlite'))
  const engine = new Engine(box, reload())
  const icons = ['normal', 'unread'].map(name => nativeImage.createFromPath(join(__dirname, name + '.png')))
  const win = new BrowserWindow({
    width: 1140, height: 760, useContentSize: true, minWidth: 830, minHeight: 590,
    title: 'Tegami', icon: icons[0], backgroundColor: '#fdfcf9', show: false,
    webPreferences: {
      preload: join(__dirname, 'preload.js'), sandbox: true, contextIsolation: true,
      nodeIntegration: false, partition: 'mailbox', devTools: !app.isPackaged
    }
  })
  Menu.setApplicationMenu(null)
  const web = win.webContents
  web.setWindowOpenHandler(() => ({ action: 'deny' }))
  web.on('will-navigate', event => event.preventDefault())
  web.session.setPermissionRequestHandler((_, __, callback) => callback(false))
  web.session.setPermissionCheckHandler(() => false)
  const tray = new Tray(icons[0].resize({ width: 24 }))
  let ready = false, quitting = false, flushing = false, worker = false, previous, lastOverview
  const report = message => { if (ready) web.send('failure', message) }
  const present = () => {
    if (win.isMinimized()) win.restore()
    win.show()
    win.focus()
  }
  const flush = () => web.executeJavaScript('window.flushDraft?.()')
  function hide() {
    win.hide()
    if (ready) flush().catch(() => { present(); report('草稿未能确认保存，请先复制尚未保存的文字。') })
  }
  function edit() {
    execFile(join(process.env.SystemRoot, 'System32', 'notepad.exe'), [config], error => {
      if (error) { present(); report('无法打开记事本，请在信箱文件夹编辑 .env。') }
    })
  }
  const showFolder = () => shell.openPath(root).then(error => { if (error) report('无法打开信箱文件夹。') })
  const menuAction = destination => { present(); web.send('menu', destination) }
  function badge() {
    const info = box.overview()
    if (JSON.stringify(info) === lastOverview) return
    lastOverview = JSON.stringify(info)
    const title = info.unread ? `${info.unread} 封未拆来信` : '暂无未拆来信'
    const icon = icons[Number(info.unread > 0)]
    win.setIcon(icon)
    tray.setImage(icon.resize({ width: 24 }))
    tray.setToolTip('Tegami · ' + title)
    const items = [{ label: title, enabled: false }]
    if (info.incoming) items.push({ label: '日本寄出　' + info.incoming, enabled: false })
    if (info.sent) items.push({ label: '最近寄件　' + info.sent, enabled: false })
    if (info.drafts) items.push({ label: `草稿　${info.drafts} 封`, enabled: false })
    items.push({ type: 'separator' }, { label: '打开信箱', click: present })
    if (info.canWrite) items.push({ label: '写信', click: () => menuAction('write') })
    if (info.registered) items.push({ label: '全部信件', click: () => menuAction('history') })
    items.push({ type: 'separator' }, { label: '检查更新…', click: () => menuAction('updates') },
      { label: '打开模型配置', click: edit },
      { label: '显示信箱文件夹', click: showFolder }, { label: '退出 Tegami', click: () => app.quit() })
    tray.setContextMenu(Menu.buildFromTemplate(items))
  }
  tray.on('click', present)
  win.on('close', event => {
    if (!quitting) { event.preventDefault(); hide() }
  })
  win.on('minimize', hide)
  web.on('before-input-event', (event, input) => {
    if (!input.control || input.alt || input.shift || input.type !== 'keyDown' || input.isComposing) return
    const action = { KeyM: hide, KeyW: hide, KeyQ: () => app.quit(), Comma: edit }[input.code]
    if (action) { event.preventDefault(); if (!input.isAutoRepeat) action() }
  })

  function refresh() {
    if (!ready || quitting) return
    badge()
    const data = box.snapshot(engine.settings)
    const serialized = JSON.stringify(data)
    if (previous !== serialized) web.send('snapshot', data)
    previous = serialized
  }
  async function work() {
    if (worker || quitting || offline || !ready || flushing) return
    worker = true
    try {
      while (!flushing && !quitting) {
        const changed = await engine.step()
        if (quitting) break
        if (changed || box.world()?.issue) refresh()
        if (!changed) break
        await wait(250)
      }
    } catch {
      if (!quitting) report('后台暂时无法保存进度，请检查本机存储。')
    } finally { worker = false }
  }
  let lastDay, lastDeadline, lastPulse = 0
  function pulse() {
    if (!ready || quitting || flushing) return
    try {
      const s = reload(), today = day(box.now()), deadline = box.world()?.deadline
      const now = box.now()
      const expired = deadline && deadline <= now
      // An older item can change status even when the newest envelope stays the same.
      const changed = now < lastPulse || box.one(`SELECT 1 FROM mail WHERE
        (due>? AND due<=?) OR (received=0 AND sent>? AND sent<=?) LIMIT 1`,
        lastPulse, now, lastPulse - 300, now - 300)
      const reloadPage = changed || lastDay !== today || lastDeadline !== expired ||
        s.limit !== engine.settings.limit || !!s.key !== !!engine.settings.key
      engine.settings = s
      if (reloadPage) refresh()
      lastPulse = now
      lastDay = today
      lastDeadline = expired
      work()
    } catch { report('无法读取本机信箱。') }
  }
  let updateDownload
  ipcMain.handle('post', async (event, message) => {
    if (event.sender !== web || event.senderFrame !== web.mainFrame) return { error: '无效请求' }
    if (message === 'checkUpdate') {
      updateDownload = undefined
      try {
        const { download, ...value } = await checkUpdate(version)
        updateDownload = download
        return { value }
      } catch { return { error: '暂时无法检查更新' } }
    }
    if (message === 'downloadUpdate') {
      if (!updateDownload) return { error: '请先检查更新' }
      try {
        await shell.openExternal(updateDownload)
        return { value: {} }
      } catch { return { error: '无法打开下载链接' } }
    }
    try {
      if (message === 'config') { edit(); return { value: {} } }
      if (message === 'directory') { await showFolder(); return { value: {} } }
      if (['retry', 'start'].includes(message.op)) engine.settings = reload()
      const value = box.message(message, engine.settings, engine.busy)
      badge()
      if (message.op !== 'save') {
        previous = JSON.stringify(value)
        setImmediate(work)
      }
      return { value }
    } catch (error) {
      return { error: error instanceof Problem ? error.message : '本机存储异常，请检查磁盘空间与文件权限。' }
    }
  })
  web.on('render-process-gone', () => { ready = false; if (!quitting) web.reload() })
  web.on('did-finish-load', () => { ready = true; pulse() })
  win.on('focus', pulse)
  powerMonitor.on('resume', pulse)
  const timer = setInterval(pulse, 15000)
  app.on('before-quit', async event => {
    if (quitting) return
    event.preventDefault()
    if (flushing) return
    flushing = true
    try {
      if (ready) await flush()
    } catch {
      present()
      const result = dialog.showMessageBoxSync(win, {
        message: '草稿未能确认保存，请先复制尚未保存的文字。', buttons: ['返回信箱', '仍然退出'], cancelId: 0
      })
      if (!result) { flushing = false; return }
    }
    quitting = true
    clearInterval(timer)
    engine.controller.abort()
    tray.destroy()
    app.quit()
  })
  app.on('will-quit', () => box.db.close())
  await win.loadFile(join(__dirname, 'Web/index.html'))
  if (!offline) present()
  return { win, box, tray, present }
}
module.exports = { openDesktop }

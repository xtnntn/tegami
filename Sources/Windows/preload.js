'use strict'
const { contextBridge, ipcRenderer } = require('electron')

contextBridge.exposeInMainWorld('tegami', {
  async post(message) {
    const { value, error } = await ipcRenderer.invoke('post', message)
    if (error) throw new Error(error)
    return value
  },
  listen(update, action, failure) {
    ipcRenderer.on('snapshot', (_, data) => update(data))
    ipcRenderer.on('menu', (_, destination) => action(destination))
    ipcRenderer.on('failure', (_, message) => failure(message))
  }
})

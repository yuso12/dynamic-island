const { contextBridge, ipcRenderer } = require('electron');
contextBridge.exposeInMainWorld('api', {
  onMedia: (cb) => ipcRenderer.on('media', (_e, d) => cb(d)),
  setIgnore: (v) => ipcRenderer.send('ignore', v),
  cmd: (c) => ipcRenderer.send('cmd', c)
});

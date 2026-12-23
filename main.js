const { app, BrowserWindow, ipcMain, screen, Tray, Menu } = require('electron');
const { spawn } = require('child_process');
const readline = require('readline');
const path = require('path');
const fs = require('fs');

let win, ps, tray;
let userHidden = false, hiddenByFs = false, lastLog = '', lastFs = null;

function log(d) {
  try {
    if (!d.thumbInfo) return;
    const line = (d.title || '-') + ' | ' + d.thumbInfo;
    if (line === lastLog) return;
    lastLog = line;
    fs.appendFileSync(path.join(__dirname, 'debug.log'), new Date().toLocaleString('tr-TR') + '  ' + line + '\n');
  } catch {}
}

if (!app.requestSingleInstanceLock()) app.quit();

function createWindow() {
  const { width } = screen.getPrimaryDisplay().bounds;
  const W = 460, H = 190;
  win = new BrowserWindow({
    width: W, height: H,
    x: Math.round((width - W) / 2), y: 0,
    transparent: true, frame: false, resizable: false,
    alwaysOnTop: true, skipTaskbar: true, hasShadow: false,
    focusable: false,
    webPreferences: { preload: path.join(__dirname, 'preload.js') }
  });
  win.setAlwaysOnTop(true, 'screen-saver');
  win.setIgnoreMouseEvents(true, { forward: true });
  win.loadFile('index.html');
}

function createTray() {
  tray = new Tray(path.join(__dirname, 'icon.png'));
  tray.setToolTip('Dynamic Island');
  tray.setContextMenu(Menu.buildFromTemplate([
    { label: 'Gizle / Göster', click: () => {
        userHidden = !userHidden;
        if (userHidden) win.hide(); else if (!hiddenByFs) win.showInactive();
    } },
    ...(app.isPackaged ? [{
      label: 'Windows ile başlat', type: 'checkbox',
      checked: app.getLoginItemSettings({ path: process.env.PORTABLE_EXECUTABLE_FILE || process.execPath }).openAtLogin,
      click: (item) => app.setLoginItemSettings({ openAtLogin: item.checked, path: process.env.PORTABLE_EXECUTABLE_FILE || process.execPath })
    }] : []),
    { type: 'separator' },
    { label: 'Kapat', click: () => app.quit() }
  ]));
}

function handleFullscreen(fs) {
  if (fs && win.isVisible()) { win.hide(); hiddenByFs = true; }
  else if (!fs && hiddenByFs) { hiddenByFs = false; if (!userHidden) win.showInactive(); }
}

function startMedia() {
  ps = spawn('powershell.exe', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', path.join(__dirname, 'media.ps1')], { windowsHide: true });
  ps.on('error', () => {});
  ps.stdin.on('error', () => {});
  const rl = readline.createInterface({ input: ps.stdout });
  rl.on('line', (line) => {
    try {
      const d = JSON.parse(line);
      if (win) {
        if (!!d.fs !== lastFs) {
          lastFs = !!d.fs;
          try { fs.appendFileSync(path.join(__dirname, 'debug.log'), new Date().toLocaleString('tr-TR') + '  tam ekran=' + lastFs + ' | ' + d.fsInfo + '\n'); } catch {}
        }
        handleFullscreen(!!d.fs);
        log(d);
        win.webContents.send('media', d);
      }
    } catch {}
  });
}

ipcMain.on('ignore', (_e, ignore) => {
  win.setIgnoreMouseEvents(ignore, { forward: true });
});

ipcMain.on('cmd', (_e, c) => {
  if (typeof c === 'string' && /^(prev|next|toggle|seek \d{1,10})$/.test(c) && ps && ps.stdin.writable) ps.stdin.write(c + '\n');
});

app.whenReady().then(() => { createWindow(); createTray(); startMedia(); });
app.on('before-quit', () => { if (ps) ps.kill(); });
app.on('window-all-closed', () => app.quit());

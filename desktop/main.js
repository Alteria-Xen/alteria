// Desktop preview: runs the same game files as the website (index.html, css/, js/, img/)
// in their own window, with no browser bars. F11 or Alt+Enter toggles fullscreen.
'use strict';
const { app, BrowserWindow, Menu, protocol, net, shell } = require('electron');
const path = require('path');
const { pathToFileURL } = require('url');

// In the packaged app the game files sit in ./game; when run from the repo they are one folder up.
const GAME_DIR = app.isPackaged ? path.join(__dirname, 'game') : path.join(__dirname, '..');

// Serve the game from app://alteria/ so it behaves like a normal https site
// (secure page, saved settings kept between launches, online rooms work).
protocol.registerSchemesAsPrivileged([
  { scheme: 'app', privileges: { standard: true, secure: true, supportFetchAPI: true, stream: true } },
]);

function createWindow() {
  const win = new BrowserWindow({
    width: 1600, height: 900, minWidth: 960, minHeight: 600,
    show: false,
    backgroundColor: '#0b0b12',
    title: 'Alteria',
    autoHideMenuBar: true,
    webPreferences: { contextIsolation: true, nodeIntegration: false, sandbox: true, backgroundThrottling: false },
  });
  win.once('ready-to-show', () => { win.maximize(); win.show(); });
  win.on('page-title-updated', (e) => e.preventDefault());

  // Links that would open a new tab (e.g. the phone controller address) open in the normal browser.
  win.webContents.setWindowOpenHandler(({ url }) => {
    if (/^https?:/i.test(url)) shell.openExternal(url);
    return { action: 'deny' };
  });
  win.webContents.on('will-navigate', (e, url) => {
    if (!url.startsWith('app://')) { e.preventDefault(); if (/^https?:/i.test(url)) shell.openExternal(url); }
  });

  // Keys: F11 / Alt+Enter fullscreen, Ctrl+R reload, Ctrl+Shift+I or F12 developer tools.
  win.webContents.on('before-input-event', (e, input) => {
    if (input.type !== 'keyDown') return;
    const k = input.key;
    if (k === 'F11' || (input.alt && k === 'Enter')) { win.setFullScreen(!win.isFullScreen()); e.preventDefault(); }
    else if (input.control && !input.shift && k.toLowerCase() === 'r') { win.webContents.reload(); e.preventDefault(); }
    else if (k === 'F12' || (input.control && input.shift && k.toLowerCase() === 'i')) { win.webContents.toggleDevTools(); e.preventDefault(); }
  });

  win.loadURL('app://alteria/index.html');
}

app.whenReady().then(() => {
  Menu.setApplicationMenu(null);
  protocol.handle('app', (req) => {
    const { pathname } = new URL(req.url);
    const file = path.normalize(path.join(GAME_DIR, decodeURIComponent(pathname)));
    if (!file.startsWith(GAME_DIR + path.sep)) return new Response('Not found', { status: 404 });
    return net.fetch(pathToFileURL(file).toString());
  });
  createWindow();
});

app.on('window-all-closed', () => app.quit());

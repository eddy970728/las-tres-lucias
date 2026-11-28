// Panel Las Tres Lucías para Windows — LunaDoggyBru Studios
// Abre el panel publicado en su propia ventana. Los cambios de la web se ven solos, sin reinstalar.
const { app, BrowserWindow, shell, Menu } = require('electron');
const path = require('path');
const CARGA = path.join(__dirname, 'carga.html');
const PANEL = 'https://eddy970728.github.io/las-tres-lucias/panel.html';

app.commandLine.appendSwitch('autoplay-policy', 'no-user-gesture-required'); // sonido de pedidos sin tocar nada
// Identificación del navegador solo con caracteres ASCII: la tilde de "Lucías" hacía fallar las peticiones (error 500)
const UA = app.userAgentFallback.replace(/[^\x20-\x7E]/g, '').replace(/PanelLasTresLuc\S*/g, 'PanelLasTresLucias/' + app.getVersion()) + ' LasTresLuciasPanel';
app.userAgentFallback = UA;
if (!app.requestSingleInstanceLock()) app.quit();

let win;
function crear(){
  win = new BrowserWindow({
    width: 1280, height: 820, minWidth: 380, minHeight: 600,
    title: 'Panel · Las Tres Lucías', backgroundColor: '#1F4D3A', autoHideMenuBar: true,
    icon: path.join(__dirname, 'build', 'icon.png'),
    webPreferences: { contextIsolation: true, sandbox: true, backgroundThrottling: false }
  });
  Menu.setApplicationMenu(null);
  win.webContents.setUserAgent(UA);
  // Pantalla de carga inmediata (con el logo) mientras llega el panel
  win.loadFile(CARGA).then(() => win.loadURL(PANEL)).catch(() => {});
  // WhatsApp, mapas y otros enlaces se abren en el navegador normal
  win.webContents.setWindowOpenHandler(({ url }) => {
    if (url.startsWith('https://eddy970728.github.io/las-tres-lucias/')) return { action: 'allow' };
    shell.openExternal(url); return { action: 'deny' };
  });
  win.webContents.on('will-navigate', (e, url) => {
    if (url.startsWith('file:')) return;
    if (!url.startsWith('https://eddy970728.github.io/las-tres-lucias/')){ e.preventDefault(); shell.openExternal(url); }
  });
  // Sin internet: avisar y reintentar cada 10 segundos
  win.webContents.on('did-fail-load', (e, code, desc, url, isMain) => {
    if (!isMain || code === -3) return; // -3 = carga cancelada (normal al cambiar de página)
    win.loadFile(CARGA, { hash: 'sin-internet' }).catch(() => {});
    setTimeout(() => win && win.loadURL(PANEL), 10000);
  });
  win.webContents.on('before-input-event', (e, i) => { if (i.key === 'F5' || (i.control && i.key.toLowerCase() === 'r')) win.reload(); });
}
app.on('second-instance', () => { if (win){ if (win.isMinimized()) win.restore(); win.focus(); } });
app.whenReady().then(crear);
app.on('window-all-closed', () => app.quit());

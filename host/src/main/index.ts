/**
 * CtrlDeck host — Electron main process.
 * Boots the WebSocket server, advertises over mDNS, renders the pairing QR,
 * and lives in the system tray.
 */
import { app, BrowserWindow, Tray, Menu, nativeImage, ipcMain } from 'electron'
import { join } from 'node:path'
import QRCode from 'qrcode'
import { ProfileStore } from './profiles/store'
import { CtrlDeckServer, type ClientInfo } from './server/ws'
import { advertise, localIPv4s, type Advertisement } from './discovery/mdns'
import { adbReverse } from './discovery/adb'
import { HOST_VERSION, DEFAULT_PORT } from './protocol/messages'
import type { Macro } from './protocol/deck'
import type { MacroResult } from './actions/engine'

const PORT = Number(process.env.CTRLDECK_PORT ?? DEFAULT_PORT)

let win: BrowserWindow | null = null
let tray: Tray | null = null
let quitting = false
let mdns: Advertisement | null = null
let server: CtrlDeckServer | null = null
let store: ProfileStore | null = null

let serverOk = false
let serverError: string | undefined
let injection: { ok: boolean; error?: string } = { ok: false, error: 'not initialized' }
let runMacro: (m: Macro) => Promise<MacroResult> = async () => ({
  ok: false,
  error: 'engine not loaded'
})

const logs: string[] = []
function log(line: string): void {
  const stamped = `[${new Date().toLocaleTimeString()}] ${line}`
  logs.push(stamped)
  if (logs.length > 100) logs.shift()
  console.log(stamped)
  void pushStatus()
}

interface HostStatus {
  version: string
  port: number
  serverOk: boolean
  serverError?: string
  ips: string[]
  qr: string
  clients: ClientInfo[]
  injection: { ok: boolean; error?: string }
  logs: string[]
}

function makeQr(ip: string): Promise<string> {
  // Dark modules on a light background — inverted QRs scan unreliably.
  return QRCode.toDataURL(`ctrldeck://${ip}:${PORT}`, {
    margin: 1,
    width: 260,
    errorCorrectionLevel: 'M',
    color: { dark: '#0a0e14', light: '#e8fbff' }
  })
}

async function buildStatus(): Promise<HostStatus> {
  const ips = localIPv4s()
  const primary = ips[0] ?? '127.0.0.1'
  return {
    version: HOST_VERSION,
    port: PORT,
    serverOk,
    serverError,
    ips,
    qr: await makeQr(primary),
    clients: server?.clients() ?? [],
    injection,
    logs: [...logs]
  }
}

async function pushStatus(): Promise<void> {
  if (win && !win.isDestroyed()) {
    win.webContents.send('status:push', await buildStatus())
  }
}

/**
 * Load the nut.js engine dynamically: if the native module fails (ABI
 * mismatch), the host keeps running and reports injection offline.
 */
async function loadEngine(): Promise<void> {
  try {
    const engine = await import('./actions/engine')
    runMacro = engine.runMacro
    injection = { ok: true }
  } catch (e) {
    const message = e instanceof Error ? e.message : String(e)
    injection = { ok: false, error: message }
    runMacro = async () => ({ ok: false, error: `injection engine unavailable: ${message}` })
  }
}

function trayIcon(): Electron.NativeImage {
  // 16×16 BGRA drawn in-memory: cyan frame + center key, no asset pipeline needed.
  const size = 16
  const buf = Buffer.alloc(size * size * 4)
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const i = (y * size + x) * 4
      const border = x === 0 || y === 0 || x === size - 1 || y === size - 1
      const inner = x >= 5 && x <= 10 && y >= 5 && y <= 10
      if (border || inner) {
        buf[i] = 0xff // B
        buf[i + 1] = 0xe5 // G
        buf[i + 2] = 0x00 // R
        buf[i + 3] = 0xff // A
      } else {
        buf[i] = 0x14
        buf[i + 1] = 0x0e
        buf[i + 2] = 0x0a
        buf[i + 3] = 0xff
      }
    }
  }
  return nativeImage.createFromBitmap(buf, { width: size, height: size })
}

function createWindow(): void {
  win = new BrowserWindow({
    width: 980,
    height: 680,
    minWidth: 760,
    minHeight: 560,
    title: 'CtrlDeck Host',
    backgroundColor: '#0a0e14',
    autoHideMenuBar: true,
    show: false,
    webPreferences: {
      preload: join(__dirname, '../preload/index.js'),
      sandbox: false
    }
  })

  win.once('ready-to-show', () => win?.show())

  // Close → hide to tray; the deck keeps working with the window closed.
  win.on('close', (e) => {
    if (!quitting) {
      e.preventDefault()
      win?.hide()
    }
  })

  if (!app.isPackaged && process.env['ELECTRON_RENDERER_URL']) {
    void win.loadURL(process.env['ELECTRON_RENDERER_URL'])
  } else {
    void win.loadFile(join(__dirname, '../renderer/index.html'))
  }
}

function createTray(): void {
  tray = new Tray(trayIcon())
  tray.setToolTip('CtrlDeck Host')
  tray.setContextMenu(
    Menu.buildFromTemplate([
      { label: 'Open CtrlDeck', click: () => win?.show() },
      {
        label: 'Enable USB mode (adb reverse)',
        click: async () => log(`USB: ${(await adbReverse(PORT)).message}`)
      },
      { type: 'separator' },
      {
        label: 'Quit',
        click: () => {
          quitting = true
          app.quit()
        }
      }
    ])
  )
  tray.on('click', () => win?.show())
}

const gotLock = app.requestSingleInstanceLock()
if (!gotLock) {
  app.quit()
} else {
  app.on('second-instance', () => {
    win?.show()
    win?.focus()
  })

  app.whenReady().then(async () => {
    app.setAppUserModelId('com.ctrldeck.host')

    await loadEngine()
    log(injection.ok ? 'input injection engine ready (nut.js)' : `injection OFFLINE: ${injection.error}`)

    store = new ProfileStore()
    server = new CtrlDeckServer({
      port: PORT,
      store,
      runMacro: (m) => runMacro(m),
      onChange: () => void pushStatus(),
      log
    })

    try {
      await server.start()
      serverOk = true
      log(`WebSocket server listening on 0.0.0.0:${PORT}`)
    } catch (e) {
      serverOk = false
      serverError = e instanceof Error ? e.message : String(e)
      log(`SERVER FAILED: ${serverError}`)
    }

    if (serverOk) {
      mdns = advertise(PORT, HOST_VERSION)
      log(`mDNS advertising _ctrldeck._tcp as "${mdns.name}"`)
    }

    ipcMain.handle('status:get', () => buildStatus())
    ipcMain.handle('qr:make', (_e, ip: string) => makeQr(ip))
    ipcMain.handle('usb:enable', async () => {
      const r = await adbReverse(PORT)
      log(`USB: ${r.message}`)
      return r
    })

    createWindow()
    createTray()
  })

  app.on('before-quit', () => {
    quitting = true
    mdns?.stop()
    server?.stop()
  })

  app.on('window-all-closed', () => {
    // Stay resident in the tray — do not quit.
  })

  app.on('activate', () => {
    if (BrowserWindow.getAllWindows().length === 0) createWindow()
    else win?.show()
  })
}

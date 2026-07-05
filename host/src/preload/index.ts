import { contextBridge, ipcRenderer } from 'electron'

const api = {
  getStatus: (): Promise<unknown> => ipcRenderer.invoke('status:get'),
  onStatus: (cb: (status: unknown) => void): (() => void) => {
    const listener = (_e: unknown, status: unknown): void => cb(status)
    ipcRenderer.on('status:push', listener)
    return () => {
      ipcRenderer.removeListener('status:push', listener)
    }
  },
  usbMode: (): Promise<unknown> => ipcRenderer.invoke('usb:enable'),
  qrFor: (ip: string): Promise<string> => ipcRenderer.invoke('qr:make', ip)
}

contextBridge.exposeInMainWorld('ctrldeck', api)

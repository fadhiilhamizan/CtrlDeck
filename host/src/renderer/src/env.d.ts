/// <reference types="vite/client" />

interface ClientInfo {
  id: string
  name: string
  platform: string
  connectedAt: number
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

interface UsbResult {
  ok: boolean
  message: string
}

interface Window {
  ctrldeck: {
    getStatus: () => Promise<HostStatus>
    onStatus: (cb: (status: HostStatus) => void) => () => void
    usbMode: () => Promise<UsbResult>
    qrFor: (ip: string) => Promise<string>
  }
}

/**
 * mDNS / ZeroConf advertising — lets the Android app find this PC with no
 * typing. Service type `_ctrldeck._tcp` (see shared/protocol.md).
 */
import { Bonjour } from 'bonjour-service'
import os from 'node:os'

export interface Advertisement {
  name: string
  stop: () => void
}

export function advertise(port: number, version: string): Advertisement {
  const instance = new Bonjour()
  const name = `CtrlDeck @ ${os.hostname()}`
  instance.publish({ name, type: 'ctrldeck', port, txt: { version } })
  return {
    name,
    stop: () => instance.unpublishAll(() => instance.destroy())
  }
}

/** Non-internal IPv4 addresses, LAN-likely ranges first (192.168 > 10. > rest). */
export function localIPv4s(): string[] {
  const out: string[] = []
  for (const addrs of Object.values(os.networkInterfaces())) {
    for (const a of addrs ?? []) {
      if (a.family === 'IPv4' && !a.internal && !a.address.startsWith('169.254.')) {
        out.push(a.address)
      }
    }
  }
  const rank = (ip: string): number =>
    ip.startsWith('192.168.') ? 0 : ip.startsWith('10.') ? 1 : 2
  return out.sort((a, b) => rank(a) - rank(b))
}

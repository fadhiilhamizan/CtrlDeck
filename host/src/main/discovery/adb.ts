/**
 * USB connection helper — `adb reverse` maps the phone's localhost:PORT to
 * this PC over the USB cable for zero-latency, offline use.
 */
import { execFile } from 'node:child_process'

export interface UsbResult {
  ok: boolean
  message: string
}

export function adbReverse(port: number): Promise<UsbResult> {
  return new Promise((resolve) => {
    execFile(
      'adb',
      ['reverse', `tcp:${port}`, `tcp:${port}`],
      { windowsHide: true, timeout: 10_000 },
      (err, _stdout, stderr) => {
        if (!err) {
          resolve({
            ok: true,
            message: `USB mode active (adb reverse tcp:${port}) — use the USB tab in the app`
          })
        } else if ((err as NodeJS.ErrnoException).code === 'ENOENT') {
          resolve({
            ok: false,
            message: 'adb not found on PATH — install Android platform-tools first'
          })
        } else {
          resolve({ ok: false, message: (stderr || err.message).trim() })
        }
      }
    )
  })
}

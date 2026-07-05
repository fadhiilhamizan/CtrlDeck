import { useEffect, useState } from 'react'

export default function App(): React.JSX.Element {
  const [status, setStatus] = useState<HostStatus | null>(null)
  const [ip, setIp] = useState<string>('')
  const [qr, setQr] = useState<string>('')
  const [usbMsg, setUsbMsg] = useState<string>('')
  const [usbBusy, setUsbBusy] = useState(false)

  useEffect(() => {
    const unsubscribe = window.ctrldeck.onStatus(setStatus)
    void window.ctrldeck.getStatus().then(setStatus)
    return unsubscribe
  }, [])

  // Keep the selected interface valid and its QR fresh.
  useEffect(() => {
    if (!status) return
    const selected = ip && status.ips.includes(ip) ? ip : (status.ips[0] ?? '')
    if (selected !== ip) setIp(selected)
    if (selected) {
      void window.ctrldeck.qrFor(selected).then(setQr)
    } else {
      setQr(status.qr)
    }
  }, [status, ip])

  const enableUsb = async (): Promise<void> => {
    setUsbBusy(true)
    try {
      const r = await window.ctrldeck.usbMode()
      setUsbMsg(r.message)
    } finally {
      setUsbBusy(false)
    }
  }

  return (
    <div className="app">
      <header>
        <div className="logo">
          CTRL<span className="dot">·</span>DECK <em>HOST v{status?.version ?? '…'}</em>
        </div>
        <div className={`pill ${status?.serverOk ? 'ok' : 'err'}`}>
          {status?.serverOk ? `● ONLINE :${status.port}` : '● OFFLINE'}
        </div>
      </header>

      {status && !status.serverOk && (
        <div className="banner err">Server failed to start: {status.serverError}</div>
      )}

      <main>
        <section className="panel">
          <h2>Pair your phone</h2>
          <div className="qr-wrap">
            {qr ? <img className="qr" src={qr} alt="pairing QR code" /> : <div className="qr skeleton" />}
          </div>
          <label className="field">
            <span>Network interface</span>
            <select value={ip} onChange={(e) => setIp(e.target.value)}>
              {(status?.ips ?? []).map((i) => (
                <option key={i} value={i}>
                  {i}
                </option>
              ))}
              {(status?.ips ?? []).length === 0 && <option value="">no network</option>}
            </select>
          </label>
          <p className="hint">
            Same Wi-Fi? The PC shows up automatically in the app's <b>Auto</b> tab. Or scan this QR
            in the <b>QR</b> tab. Manual entry:{' '}
            <code>
              {ip || '—'}:{status?.port ?? ''}
            </code>
          </p>
          <button className="neon" onClick={() => void enableUsb()} disabled={usbBusy}>
            {usbBusy ? 'ENABLING…' : 'ENABLE USB MODE'}
          </button>
          {usbMsg && <p className="hint">{usbMsg}</p>}
        </section>

        <section className="panel">
          <h2>Engine</h2>
          <div className={`pill wide ${status?.injection.ok ? 'ok' : 'err'}`}>
            {status?.injection.ok ? '● INPUT INJECTION READY' : '● INJECTION OFFLINE'}
          </div>
          {status && !status.injection.ok && (
            <p className="hint">
              {status.injection.error} — try <code>npm run fix:nutjs</code>, then restart.
            </p>
          )}

          <h2>Clients ({status?.clients.length ?? 0})</h2>
          <ul className="clients">
            {(status?.clients ?? []).map((c) => (
              <li key={c.id}>
                <span className="dot-ok" /> {c.name} <em>{c.platform}</em>
              </li>
            ))}
            {(status?.clients ?? []).length === 0 && (
              <li className="empty">waiting for a deck to connect…</li>
            )}
          </ul>

          <h2>Log</h2>
          <pre className="log">{(status?.logs ?? []).slice(-30).join('\n') || 'booting…'}</pre>
        </section>
      </main>
    </div>
  )
}

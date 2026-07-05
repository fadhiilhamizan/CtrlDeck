/**
 * CtrlDeck WebSocket server — one instance per host, many phone clients.
 * Handshake and message table: shared/protocol.md §2.
 */
import { WebSocketServer, WebSocket, type RawData } from 'ws'
import { randomUUID } from 'node:crypto'
import type { ProfileStore } from '../profiles/store'
import type { Deck, Macro } from '../protocol/deck'
import {
  msg,
  HOST_VERSION,
  type WsMessage,
  type HelloPayload,
  type ButtonPressPayload
} from '../protocol/messages'
import type { MacroResult } from '../actions/engine'

export interface ClientInfo {
  id: string
  name: string
  platform: string
  connectedAt: number
}

interface Options {
  port: number
  store: ProfileStore
  runMacro: (macro: Macro) => Promise<MacroResult>
  /** Called whenever the connected-clients list changes. */
  onChange: () => void
  log: (line: string) => void
}

export class CtrlDeckServer {
  private wss: WebSocketServer | null = null
  private readonly sessions = new Map<WebSocket, ClientInfo>()

  constructor(private readonly opts: Options) {}

  start(): Promise<void> {
    return new Promise((resolve, reject) => {
      const wss = new WebSocketServer({ port: this.opts.port, host: '0.0.0.0' })
      wss.once('listening', () => {
        this.wss = wss
        wss.on('connection', (ws) => this.onConnection(ws))
        resolve()
      })
      wss.once('error', (err) => reject(err))
    })
  }

  stop(): void {
    this.wss?.close()
    this.wss = null
  }

  clients(): ClientInfo[] {
    return [...this.sessions.values()]
  }

  /** Push the current Deck to every connected client (optionally minus one). */
  broadcastProfiles(except?: WebSocket): void {
    const data = msg('profiles', this.opts.store.get())
    for (const ws of this.sessions.keys()) {
      if (ws !== except && ws.readyState === WebSocket.OPEN) ws.send(data)
    }
  }

  private onConnection(ws: WebSocket): void {
    ws.on('message', (raw) => {
      void this.onMessage(ws, raw)
    })
    ws.on('close', () => {
      const info = this.sessions.get(ws)
      this.sessions.delete(ws)
      if (info) this.opts.log(`disconnected: ${info.name}`)
      this.opts.onChange()
    })
    ws.on('error', () => {
      /* 'close' always follows */
    })
  }

  private async onMessage(ws: WebSocket, raw: RawData): Promise<void> {
    let m: WsMessage
    try {
      m = JSON.parse(raw.toString()) as WsMessage
    } catch {
      this.send(ws, msg('error', { code: 'bad_json', message: 'frame was not valid JSON' }))
      return
    }
    try {
      await this.dispatch(ws, m)
    } catch (e) {
      this.send(
        ws,
        msg('error', { code: 'internal', message: e instanceof Error ? e.message : String(e) })
      )
    }
  }

  private async dispatch(ws: WebSocket, m: WsMessage): Promise<void> {
    switch (m.type) {
      case 'hello': {
        const p = (m.payload ?? {}) as HelloPayload
        const info: ClientInfo = {
          id: p.deviceId ?? randomUUID(),
          name: p.name ?? 'unknown device',
          platform: p.platform ?? '?',
          connectedAt: Date.now()
        }
        this.sessions.set(ws, info)
        this.opts.log(`connected: ${info.name} (${info.platform})`)
        this.send(
          ws,
          msg('welcome', { serverName: 'CtrlDeck', version: HOST_VERSION, capabilities: ['macros'] })
        )
        this.send(ws, msg('profiles', this.opts.store.get()))
        this.opts.onChange()
        break
      }

      case 'button_press': {
        const p = m.payload as ButtonPressPayload
        const button = this.opts.store.findButton(p?.profileId, p?.pageId, p?.buttonId)
        if (!button) {
          this.send(
            ws,
            msg('action_result', { buttonId: p?.buttonId ?? '?', ok: false, error: 'button not found' })
          )
          return
        }
        this.opts.log(`press: ${button.label ?? button.id}`)
        const result = await this.opts.runMacro(button.action)
        this.send(ws, msg('action_result', { buttonId: button.id, ...result }))
        break
      }

      case 'save_profiles': {
        this.opts.store.save(m.payload as Deck)
        this.opts.log('profiles saved from client')
        this.broadcastProfiles(ws)
        break
      }

      case 'ping': {
        // Echo the incoming id so the client can measure round-trip latency.
        this.send(ws, JSON.stringify({ type: 'pong', id: m.id, ts: Date.now(), payload: {} }))
        break
      }

      default:
        // Unknown types are ignored (forward compatibility).
        break
    }
  }

  private send(ws: WebSocket, data: string): void {
    if (ws.readyState === WebSocket.OPEN) ws.send(data)
  }
}

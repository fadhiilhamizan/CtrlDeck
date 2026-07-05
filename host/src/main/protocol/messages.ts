/**
 * WebSocket message envelope + payloads.
 * Mirrors shared/protocol.md §1–§2. Keep in sync with
 * client/lib/core/protocol/messages.dart.
 */
import { randomUUID } from 'node:crypto'

export const HOST_VERSION = '0.1.0'
export const DEFAULT_PORT = 3838

export type MessageType =
  | 'hello'
  | 'welcome'
  | 'profiles'
  | 'button_press'
  | 'action_result'
  | 'save_profiles'
  | 'profile_switch'
  | 'widget_update'
  | 'ping'
  | 'pong'
  | 'error'

export interface WsMessage<T = unknown> {
  type: MessageType
  id: string
  ts: number
  payload: T
}

export interface HelloPayload {
  deviceId?: string
  name?: string
  platform?: string
  token?: string
}

export interface WelcomePayload {
  serverName: string
  version: string
  capabilities: string[]
}

export interface ButtonPressPayload {
  profileId: string
  pageId: string
  buttonId: string
}

export interface ActionResultPayload {
  buttonId: string
  ok: boolean
  error?: string
}

export interface ErrorPayload {
  code: string
  message: string
}

/** Serialize an outbound message with a fresh envelope. */
export function msg<T>(type: MessageType, payload: T): string {
  const m: WsMessage<T> = { type, id: randomUUID(), ts: Date.now(), payload }
  return JSON.stringify(m)
}

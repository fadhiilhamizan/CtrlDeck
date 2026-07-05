/**
 * Profile / deck data structures.
 * Mirrors shared/protocol.md §3–§4 — the canonical spec. Keep in sync with
 * client/lib/core/protocol/models.dart.
 */

export interface Deck {
  version: number
  profiles: Profile[]
  settings: DeckSettings
}

export interface DeckSettings {
  activeProfileId?: string
}

export interface Profile {
  id: string
  name: string
  /** e.g. "obs64.exe" — Phase 3 app-aware auto-switch */
  matchAppExe?: string
  grid: { cols: number; rows: number }
  pages: Page[]
}

export interface Page {
  id: string
  name: string
  buttons: DeckButton[]
}

export interface DeckButton {
  id: string
  pos: { col: number; row: number }
  label?: string
  icon?: { kind: 'builtin' | 'png' | 'svg'; ref: string }
  style: {
    bg?: string
    gradient?: [string, string]
    fg?: string
    glow?: boolean
  }
  action: Macro
  /** Phase 4 live-widget config, reserved */
  widget?: unknown
}

export interface Macro {
  steps: ActionStep[]
}

export type MediaKey = 'playpause' | 'next' | 'prev' | 'volup' | 'voldown' | 'mute'

export type ActionStep =
  | { kind: 'hotkey'; keys: string[] }
  | { kind: 'text'; text: string }
  | { kind: 'delay'; ms: number }
  | { kind: 'launch'; target: string }
  | { kind: 'url'; url: string }
  | { kind: 'media'; key: MediaKey }
  | { kind: 'mouse'; button: 'left' | 'right' | 'middle'; action: 'click' | 'double' }

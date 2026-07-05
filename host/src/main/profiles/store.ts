/**
 * Profile persistence. profiles.json lives in Electron userData
 * (%APPDATA%/ctrldeck-host). The host is the source of truth: it pushes the
 * full Deck on connect and persists `save_profiles` edits from clients.
 */
import { app } from 'electron'
import fs from 'node:fs'
import path from 'node:path'
import type { Deck, DeckButton } from '../protocol/deck'

export class ProfileStore {
  private deck: Deck
  private readonly file: string

  constructor() {
    this.file = path.join(app.getPath('userData'), 'profiles.json')
    this.deck = this.load()
  }

  get(): Deck {
    return this.deck
  }

  save(deck: Deck): void {
    if (!deck || !Array.isArray(deck.profiles)) {
      throw new Error('invalid deck payload: missing profiles[]')
    }
    this.deck = deck
    this.persist()
  }

  findButton(profileId: string, pageId: string, buttonId: string): DeckButton | undefined {
    const profile = this.deck.profiles.find((p) => p.id === profileId)
    const page = profile?.pages.find((p) => p.id === pageId)
    return page?.buttons.find((b) => b.id === buttonId)
  }

  private load(): Deck {
    try {
      if (fs.existsSync(this.file)) {
        const parsed = JSON.parse(fs.readFileSync(this.file, 'utf-8')) as Deck
        if (Array.isArray(parsed.profiles)) return parsed
      }
    } catch (e) {
      console.error('profiles.json unreadable, reseeding demo deck:', e)
    }
    const seeded = demoDeck()
    this.deck = seeded
    this.persist()
    return seeded
  }

  private persist(): void {
    // Atomic write: tmp file + rename so a crash never corrupts profiles.json.
    const tmp = `${this.file}.tmp`
    fs.mkdirSync(path.dirname(this.file), { recursive: true })
    fs.writeFileSync(tmp, JSON.stringify(this.deck, null, 2), 'utf-8')
    fs.renameSync(tmp, this.file)
  }
}

/** Seed deck: a 3×3 demo profile that exercises every ActionStep kind. */
function demoDeck(): Deck {
  const buttons: DeckButton[] = [
    {
      id: 'btn-copy',
      pos: { col: 0, row: 0 },
      label: 'COPY',
      icon: { kind: 'builtin', ref: 'copy' },
      style: { bg: '#101826', fg: '#00E5FF', glow: true },
      action: { steps: [{ kind: 'hotkey', keys: ['ctrl', 'c'] }] }
    },
    {
      id: 'btn-paste',
      pos: { col: 1, row: 0 },
      label: 'PASTE',
      icon: { kind: 'builtin', ref: 'paste' },
      style: { bg: '#101826', fg: '#00E5FF', glow: true },
      action: { steps: [{ kind: 'hotkey', keys: ['ctrl', 'v'] }] }
    },
    {
      id: 'btn-snip',
      pos: { col: 2, row: 0 },
      label: 'SNIP',
      icon: { kind: 'builtin', ref: 'camera' },
      style: { bg: '#1A0F1E', fg: '#FF2E88', glow: true },
      action: { steps: [{ kind: 'hotkey', keys: ['win', 'shift', 's'] }] }
    },
    {
      id: 'btn-notepad',
      pos: { col: 0, row: 1 },
      label: 'NOTEPAD',
      icon: { kind: 'builtin', ref: 'note' },
      style: { bg: '#0F1E1A', fg: '#3DFFA8' },
      action: { steps: [{ kind: 'launch', target: 'notepad.exe' }] }
    },
    {
      id: 'btn-macro',
      pos: { col: 1, row: 1 },
      label: 'MACRO',
      icon: { kind: 'builtin', ref: 'bolt' },
      style: { gradient: ['#00E5FF', '#FF2E88'], fg: '#0A0E14', glow: true },
      action: {
        steps: [
          { kind: 'launch', target: 'notepad.exe' },
          { kind: 'delay', ms: 1500 },
          { kind: 'text', text: 'CtrlDeck online — macro chain works!' }
        ]
      }
    },
    {
      id: 'btn-github',
      pos: { col: 2, row: 1 },
      label: 'GITHUB',
      icon: { kind: 'builtin', ref: 'code' },
      style: { bg: '#161B22', fg: '#E6EDF3' },
      action: { steps: [{ kind: 'url', url: 'https://github.com' }] }
    },
    {
      id: 'btn-play',
      pos: { col: 0, row: 2 },
      label: 'PLAY',
      icon: { kind: 'builtin', ref: 'play' },
      style: { bg: '#101826', fg: '#F5D90A' },
      action: { steps: [{ kind: 'media', key: 'playpause' }] }
    },
    {
      id: 'btn-voldown',
      pos: { col: 1, row: 2 },
      label: 'VOL −',
      icon: { kind: 'builtin', ref: 'volume_down' },
      style: { bg: '#101826', fg: '#8B949E' },
      action: { steps: [{ kind: 'media', key: 'voldown' }] }
    },
    {
      id: 'btn-volup',
      pos: { col: 2, row: 2 },
      label: 'VOL +',
      icon: { kind: 'builtin', ref: 'volume_up' },
      style: { bg: '#101826', fg: '#8B949E' },
      action: { steps: [{ kind: 'media', key: 'volup' }] }
    }
  ]

  return {
    version: 1,
    settings: { activeProfileId: 'profile-default' },
    profiles: [
      {
        id: 'profile-default',
        name: 'Default',
        grid: { cols: 3, rows: 3 },
        pages: [{ id: 'page-main', name: 'Main', buttons }]
      }
    ]
  }
}

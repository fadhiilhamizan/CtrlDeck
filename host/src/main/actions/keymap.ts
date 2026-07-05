/**
 * Friendly key-name → nut.js Key resolution (case-insensitive).
 * Token list documented in shared/protocol.md §4.
 */
import { Key } from '@nut-tree-fork/nut-js'

const KeyTable = Key as unknown as Record<string, number>

/** First enum member that exists — tolerant of naming differences across nut.js versions. */
function pick(...names: string[]): number | undefined {
  for (const n of names) {
    const v = KeyTable[n]
    if (typeof v === 'number') return v
  }
  return undefined
}

const ALIASES: Record<string, number | undefined> = {
  ctrl: pick('LeftControl'),
  control: pick('LeftControl'),
  shift: pick('LeftShift'),
  alt: pick('LeftAlt'),
  win: pick('LeftSuper', 'LeftWin', 'LeftMeta'),
  super: pick('LeftSuper', 'LeftWin', 'LeftMeta'),
  meta: pick('LeftSuper', 'LeftWin', 'LeftMeta'),
  enter: pick('Enter', 'Return'),
  return: pick('Return', 'Enter'),
  escape: pick('Escape'),
  esc: pick('Escape'),
  tab: pick('Tab'),
  space: pick('Space'),
  backspace: pick('Backspace'),
  delete: pick('Delete'),
  del: pick('Delete'),
  insert: pick('Insert'),
  home: pick('Home'),
  end: pick('End'),
  pageup: pick('PageUp'),
  pagedown: pick('PageDown'),
  up: pick('Up'),
  down: pick('Down'),
  left: pick('Left'),
  right: pick('Right'),
  printscreen: pick('Print', 'PrintScreen'),
  capslock: pick('CapsLock')
}

export function resolveKey(name: string): Key {
  const raw = name.trim()
  const token = raw.toLowerCase()

  const alias = ALIASES[token]
  if (typeof alias === 'number') return alias as Key

  // Single letter a–z
  if (/^[a-z]$/.test(token)) {
    const v = KeyTable[token.toUpperCase()]
    if (typeof v === 'number') return v as Key
  }

  // Digit 0–9 (number row)
  if (/^[0-9]$/.test(token)) {
    const v = pick(`Num${token}`, `D${token}`)
    if (typeof v === 'number') return v as Key
  }

  // Function keys f1–f24
  const fn = /^f([0-9]{1,2})$/.exec(token)
  if (fn) {
    const v = KeyTable[`F${Number(fn[1])}`]
    if (typeof v === 'number') return v as Key
  }

  // Exact nut.js enum name passthrough (e.g. "RightShift", "AudioPlay")
  const exact = KeyTable[raw]
  if (typeof exact === 'number') return exact as Key

  throw new Error(`Unknown key: "${name}"`)
}

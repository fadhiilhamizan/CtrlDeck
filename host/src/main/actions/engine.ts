/**
 * Macro execution engine — nut.js-backed OS-level input injection.
 *
 * This module is imported *dynamically* by index.ts: if the native libnut
 * module fails to load (ABI mismatch), the import rejects and the host keeps
 * running with injection reported offline instead of crashing.
 *
 * Macros are serialized through a queue: two button presses can never
 * interleave their keystrokes.
 */
import { keyboard, mouse, Key, Button as MouseButton } from '@nut-tree-fork/nut-js'
import { shell } from 'electron'
import { spawn } from 'node:child_process'
import { resolveKey } from './keymap'
import type { ActionStep, Macro, MediaKey } from '../protocol/deck'

keyboard.config.autoDelayMs = 15

const MEDIA: Record<MediaKey, Key> = {
  playpause: Key.AudioPlay,
  next: Key.AudioNext,
  prev: Key.AudioPrev,
  volup: Key.AudioVolUp,
  voldown: Key.AudioVolDown,
  mute: Key.AudioMute
}

const MOUSE = {
  left: MouseButton.LEFT,
  right: MouseButton.RIGHT,
  middle: MouseButton.MIDDLE
} as const

const sleep = (ms: number): Promise<void> => new Promise((r) => setTimeout(r, ms))

export interface MacroResult {
  ok: boolean
  error?: string
}

let queue: Promise<unknown> = Promise.resolve()

export function runMacro(macro: Macro): Promise<MacroResult> {
  const next = queue.then(() => execMacro(macro))
  queue = next // execMacro never rejects, so the chain stays alive
  return next
}

async function execMacro(macro: Macro): Promise<MacroResult> {
  try {
    for (const step of macro?.steps ?? []) {
      await execStep(step)
    }
    return { ok: true }
  } catch (e) {
    return { ok: false, error: e instanceof Error ? e.message : String(e) }
  }
}

async function execStep(step: ActionStep): Promise<void> {
  switch (step.kind) {
    case 'hotkey': {
      if (!step.keys?.length) throw new Error('hotkey step has no keys')
      const keys = step.keys.map(resolveKey)
      await keyboard.pressKey(...keys)
      await keyboard.releaseKey(...[...keys].reverse())
      break
    }
    case 'text': {
      await keyboard.type(step.text ?? '')
      break
    }
    case 'delay': {
      await sleep(Math.min(Math.max(step.ms ?? 0, 0), 60_000))
      break
    }
    case 'launch': {
      if (!step.target) throw new Error('launch step has no target')
      const child = spawn(step.target, [], { shell: true, detached: true, stdio: 'ignore' })
      child.unref()
      break
    }
    case 'url': {
      if (!/^https?:\/\//i.test(step.url ?? '')) throw new Error(`invalid url: ${step.url}`)
      await shell.openExternal(step.url)
      break
    }
    case 'media': {
      const key = MEDIA[step.key]
      if (key === undefined) throw new Error(`unknown media key: ${step.key}`)
      await keyboard.pressKey(key)
      await keyboard.releaseKey(key)
      break
    }
    case 'mouse': {
      const button = MOUSE[step.button]
      if (button === undefined) throw new Error(`unknown mouse button: ${step.button}`)
      if (step.action === 'double') await mouse.doubleClick(button)
      else await mouse.click(button)
      break
    }
    default: {
      const unknown = step as { kind?: string }
      throw new Error(`unknown action step kind: ${unknown.kind}`)
    }
  }
}

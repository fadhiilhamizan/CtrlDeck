# CtrlDeck Wire Protocol — v1

**This document is the single source of truth** for the CtrlDeck wire format. The host mirrors it in
[`host/src/main/protocol/`](../host/src/main/protocol/) (TypeScript) and the client in
[`client/lib/core/protocol/`](../client/lib/core/protocol/) (Dart). If you change anything here, change both mirrors.

- Transport: **WebSocket**, text frames, UTF-8 **JSON**
- Default port: **3838**
- mDNS service type: **`_ctrldeck._tcp`**
- QR / deep-link URI: **`ctrldeck://<ip>:<port>?token=<token>`**

## 1. Envelope

Every message, both directions:

```jsonc
{
  "type": "button_press",     // message type, see table
  "id":   "9f1c…",            // uuid v4, unique per message
  "ts":   1720000000000,      // sender epoch millis
  "payload": { }              // type-specific body
}
```

Unknown `type`s MUST be ignored (forward compatibility).

## 2. Message types

| Direction | `type` | `payload` | Purpose |
|---|---|---|---|
| C→H | `hello` | `{deviceId, name, platform, token?}` | Handshake. First message after connect. |
| H→C | `welcome` | `{serverName, version, capabilities: string[]}` | Handshake ack. Followed immediately by `profiles`. |
| H→C | `profiles` | `Deck` | Full config push. Host is the source of truth. |
| C→H | `button_press` | `{profileId, pageId, buttonId}` | Execute that button's macro. |
| H→C | `action_result` | `{buttonId, ok, error?}` | Result of a `button_press` (drives success/error haptics). |
| C→H | `save_profiles` | `Deck` | Persist client-side edits. Host saves + re-broadcasts `profiles` to *other* clients. |
| H→C | `profile_switch` | `{profileId}` | *(Phase 3)* App-aware auto-switch: client must activate this profile. |
| H→C | `widget_update` | `{buttonId, data}` | *(Phase 4)* Live tile data (CPU %, media art, volume…). |
| C↔H | `ping` / `pong` | `{}` | Keepalive / latency probe. Reply `pong` with the same `id`. |
| H→C | `error` | `{code, message}` | Generic error (bad payload, unknown button…). |

**Handshake sequence:** connect → C:`hello` → H:`welcome` → H:`profiles` → deck is live.

**Auth (MVP):** `token` is optional and advisory (carried by the QR URI). LAN-trusted. PIN/TLS pairing is a Phase 5 concern; `capabilities` lets clients detect it later.

## 3. `Deck` schema (profiles)

Persisted by the host at `%APPDATA%/ctrldeck-host/profiles.json`.

```ts
interface Deck {
  version: number;                       // schema version, currently 1
  profiles: Profile[];
  settings: { activeProfileId?: string };
}

interface Profile {
  id: string;                            // uuid
  name: string;
  matchAppExe?: string;                  // e.g. "obs64.exe" — Phase 3 auto-switch
  grid: { cols: number; rows: number };  // 3..8 each
  pages: Page[];
}

interface Page { id: string; name: string; buttons: Button[] }

interface Button {
  id: string;
  pos: { col: number; row: number };     // 0-based cell in the grid
  label?: string;
  icon?: { kind: 'builtin' | 'png' | 'svg'; ref: string };
  //        builtin → icon name (see §5)   png/svg → data URI (Phase 2)
  style: {
    bg?: string;                          // "#RRGGBB"
    gradient?: [string, string];          // overrides bg when present
    fg?: string;                          // label/icon color
    glow?: boolean;                       // idle neon glow
  };
  action: Macro;
  widget?: unknown;                       // Phase 4 widget config, reserved
}

interface Macro { steps: ActionStep[] }
```

## 4. `ActionStep` kinds

Steps run **sequentially**; a failed step aborts the macro and reports `action_result.ok = false`.

```ts
type ActionStep =
  | { kind: 'hotkey'; keys: string[] }   // chord: pressed together, released in reverse
  | { kind: 'text';   text: string }     // typed as keystrokes
  | { kind: 'delay';  ms: number }
  | { kind: 'launch'; target: string }   // exe name or full path, spawned detached
  | { kind: 'url';    url: string }      // opened in default browser
  | { kind: 'media';  key: 'playpause' | 'next' | 'prev' | 'volup' | 'voldown' | 'mute' }
  | { kind: 'mouse';  button: 'left' | 'right' | 'middle'; action: 'click' | 'double' };
```

**Key names** (`hotkey.keys`) are case-insensitive. Accepted tokens:

- Modifiers: `ctrl`/`control`, `shift`, `alt`, `win`/`super`/`meta` (left-side), plus explicit `LeftControl`, `RightShift`, …
- Letters `a`–`z`, digits `0`–`9`, function keys `f1`–`f24`
- `enter`, `escape`/`esc`, `tab`, `space`, `backspace`, `delete`/`del`, `insert`, `home`, `end`, `pageup`, `pagedown`, `up`, `down`, `left`, `right`, `printscreen`, `capslock`
- Example chord: `["ctrl", "shift", "s"]`, `["win", "shift", "s"]`

## 5. Builtin icon names

The client maps these `icon.ref` values to Material icons: `copy`, `paste`, `cut`, `camera`, `terminal`, `globe`, `play`, `next`, `prev`, `volume_up`, `volume_down`, `mute`, `note`, `bolt`, `keyboard`, `rocket`, `code`, `mic`, `video`, `folder`, `search`, `settings`, `star`, `heart`. Unknown refs render as a generic tile icon — never an error.

## 6. Versioning rules

- `Deck.version` bumps only on breaking schema changes; hosts migrate old files on load.
- New message types / new optional fields are **non-breaking**; receivers ignore unknowns.
- `welcome.capabilities` currently: `["macros"]`. Future: `"widgets"`, `"app-aware"`, `"auth-pin"`.

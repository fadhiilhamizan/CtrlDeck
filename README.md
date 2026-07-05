# CtrlDeck

> A tactile, open-source virtual stream deck — turn your Android phone into an infinite macro pad for Windows.

CtrlDeck pairs a **Windows host** (Electron + Node/TypeScript) with an **Android client** (Flutter) over your LAN or a USB cable. Press a glowing button on your phone; CtrlDeck fires hotkeys, types text, launches apps, opens URLs, taps media keys, and chains them into timed macros on your PC.

```
 ┌──────────────── Windows Host (Electron) ─────────────────┐
 │  Tray/Window (React)  ⇄  Main process                     │
 │     • shows QR + status    • WebSocket server (:3838)     │
 │                            • mDNS advertise _ctrldeck._tcp│
 │                            • adb reverse helper (USB)     │
 │                            • nut.js macro engine          │
 │                            • profiles.json (userData)     │
 └───────▲───────────────────────────▲──────────────────────┘
         │ Wi-Fi (mDNS / QR / manual) │ USB (adb reverse tcp:3838)
         │       JSON over WebSocket  │
 ┌───────┴────────────── Android Client (Flutter) ──────────┐
 │  Connection flow  →  WS client  →  Deck grid + editor     │
 │  (Bonsoir discovery / mobile_scanner QR / manual / USB)   │
 └───────────────────────────────────────────────────────────┘
```

## Features (MVP)

- **Zero-config connect, four ways:** mDNS auto-discovery, QR-code pairing, manual IP, and USB via `adb reverse`.
- **Tactile deck grid (3×3 → 8×8):** spring-physics button presses, glow states, and custom haptic patterns.
- **Real OS-level injection:** hotkey chords, text typing, app launch, URLs, media keys, mouse clicks — powered by [nut.js](https://github.com/nut-tree/nut.js).
- **Multi-action macro engine:** chain steps with delays (`Launch Notepad → wait 1.5s → type "CtrlDeck online"`).
- **Customization:** per-button labels, neon colors, icons, multi-profile / multi-page decks — edited from the phone, persisted on the PC.

**Roadmap:** drag-and-drop rearranging, custom PNG/SVG icons, app-aware profile auto-switching (`active-win`), live smart widgets (CPU/RAM, volume mixer, Spotify art), PIN/TLS pairing, installers. See [shared/protocol.md](shared/protocol.md) — the protocol already reserves messages for these.

## Repo layout

| Path | What it is |
|---|---|
| [`host/`](host/) | Windows host — Electron + TypeScript. WS server, mDNS, QR, macro engine. |
| [`client/`](client/) | Android client — Flutter. Discovery, QR scan, tactile deck grid, editor. |
| [`shared/protocol.md`](shared/protocol.md) | Canonical wire-format spec (mirrored by host TS types & client Dart models). |

## Quick start

### 1. Windows host

Requires **Node.js ≥ 20**.

```powershell
cd host
npm install
npm run dev        # opens the CtrlDeck status window (QR code, IPs, clients)
```

> **Windows Firewall:** on first run, allow Electron/Node on **private networks** so the phone can reach port `3838`.

### 2. Android client

Requires the **Flutter SDK** (with Android toolchain). One-time bootstrap:

```powershell
cd client
./scripts/setup.ps1    # runs flutter create, injects permissions, pub get
flutter run            # phone connected with USB debugging enabled
```

### 3. Connect

| Method | How |
|---|---|
| **Auto** | Same Wi-Fi → open the app → your PC appears in the *Auto* tab → tap it. |
| **QR** | *QR* tab → scan the code shown in the host window. |
| **Manual** | *Manual* tab → type the IP + port from the host window. |
| **USB** | Enable USB debugging, plug in, run `adb reverse tcp:3838 tcp:3838` (or tray → *Enable USB mode*), then *USB* tab → Connect. |

Press **Notepad** or the **Macro** demo button — your PC obeys. Long-press any button (or tap an empty cell) to edit it.

## Troubleshooting

- **Phone can't find/reach the PC** → firewall rule for port 3838 (private networks); some routers isolate Wi-Fi clients ("AP isolation") — use QR/manual/USB.
- **`adb` not found** → install [Android platform-tools](https://developer.android.com/tools/releases/platform-tools) and add to PATH.
- **Keys don't inject** → the status window shows the injection engine state; if the native module failed to load, run `npm run fix:nutjs` in `host/`.

## License

[MIT](LICENSE) — open source, contributions welcome.

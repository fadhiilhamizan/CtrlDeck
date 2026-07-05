# CtrlDeck — Android client (Flutter)

The touch controller: discovers the Windows host, renders the tactile deck
grid, and fires macros over WebSocket. Wire format: [`../shared/protocol.md`](../shared/protocol.md).

## One-time setup

The repo commits only the Dart source + `pubspec.yaml`; the Android platform
scaffolding is generated locally:

```powershell
./scripts/setup.ps1     # Windows   (macOS/Linux: ./scripts/setup.sh)
```

The script runs `flutter create` (existing source is preserved), injects the
required permissions (INTERNET, multicast for mDNS, CAMERA for QR, VIBRATE for
haptics), bumps `minSdk` to 23, and runs `flutter pub get`.

## Run

```bash
flutter test    # protocol model tests
flutter run     # phone connected with USB debugging enabled
```

## Layout

| Path | What it is |
|---|---|
| `lib/core/protocol/` | Dart mirror of the wire format (envelope + Deck models) |
| `lib/core/network/` | `websocket_service.dart` (connection + deck state, Riverpod), `discovery_service.dart` (Bonsoir mDNS browse) |
| `lib/features/connection/` | Auto / QR / Manual / USB connection tabs |
| `lib/features/deck/` | Deck grid + `DeckButton` (spring physics, glow, haptics) |
| `lib/features/editor/` | Button editor bottom-sheet (label, color, icon, macro chain) |
| `lib/ui/` | Cyberpunk theme, haptic profiles, builtin icon map |

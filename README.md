# FizzBox

A native macOS 1:1 OLED desktop cube and LAN iPhone mirror for live AI coding agents.

Zero third-party SwiftPM dependencies · Swift 6 · macOS 15+ (with macOS 26 Native Liquid Glass support).

## What It Does

- **Out-of-the-box read-only collectors** (`SQLITE_OPEN_READONLY`):
  - **T3 Code** (`statev2.sqlite`)
  - **Codex** (`state_5.sqlite` + rollout tail)
  - **Antigravity** (`conversation_summaries.db`)
- **Opt-in non-destructive hooks** with timestamped JSON backups before every edit:
  - **Claude Code** (`~/.claude/settings.json`)
  - **Cursor** (`~/.cursor/hooks.json`)
- **Loopback HTTP ingest**: any local script or CLI can `POST` JSON status payloads to `http://127.0.0.1:41731/api/event`.
- **10 animated OLED screens**:
  - Work screens: **Glance Card**, **Agent Weather**, **Fireflies**, **Sokoban**
  - Idle / standby screens: **Clock**, **Aquarium**, **Garden**, **Lava Lamp**, **Matrix Rain**, **Sky**
- **4 hardware skins & 3 cube sizes**: `Obsidian Black`, `Ceramic White`, `Frameless Glass`, and `Native Glass` (`NSGlassEffectView` on macOS 26+, frosted `NSVisualEffectView` fallback on macOS 15), across `164pt`, `212pt`, and `260pt` with magnetic edge snapping and a click-through-when-idle below-cube dock.
- **3D-lofted Octopus companion & Asterisk indicator**: cursor gaze tracking, click-to-poke animations (`blink`, `nod`, `bounce`, `spin`), official 96×96 brand icons, and a non-overlapping T3 orchestration badge.
- **LAN iPhone OLED Mirror**: local HTTP/WebSocket server on port `41731` with Bonjour (`_fizzbox._tcp`), 6-digit pairing code gate, and pure-black PWA Screen Wake Lock support.

## Project Structure

- `Sources/FizzBoxCore` — collectors, read-only SQLite wrapper, priority state store, hook installer, local HTTP/WebSocket server
- `Sources/FizzBoxUI` — SwiftUI/AppKit non-activating cube panel, 10 animated screens, 3D octopus engine, menu bar popover, mobile mirror HTML
- `Sources/FizzBoxApp` — `@main` LSUIElement menu bar app entry point
- `Tests/` — `FizzBoxCoreTests` and `FizzBoxUITests`
- `scripts/` — app icon generator and release app bundle packager
- `web/` — bilingual landing page source, visual assets, and Koroo exporter

## Build, Test & Export

```bash
# Run unit & screen render tests
swift test

# Build FizzBox.app bundle and install to /Applications/FizzBox.app
./scripts/build-app.sh --install

# Export landing page & assets to a koroo-blog checkout
node web/export-to-koroo.mjs /path/to/koroo-blog
```

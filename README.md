# FizzBox

A 1:1 OLED display for your Mac that shows what your coding agents are doing.
Native Swift 6, local-first, and open source.

[Download for Mac](https://github.com/CClishan/fizzbox/releases/latest/download/FizzBox-macOS.dmg) ·
[Releases](https://github.com/CClishan/fizzbox/releases) ·
[Website](https://koroo.top/fizzbox)

## What it does

- Shows eight agent states with large type and color: `on it.`, `team work.`, `your turn.`,
  `over to you.`, `all set.`, `check in.`, `still there?`, and idle.
- Shows how many T3 subagents are still running for a thread. With the octopus
  enabled, the main octopus looks down at a row of mini octopuses.
- Reads **T3 Code**, **Codex**, and **Antigravity** state locally with
  `SQLITE_OPEN_READONLY`, including Antigravity CLI and Orca `agy-sessions/`.
- Adds optional, non-destructive hooks for **Claude Code** and **Cursor**,
  with timestamped backups. Any other CLI can post JSON to a loopback endpoint.
- Includes four work screens and six standby screens, four bezels, three sizes,
  and an optional 3D octopus companion.
- Runs as a non-activating floating `NSPanel` that can snap to a screen edge.
- Mirrors the same state to iPhone over a local HTTP/WebSocket server on port
  `41731`, gated by a six-digit pairing code. The mirror follows the Mac’s
  bezel, status card styling, and star or octopus companion. Its dock lets you
  browse sessions and switch between the status card and Agent Weather.
- Has no account, cloud backend, or telemetry.

## Install

1. Download `FizzBox-macOS.dmg` from the
   [latest release](https://github.com/CClishan/fizzbox/releases/latest).
2. Drag FizzBox into your Applications folder.
3. Open it. Public builds are ad-hoc signed and not Apple-notarized, so macOS
   may ask once. If you trust the download, open **System Settings → Privacy &
   Security** and choose **Open Anyway**.

Requires Apple Silicon and macOS 15 or newer. macOS 26 gains native Liquid
Glass.

## Agents

| Agent | Setup |
| --- | --- |
| T3 Code | Read automatically from the local database |
| Codex | Read automatically from local state + rollout tail |
| Antigravity | Read automatically from local summaries, Antigravity CLI, and Orca `agy-sessions/` |
| Claude Code | Opt-in hook from the menu bar |
| Cursor | Opt-in hook from the menu bar |
| Custom CLI | `POST` JSON to `http://127.0.0.1:41731/api/event` |

Orca “Needs you” cards can post to the same loopback endpoint:

```json
{
  "agent": "orca",
  "event": "needs_you",
  "bot_id": "conversation-id",
  "bot_name": "Reviewer",
  "reason": "Approve the workspace change?",
  "target_bundle_id": "com.stablyai.orca"
}
```

Hook changes create a timestamped backup first and only touch entries marked
`fizzbox-hook`. The local server binds to loopback/LAN only and requires a
pairing code for the iPhone mirror.

## Apple Watch shortcut

On iPhone, create a shortcut with **Get Contents of URL** (GET) followed by
**Show Result**. Copy the link from FizzBox’s phone mirror panel and insert
`/api/glance` before `?code=`. The response is plain text with the current card’s
status, active subagent count when available, and task title.

Turn on **Show on Apple Watch** in the shortcut’s details. Run it from Shortcuts
on the watch or add it to a watch face as a Shortcuts complication. Keep FizzBox
running and the watch able to reach the Mac on your local network. The shortcut
fetches the status when opened.

## Build

```bash
swift test
./scripts/build-app.sh
open dist/FizzBox.app
```

Install to `/Applications`:

```bash
./scripts/build-app.sh --install
```

Package a distributable DMG, ZIP, and SHA-256 file:

```bash
./scripts/package-release.sh 0.3.7 1
```

Artifacts are written to `dist/release/`.

## Landing page

The static bilingual landing page lives in `web/`. Export it into a Koroo
checkout with:

```bash
node web/export-to-koroo.mjs /path/to/koroo-blog
```

## Project structure

- `Sources/FizzBoxCore` — collectors, read-only SQLite, state store, hook
  installer, local HTTP/WebSocket server
- `Sources/FizzBoxUI` — SwiftUI/AppKit cube panel, screens, octopus motion,
  menu bar, mobile mirror
- `Sources/FizzBoxApp` — menu bar app entry point
- `Tests/` — core and screenshot-render tests
- `scripts/` — app icon, app bundle, and release packaging
- `web/` — bilingual landing page and exported visual assets

## License

FizzBox is released under the MIT License. Agent brand icons are provided by
LobeHub Icons under the MIT License; see `THIRD_PARTY_NOTICES.md`.

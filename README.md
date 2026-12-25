# CxWhip

A lightweight, native macOS Swift overlay that keeps an impatient flat-vector cowboy standing beside your terminal — ready to crack a whip, call an airstrike, summon reinforcements, shatter your window, or duel OpenAI Codex whenever a turn takes too long.

Built with pure `AppKit` + `QuartzCore`. **Zero Node.js, zero Python, zero Electron, zero external assets, and zero macOS Accessibility or Screen Recording permissions.** Visual-only (no audio) and effectively `0%` idle CPU.

## Showcase

| Airstrike | MEGA ULTRA GIGA WHIP |
| :---: | :---: |
| ![Airstrike](docs/previews/airstrike.png) | ![MEGA ULTRA GIGA WHIP](docs/previews/mega_shatter.png) |

| Reinforcements | Duel vs Codex |
| :---: | :---: |
| ![Reinforcements](docs/previews/reinforcements.png) | ![Duel vs Codex](docs/previews/duel.png) |

| Jurassic Whip | ULTIMATE WORLD DESTROYER |
| :---: | :---: |
| ![Jurassic Whip](docs/previews/jurassic.png) | ![ULTIMATE WORLD DESTROYER](docs/previews/destroyer.png) |

## Features

- **Automatic Codex CLI watching** — streams `~/.codex/sessions/YYYY/MM/DD/rollout-*.jsonl` (respects `CODEX_HOME`), handles large image-heavy rollouts, avoids false-positive payload matches, and recovers cleanly from deleted or stale sessions.
- **7 escalating flat-vector scenes**:
  1. **Classic Whip** — snappy S-loop lash with comic `CRACK!` starburst.
  2. **Call Airstrike** — walkie-talkie call (`"Air Support, come in!"`), panic sprint off-screen (`"TAKE COVER!!!"`), and 3 massive B-17 bombers dropping 16 bombs with screen shake.
  3. **Call Reinforcements** — 10-hat stickman swarm that whips in unison and retreats cleanly without stretched lashes.
  4. **MEGA ULTRA GIGA WHIP** — golden aura charge, rising sparks, shockwave rings, and full-window spiderweb glass shatter.
  5. **Duel vs Codex** — Western horse standoff with rolling tumbleweed, `3 → 2 → 1` countdown, Codex firing first, and a whip disarm.
  6. **Jurassic Whip** — Cowboy riding a roaring T-Rex across your terminal with footstep shake.
  7. **ULTIMATE WORLD DESTROYER** — aviator shades, red launch button, orbital meteor, mushroom cloud, and shattered glass.
- **Interactive cowboy** — left-click to whip, drag anywhere to reposition (saved automatically), right-click for the native menu (`Reset Position`, presets, speech bubbles toggle, auto-whip toggle, show when idle, quit).
- **Persistent preferences** — preset, toggles, and cowboy position persist in `UserDefaults`.
- **Adaptive frame rate** — `60 FPS` during active gags, `12 FPS` while idling on a working turn, and stopped (`~0%` CPU) when idle or unfocused.

## Supported Terminals

- Ghostty (`com.mitchellh.ghostty`)
- Terminal.app (`com.apple.Terminal`)
- iTerm2 (`com.googlecode.iterm2`)
- Warp (`dev.warp.Warp-Stable`)
- Kitty (`net.kovidgoyal.kitty`)
- WezTerm (`com.github.wez.wezterm`)
- Alacritty (`org.alacritty`)
- Hyper (`co.zeit.hyper`)

## Install & Uninstall

Requires macOS 12+ and Xcode Command Line Tools (`swiftc`).

```bash
make test
make install
```

Make sure `~/.local/bin` is on your `PATH`. To uninstall:

```bash
make uninstall
```

## Trigger Inside Codex CLI

Use Codex CLI's local shell prefix `!` right inside an active prompt (no tokens spent):

```text
!cxwhip demo
```

Or right-click the cowboy directly and pick any scene — even while Codex is mid-turn.

## CLI Commands

| Command | Description |
| :--- | :--- |
| `cxwhip demo` | Run all 7 scenes in sequence + completion celebration |
| `cxwhip whip` | Classic whip crack |
| `cxwhip airstrike` | Walkie-talkie + take cover sprint + 3-bomber airstrike |
| `cxwhip reinforcements` | 10-hat stickman swarm |
| `cxwhip mega` | MEGA ULTRA GIGA WHIP (spiderweb glass shatter) |
| `cxwhip duel` | Wild West horse duel vs Codex |
| `cxwhip jurassic` | Cowboy riding a roaring T-Rex |
| `cxwhip destroyer` | Orbital meteor + mushroom cloud |
| `cxwhip impatient` | Fast escalation (`5s / 12s / 20s / 28s / 36s`) |
| `cxwhip normal` | Default escalation (`15s / 30s / 45s / 60s / 75s`) |
| `cxwhip chill` | Relaxed escalation (`30s / 60s / 90s / 110s / 130s`) |
| `cxwhip on` / `off` | Enable or disable auto-whip overlay |
| `cxwhip status` | Print running status, PID, and resolved bundle path |
| `cxwhip quit` | Stop the background `CxWhip.app` process |
| `cxwhip --render-previews <dir>` | Render offscreen keyframe PNGs |
| `cxwhip --test` | Run the headless test suite |

## Architecture

- `Sources/App.swift` — dual-panel controller, context menu, `UserDefaults`, adaptive FPS timer, CLI IPC via `DistributedNotificationCenter`, and headless tests.
- `Sources/CodexWatcher.swift` — streaming JSONL session watcher with `CODEX_HOME`, deleted-file, and stale-turn recovery.
- `Sources/WindowTracker.swift` — multi-terminal window discovery, alpha/size filtering, multi-monitor height handling, and non-activating `NSPanel` setup.
- `Sources/SceneDirector.swift` — escalation presets, state machine, and 7-scene demo queue.
- `Sources/Renderer.swift`, `Sources/Characters.swift`, `Sources/Whip.swift`, `Sources/Scenes.swift` — pure CoreGraphics flat-vector rendering engine.
- `Sources/Previews.swift` — deterministic offscreen keyframe exporter.

## License

[MIT](LICENSE)

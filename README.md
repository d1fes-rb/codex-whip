# CxWhip

A lightweight, native macOS Swift overlay that keeps an impatient flat-vector cowboy standing beside your terminal — appearing automatically when Codex CLI is running, ready to crack a whip, summon reinforcements, shatter your window, call an airstrike, or duel Codex whenever a turn drags on.

Built with pure `AppKit` + `QuartzCore` + Darwin `sysctl`. **Zero Node.js, zero Python, zero Electron, zero external assets, and zero macOS Accessibility or Screen Recording permissions.** Visual-only (no audio) and effectively `0%` idle CPU.

<p align="center">
  <img src="docs/previews/demo.gif" alt="CxWhip Demo" width="640" />
</p>

## What's New in v1.1

- **New escalation order** — ramps up naturally: **`Whip` → `Reinforcements` → `MEGA ULTRA GIGA` → `Airstrike` → `Duel vs Codex`** (followed by `Jurassic Whip` and `World Destroyer` on extra-long turns).
- **Smart Codex-only visibility** — enabled by default via native Darwin `sysctl` (`e_tdev != -1 && p_comm == "codex"`). Background `codex app-server` daemons are ignored, so the cowboy appears **only** while an interactive Codex CLI session is running and disappears when you're back in a normal shell.
- **Standalone macOS install** — `make install` copies `CxWhip.app` into `~/Applications/CxWhip.app` and symlinks `~/.local/bin/cxwhip` there, so deleting your cloned repo won't break the app.
- **Native `Settings…` window** — compact AppKit panel with Escalation Speed, Cowboy Size (`75% / 100% / 125%`), visibility & `Launch at Login` toggles, per-scene `Auto-Scenes` checkboxes, `Pause 30 min`, `Reset Position`, and `Run Demo`.
- **Pause & Auto-Scene filtering** — mute auto-whip for 30 minutes with one click (or `cxwhip pause`), or opt individual scenes out of auto-escalation while keeping them manually triggerable.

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

## Escalation Timeline

| Preset | Whip | Reinforcements | MEGA ULTRA GIGA | Airstrike | Duel vs Codex |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `Impatient` | `5s` | `12s` | `20s` | `28s` | `36s` |
| `Normal` *(default)* | `15s` | `30s` | `45s` | `60s` | `75s` |
| `Chill` | `30s` | `60s` | `90s` | `110s` | `130s` |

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
git clone https://github.com/d1fes-rb/codex-whip.git
cd codex-whip
make test
make install
```

Make sure `~/.local/bin` is on your `PATH`. Start it with `open -g ~/Applications/CxWhip.app` (or turn on **Launch at Login** from the right-click menu or `Settings…` window).

To cleanly uninstall (stops the app, removes the LaunchAgent, symlink, and `~/Applications/CxWhip.app`):

```bash
make uninstall
```

## Trigger Inside Codex CLI

Use Codex CLI's local shell prefix `!` right inside an active prompt (no tokens spent):

```text
!cxwhip demo
```

Or right-click the cowboy directly for instant scenes, **Settings…**, **Pause for 30 min**, **Size**, **Speed**, **Auto-Scenes**, and **Launch at Login** — even while Codex is mid-turn.

## CLI Commands

| Command | Description |
| :--- | :--- |
| `cxwhip demo` | Run all 7 scenes in sequence + completion celebration |
| `cxwhip whip` | Classic whip crack |
| `cxwhip reinforcements` | 10-hat stickman swarm |
| `cxwhip mega` | MEGA ULTRA GIGA WHIP (spiderweb glass shatter) |
| `cxwhip airstrike` | Walkie-talkie + take cover sprint + 3-bomber airstrike |
| `cxwhip duel` | Wild West horse duel vs Codex |
| `cxwhip jurassic` | Cowboy riding a roaring T-Rex |
| `cxwhip destroyer` | Orbital meteor + mushroom cloud |
| `cxwhip impatient` / `normal` / `chill` | Switch escalation speed preset |
| `cxwhip pause` / `resume` | Pause auto-whip for 30 minutes / resume immediately |
| `cxwhip settings` | Open the native `CxWhip Settings` window |
| `cxwhip on` / `off` | Enable or disable auto-whip overlay |
| `cxwhip status` | Print running status, PID, and resolved bundle path |
| `cxwhip quit` | Stop the background `CxWhip.app` process |
| `cxwhip --render-previews <dir>` | Render offscreen keyframe PNGs |
| `cxwhip --render-gif-frames <dir>` | Render sequential frames for `make gif` |
| `cxwhip --test` | Run the headless test suite |

## Regenerating the Demo GIF

Requires `ffmpeg`:

```bash
make gif
```

## Architecture

- `Sources/App.swift` — dual-panel controller, right-click menu, `UserDefaults`, adaptive `60/12/0 FPS` timer, CLI IPC via `DistributedNotificationCenter`, and headless tests.
- `Sources/CodexWatcher.swift` — streaming JSONL session watcher with `CODEX_HOME`, deleted-file, and stale-turn recovery.
- `Sources/ProcessMonitor.swift` — native Darwin `sysctl` detector for interactive TTY `codex` processes.
- `Sources/LaunchAgent.swift` — `~/Library/LaunchAgents/local.cxwhip.plist` manager for `Launch at Login`.
- `Sources/SettingsWindow.swift` — native AppKit `Settings…` window controller.
- `Sources/WindowTracker.swift` — multi-terminal window discovery, alpha/size filtering, multi-monitor height handling, and non-activating `NSPanel` setup.
- `Sources/SceneDirector.swift` — escalation presets, v1.1 order, auto-scene filtering, pause/resume, and 7-scene demo queue.
- `Sources/Renderer.swift`, `Sources/Characters.swift`, `Sources/Whip.swift`, `Sources/Scenes.swift` — pure CoreGraphics flat-vector rendering engine with scalable cowboy sizing.
- `Sources/Previews.swift` — deterministic offscreen keyframe & GIF frame exporter.

## Credits & Inspiration

Inspired by [@simamillerr](https://www.instagram.com/simamillerr/)'s viral [Instagram Reel](https://www.instagram.com/reel/Dfr7X4xuo-Y/) (*"I built a plugin that whips Claude when it's too slow"*). Built from scratch in pure native Swift as a lightweight, zero-dependency macOS overlay for OpenAI Codex CLI.

## License

[MIT](LICENSE)

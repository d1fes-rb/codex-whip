# CxWhip

<p>
  <a href="https://github.com/d1fes-rb/codex-whip/releases/latest/download/CxWhip-macOS.zip">
    <img src="https://img.shields.io/badge/Download-CxWhip%20for%20macOS-2ea44f?style=for-the-badge&logo=apple&logoColor=white" alt="Download for macOS" />
  </a>
  <img src="https://img.shields.io/badge/macOS-12%2B-111111?style=for-the-badge" alt="macOS 12+" />
  <img src="https://img.shields.io/badge/Dependencies-Zero-0a84ff?style=for-the-badge" alt="Zero Dependencies" />
  <img src="https://img.shields.io/badge/License-MIT-f59e0b?style=for-the-badge" alt="MIT License" />
</p>

A lightweight native macOS Swift overlay that keeps an impatient flat-vector cowboy beside your terminal when OpenAI Codex CLI is running. Built with pure `AppKit` + `QuartzCore` — zero Node.js, zero Python, zero macOS permissions, visual-only, and `~0%` idle CPU.

<p align="center">
  <img src="docs/previews/demo.gif" alt="CxWhip Demo" width="560" />
</p>

## Features

- **7 escalating flat-vector scenes**: `Whip` → `Reinforcements` → `MEGA ULTRA GIGA` → `Airstrike` → `Duel vs Codex` (+ `Jurassic Whip` and `World Destroyer`).
- **Codex-only visibility**: automatically appears only while an interactive `codex` CLI session is running and hides in regular shells.
- **Interactive cowboy**: left-click to whip, drag anywhere to move, right-click for quick actions or open the native `Settings…` window.
- **Customizable**: 3 speed presets (`Impatient 5s` / `Normal 15s` / `Chill 30s`) plus custom `3–120s` slider, 3 cowboy sizes (`75% / 100% / 125%`), per-scene auto toggles, `Pause 30 min`, and `Launch at Login`.
- **Standalone macOS app**: installs cleanly into `~/Applications/CxWhip.app` + `~/.local/bin/cxwhip`.
- **Zero bloat**: pure Swift, visual-only, `0.0%` idle CPU, no Accessibility or Screen Recording prompts.

<details>
<summary><b>📸 All 6 scene screenshots</b></summary>
<br />
<table>
  <tr>
    <th width="50%">Airstrike</th>
    <th width="50%">MEGA ULTRA GIGA WHIP</th>
  </tr>
  <tr>
    <td width="50%" align="center"><img src="docs/previews/airstrike.png" alt="Airstrike" width="100%" /></td>
    <td width="50%" align="center"><img src="docs/previews/mega_shatter.png" alt="MEGA ULTRA GIGA WHIP" width="100%" /></td>
  </tr>
  <tr>
    <th width="50%">Reinforcements</th>
    <th width="50%">Duel vs Codex</th>
  </tr>
  <tr>
    <td width="50%" align="center"><img src="docs/previews/reinforcements.png" alt="Reinforcements" width="100%" /></td>
    <td width="50%" align="center"><img src="docs/previews/duel.png" alt="Duel vs Codex" width="100%" /></td>
  </tr>
  <tr>
    <th width="50%">Jurassic Whip</th>
    <th width="50%">ULTIMATE WORLD DESTROYER</th>
  </tr>
  <tr>
    <td width="50%" align="center"><img src="docs/previews/jurassic.png" alt="Jurassic Whip" width="100%" /></td>
    <td width="50%" align="center"><img src="docs/previews/destroyer.png" alt="ULTIMATE WORLD DESTROYER" width="100%" /></td>
  </tr>
</table>
</details>

## Install

### 1-Line Install (Recommended — no Gatekeeper warning)

```bash
curl -fsSL https://raw.githubusercontent.com/d1fes-rb/codex-whip/main/install.sh | bash
```

Downloads the pre-built Universal (`arm64` + `x86_64`) app from the latest release (or builds cleanly from source if no release zip is available), installs it into `~/Applications/CxWhip.app`, links `~/.local/bin/cxwhip`, and launches it.

### Manual Download

Click **[Download for macOS](https://github.com/d1fes-rb/codex-whip/releases/latest/download/CxWhip-macOS.zip)** above → unzip → drag `CxWhip.app` into `Applications` → open it.

*(If macOS blocks the unsigned app on first launch, run `xattr -cr /Applications/CxWhip.app` once.)*

### Build from Source

```bash
git clone https://github.com/d1fes-rb/codex-whip.git
cd codex-whip
make test
make install
```

## Uninstall

- **Finder:** quit CxWhip and drag `CxWhip.app` from `Applications` to Trash.
- **1-click full cleanup:** right-click the cowboy → **`Settings…`** → **`Uninstall CxWhip…`** (or run `cxwhip uninstall`). Removes Launch at Login, `~/.local/bin/cxwhip`, saved preferences, and moves `CxWhip.app` to Trash.

## Usage

Trigger scenes straight inside an active Codex CLI prompt with `!` (zero tokens spent):

```text
!cxwhip demo
```

Or right-click the cowboy directly for instant scenes, **Settings…**, **Pause for 30 min**, **Size**, **Speed**, **Auto-Scenes**, and **Launch at Login**.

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
| `cxwhip impatient` / `normal` / `chill` | Switch escalation speed (`5s` / `15s` / `30s`) |
| `cxwhip speed <3-120>` | Set custom escalation speed in seconds (e.g. `cxwhip speed 10`) |
| `cxwhip pause` / `resume` | Pause auto-whip for 30 min / resume |
| `cxwhip settings` | Open the native `CxWhip Settings` window |
| `cxwhip on` / `off` | Enable or disable auto-whip overlay |
| `cxwhip status` | Show running status and PID |
| `cxwhip uninstall` | Quit and remove CxWhip completely |
| `cxwhip quit` | Stop the background `CxWhip.app` process |

## Supported Terminals

Ghostty · Terminal.app · iTerm2 · Warp · Kitty · WezTerm · Alacritty · Hyper

## Credits & Inspiration

Inspired by [@simamillerr](https://www.instagram.com/simamillerr/)'s viral [Instagram Reel](https://www.instagram.com/reel/Dfr7X4xuo-Y/) (*"I built a plugin that whips Claude when it's too slow"*). Built from scratch in pure native Swift as a lightweight, zero-dependency macOS overlay for OpenAI Codex CLI.

## License

[MIT](LICENSE)

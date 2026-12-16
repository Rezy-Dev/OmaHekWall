# OmaHekWall

An animated wallpaper for [Omarchy](https://omarchy.org/): the floating hacking &
development tool icons from `rezydev.com`, drawn as a native Quickshell background
layer.

- **Live theme colours** — icon strokes, card tints and the ambient wash follow the
  active Omarchy theme's `colors.toml` (`accent`, `background`, fallbacks for older
  themes). Switch theme with `omarchy theme set ...` and the wallpaper recolours live.
- **Icon sets** — choose between `hacker`, `coder`, or `both` (default).
- **No Omarchy config edits** — it runs as its own Quickshell user service; the mode is
  stored in `~/.config/omahekwall/mode` and updated through the CLI.
- **Native Wayland layer** — sits on the `background` layer above Omarchy's background
  and below windows, on every monitor.
- **Animated like the website** — icons drift independently, rotate slowly, softly
  push apart and bounce off screen edges forever, without piling up.
- **Mouse gravity** — moving the pointer over the desktop shoves nearby icons away
  with the same strong “jump farther” repulsion as the website.
- **Sticky positions** — icon positions are saved to
  `~/.cache/omahekwall/state-<screen>.json`, so a screen-saver/lock cycle, resize or
  service restart never resets the layout.

![OmaHekWall preview](preview.png)

## Install

```bash
cd ~/Projects/OmaHekWall
./bin/omahekwall install
```

This links `packaging/omahekwall.service` as a user service with
`systemctl --user link`, enables it for `graphical-session.target`, and starts it now.

## Commands

```bash
omahekwall mode hacker      # security / hacking tools only (36 icons)
omahekwall mode coder       # dev / coding tools only (39 icons)
omahekwall mode both        # mix of both (default)

omahekwall start | stop | restart | status
omahekwall uninstall
```

Add `~/Projects/OmaHekWall/bin` to your `PATH`, or call `./bin/omahekwall` directly.
Mode changes apply live — no restart needed.

## Icon sets

- **Hacker:** Nmap, Burp Suite, Metasploit, NetExec, ffuf, SQLmap, Wireshark, Kali
  Linux, Hashcat, BloodHound, Mimikatz, Ghidra, IDA Pro, Volatility, Nuclei, Amass,
  Cobalt Strike, Hack The Box, HackerOne, TryHackMe, PentesterLab, OWASP, ZAP and more.
- **Coder:** React, JavaScript, TypeScript, Python, Vim, Neovim, VS Code, Arch Linux,
  Docker, Kubernetes, Git, GitHub, Postman, Go, Rust, PHP, Bash, Node.js, Nginx,
  PostgreSQL, Redis, Terraform, Ansible and more.

## How it works

- `qml/shell.qml` — Quickshell `ShellRoot`: one background `PanelWindow` per screen,
  polls `~/.local/state/omarchy/current/theme/colors.toml` and the mode file so both
  track changes live.
- `qml/IconField.qml` — per-screen icon field: drifting physics, soft separation,
  theme-tinted cards, and `MultiEffect` masks so any SVG icon can be painted in the
  current theme's accent colour.
- `qml/IconCatalog.js` + `assets/icons/` — 75 inline SVG icons split into `hacker` and
  `coder` catalogs.
- `scripts/cursor_stream.py` — tiny Hyprland IPC cursor-position streamer used for
  the mouse repulsion effect.
- `bin/omahekwall` — CLI (`mode`, `install`, `uninstall`, `start`, `stop`, `restart`,
  `status`, `run`).

If you restart Omarchy's shell (`omarchy restart shell`), run
`omahekwall restart` so the wallpaper layer is remapped above the new background layer.

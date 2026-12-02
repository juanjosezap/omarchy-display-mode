# Display Mode for Omarchy

A Windows-style **Win + P** display switcher for [Omarchy](https://omarchy.org).
Press `Super + Alt + P` (or `Super + P`, see below), pick a mode with the keyboard, done.

![Display Mode popup](preview.png)

| Key | Mode | What it does |
|-----|------|--------------|
| `1` | Laptop only | Only the primary display (the laptop panel) is on |
| `2` | Duplicate | Every external display mirrors the primary |
| `3` | Extend | All displays side by side, back where they were |
| `4` | External only | Only the external displays are on |

Press the same keys again while it is open to step to the next mode, like Win + P on Windows.
Arrow keys / `Tab` / `h j k l` also move, `Enter` applies, `Esc` closes. The current
mode is marked, and the most likely next step (Laptop only ↔ Extend) is preselected.

Made for sharing monitors between several PCs: go **Laptop only** before you switch
the monitor to another machine, then **Extend** when you come back. Your windows and
workspaces return to the external monitor.

## Install

```bash
omarchy plugin add https://github.com/juanjosezap/omarchy-display-mode --enable
```

Then add a keybinding to `~/.config/hypr/bindings.lua`. Plugins can't add keybindings
themselves, so this one line is up to you. **Recommended default: `Super + Alt + P`**,
which is free in a stock Omarchy:

```lua
o.bind("SUPER + ALT + P", "Display mode", "omarchy-shell shell summon io.github.juanjosezap.display-mode")
```

### Optional: take over `Super + P`, like Windows

Omarchy binds `Super + P` to "Pseudo window" (a tiling option that keeps a window's own
size inside its tile), which few people use. To use `Super + P` for Display Mode
instead, and keep Pseudo window on `Super + Shift + Alt + P`:

```lua
o.rebind("SUPER + P", "Display mode", "omarchy-shell shell summon io.github.juanjosezap.display-mode")
o.bind("SUPER + SHIFT + ALT + P", "Pseudo window", hl.dsp.window.pseudo())
```

Whichever key you pick, pressing it again while the popup is open moves to the next mode.
Use `summon` as shown, not `{ panel = ... }`: that form toggles, so a second press would
close the popup instead.

Update later with `omarchy plugin update io.github.juanjosezap.display-mode`. If an update
doesn't seem to take effect, restart the shell with `omarchy restart shell`.

## Remove

```bash
omarchy plugin remove io.github.juanjosezap.display-mode
```

Then delete the binding line(s) you added to `~/.config/hypr/bindings.lua` (removing the
`Super + P` override restores Omarchy's "Pseudo window"), and optionally the saved layout:

```bash
rm -rf ~/.local/state/omarchy-display-mode
```

## Command line

The switching lives in a plain script you can bind or call directly:

```bash
~/.config/omarchy/plugins/io.github.juanjosezap.display-mode/bin/display-mode laptop|mirror|extend|external|status
```

e.g. a direct key for each mode:

```lua
o.bind("SUPER + ALT + E", "Display: extend",
  "bash ~/.config/omarchy/plugins/io.github.juanjosezap.display-mode/bin/display-mode extend")
```

## How it works

- Changes are made at runtime with `hyprctl eval 'hl.monitor({...})'`, which keeps each
  monitor's resolution, refresh rate and scale. Nothing is written to `~/.config/hypr`;
  a Hyprland reload or restart returns to your configured layout.
- The **primary** display is `$DISPLAY_MODE_PRIMARY` if set, otherwise the laptop panel
  (`eDP`, `LVDS`, `DSI`), otherwise the monitor with the lowest id (desktops).
- Every time you leave Extend, the side-by-side positions are saved to
  `~/.local/state/omarchy-display-mode/layout`, and Extend restores them.
- It never turns off your last display: modes that need an external monitor do nothing
  (and say so) when none is connected.

Tip: if your monitors come back in a different order after a reload, pin their
positions in `~/.config/hypr/monitors.lua` instead of `position = "auto"`.

## Requirements

- Omarchy with the Lua Hyprland config (Hyprland 0.56+)
- `jq` and `bash` (both ship with Omarchy)

No other dependencies, no network access. The plugin never edits your config files.

## Development

```bash
bash tests/run.sh               # script tests (stubbed hyprctl)
omarchy plugin validate .       # manifest check
```

## License

MIT

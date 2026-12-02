# Display Mode — design

## Intent
A Windows-style `Win + P` for Omarchy: switch the display layout from the keyboard.
The author shares monitors between several PCs (monitor input + keyboard switch). Before
switching away they go "Laptop only" so this PC releases the external screen; when they
come back they press "Extend". The mouse-driven Display panel is too slow for this.

## Goals
- Keyboard-only popup with four modes: Laptop only (primary only), Duplicate, Extend, External only.
- Installable by anyone with `omarchy plugin add <git-url>`.
- Works on laptops (primary = built-in panel) and desktops (primary = first monitor, configurable).

## Non-goals
- Per-setup saved layouts, auto-switching on hotplug, arranging monitor positions.
- Writing to the user's `monitors.lua`. Changes are runtime only; a Hyprland
  config reload or restart returns to the configured layout.

## Anti-goals
- Never leave the user with no active screen.
- Never interpolate untrusted text (monitor names) into shell or Lua unescaped.

## Approaches considered
- **Script + Omarchy menu entry** — little code, but cannot be shared via `omarchy plugin add`.
- **Shell plugin popup (chosen)** — the only installable format; Omarchy's UI kit gives
  keyboard navigation, theming and motion.
- **Cycling key** — fastest single press, but you must watch where you land.

## Decided
- Plugin id `io.github.juanjosezap.display-mode` (the marketplace's preferred form), kind
  `panel`, opened with `omarchy-shell shell summon <id>`; a repeat press cycles modes.
- Recommended default key `Super + Alt + P` (free in stock Omarchy); taking over
  `Super + P` is documented as optional.
- Arrow keys + Enter, digits 1–4, Esc closes; current mode highlighted.
- Switching via `hyprctl eval 'hl.monitor({...})'`, which updates the existing monitor
  rule and keeps its mode/position/scale (same as Omarchy's Display panel).
- OSD confirmation after switching.
- Primary = laptop panel (`eDP|LVDS|DSI`) if present, else the first monitor by id.
- On this machine: Pseudo window moves to `Super + Shift + Alt + P`.

## Left to the builder
- Exact visuals within Omarchy's kit; which external is mirrored/used when several exist
  (all externals follow the mode).

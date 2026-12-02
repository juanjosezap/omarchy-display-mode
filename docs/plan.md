# Display Mode Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A `Super + P` popup for Omarchy that switches between Laptop only / Duplicate / Extend / External only.

**Architecture:** All switching logic lives in one bash script, `bin/display-mode`, driven by `hyprctl monitors all -j` and `hyprctl eval 'hl.monitor({...})'`. It is usable on its own (`display-mode extend`). A `panel`-kind shell plugin (`Panel.qml`) shows the four choices and runs the script.

**Tech Stack:** bash + jq, Hyprland 0.56 Lua `hl.monitor` eval API, Quickshell QML using Omarchy's `qs.Commons` / `qs.Ui`.

**Spec:** `docs/design.md`

## Global Constraints
- Plugin id `juanjosezap.display-mode`; kind `panel`; must pass `omarchy plugin validate`; no symlinks.
- Never write to `~/.config/hypr/`; runtime changes only. State goes to `${XDG_STATE_HOME:-~/.local/state}/omarchy-display-mode/layout`.
- Monitor names are only used if they match `^[A-Za-z0-9._-]+$`.
- Never disable the last enabled monitor.
- All QML `Text` uses `textFormat: Text.PlainText`; motion uses `Style.duration()`; popup appears without animation (opened many times a day).

## Findings that shape the code (verified on Hyprland 0.56.2)
- `hl.monitor({ output = X, disabled = true|false })` keeps the rule's mode and scale.
- Re-enabling a monitor whose position is `auto` can put it on the other side, so Extend must restore saved `position = "XxY"`.
- Un-mirroring with `mirror = ""` leaves that monitor's workspaces on the primary; an extra disable → enable cycle returns them.

## Review Focus
- No external connected: any mode except `laptop` shows "No external display" and changes nothing.
- Extend with no saved layout (first run, started in Laptop only): enable externals with `position = "auto"`.
- Desktop PC without a laptop panel: primary = `DISPLAY_MODE_PRIMARY` env if set, else the monitor with the lowest id.
- Monitor name with unsafe characters is skipped, never interpolated.
- Repeating the current mode is a no-op that still shows the OSD.

---

### Task 1: `bin/display-mode` script with tests

**Files:**
- Create: `bin/display-mode`, `tests/run.sh`, `tests/fixtures/*.json`

**Interfaces:**
- Produces: `display-mode <laptop|mirror|extend|external|status>`; `status` prints one of `laptop|mirror|extend|external|single`. Exit 1 with message on stderr for unusable requests.
- Tests run with a stub `hyprctl` on `PATH` that prints `$FIXTURE` for `monitors all -j` and appends each `eval` argument to `$CALLS`; a stub `omarchy` appends its args to `$CALLS`.

- [ ] Write `tests/run.sh` cases: status for extended/laptop-only/mirrored/external-only/single fixtures; `laptop` from extend saves layout file `eDP-1 0x0` / `HDMI-A-1 1200x0` and evals `disabled = true` for HDMI only; `extend` from laptop-only with saved layout evals `disabled = false, position = "1200x0"`; `extend` from mirror evals `mirror = ""`, then disable, then enable; `external` disables eDP-1; `mirror` evals `mirror = "eDP-1"`; no-external `extend` exits 1 with no eval; unsafe name skipped; desktop fixture (DP-1, DP-2) picks lowest id as primary.
- [ ] Run `bash tests/run.sh` → fails (script missing).
- [ ] Implement the script.
- [ ] Run `bash tests/run.sh` → all pass. Commit.

### Task 2: Shell plugin popup

**Files:**
- Create: `manifest.json`, `Panel.qml`, `i18n/en.json`, `i18n/es.json`

**Interfaces:**
- Consumes: `bin/display-mode` from Task 1, run as `["bash", <plugin dir>/bin/display-mode, mode]`.
- Produces: panel opened by `omarchy-shell shell toggle juanjosezap.display-mode` (Hyprland bind `{ panel = "juanjosezap.display-mode" }`).

- [ ] Root exposes `shell`, `manifest`, `open(payloadJson)`, `close()` like Omarchy's `wifiqr` panel; on open runs `status` to highlight the current mode.
- [ ] Keys: Up/Down (and Left/Right through `Util.readingKey`) move, Enter applies, `1`–`4` apply directly, Esc closes; click also applies.
- [ ] `omarchy plugin validate .` passes. Commit.

### Task 3: Install locally, rebind keys, verify, publish

- [ ] Copy the repo into `~/.config/omarchy/plugins/juanjosezap.display-mode` (real files, not a symlink), rescan, enable.
- [ ] In `~/.config/hypr/bindings.lua`: Super+P → panel; Pseudo window → Super+Shift+Alt+P. `hyprctl reload` and `hyprctl configerrors` is empty.
- [ ] Manually run each mode on this machine, ending in Extend with the original layout (eDP-1 0x0, HDMI-A-1 1200x0).
- [ ] README (install, keybinding line, CLI use, limits) + MIT LICENSE; create public repo `juanjosezap/omarchy-display-mode` and push.

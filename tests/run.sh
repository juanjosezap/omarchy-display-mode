#!/bin/bash
# Tests for bin/display-mode. Stubs hyprctl and omarchy on PATH:
#   hyprctl monitors all -j  -> prints $FIXTURE
#   hyprctl monitors -j      -> active monitors: every fixture monitor, or only
#                               the names in $ACTIVE when it is set
#   hyprctl eval <expr>      -> appends "eval <expr>" to $CALLS; replies with an
#                               error if <expr> contains $FAIL_EVAL
#   omarchy ...              -> appends "omarchy <args>" to $CALLS

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SCRIPT="$ROOT/bin/display-mode"
FIX="$ROOT/tests/fixtures"
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TMP/bin"
cat >"$TMP/bin/hyprctl" <<'EOF'
#!/bin/bash
if [[ $1 == monitors && $2 == all ]]; then cat "$FIXTURE"; exit 0; fi
if [[ $1 == monitors ]]; then
  if [[ -v ACTIVE ]]; then
    jq --arg a " $ACTIVE " '[.[] | select($a | contains(" " + .name + " ")) | .disabled = false]' "$FIXTURE"
  else
    jq '[.[] | .disabled = false]' "$FIXTURE"
  fi
  exit 0
fi
if [[ $1 == eval ]]; then
  echo "eval $2" >>"$CALLS"
  if [[ -n ${FAIL_EVAL:-} && $2 == *"$FAIL_EVAL"* ]]; then echo "error: rejected"; else echo ok; fi
  exit 0
fi
echo "unexpected hyprctl $*" >>"$CALLS"
EOF
cat >"$TMP/bin/omarchy" <<'EOF'
#!/bin/bash
echo "omarchy $*" >>"$CALLS"
EOF
chmod +x "$TMP/bin/"*

PASS=0
FAIL=0

# run <fixture> <args...>: runs the script with fresh calls log and state dir.
run() {
  local fixture=$1
  shift
  export FIXTURE="$FIX/$fixture.json" CALLS="$TMP/calls"
  : >"$CALLS"
  OUT=$(PATH="$TMP/bin:$PATH" XDG_STATE_HOME="$STATE" DISPLAY_MODE_WAIT_STEPS=2 bash "$SCRIPT" "$@" 2>"$TMP/err")
  CODE=$?
  ERR=$(cat "$TMP/err")
  LOG=$(cat "$CALLS")
}

fresh_state() {
  STATE="$TMP/state.$RANDOM"
  mkdir -p "$STATE"
}

ok() { PASS=$((PASS + 1)); }
bad() {
  FAIL=$((FAIL + 1))
  echo "FAIL: $CURRENT: $*"
  echo "  code=$CODE out=[$OUT] err=[$ERR]"
  echo "  calls:"
  sed 's/^/    /' <<<"$LOG"
}

expect_eq() { [[ $1 == "$2" ]] && ok || bad "expected [$2], got [$1]"; }
expect_log() { grep -qF -- "$1" <<<"$LOG" && ok || bad "missing call: $1"; }
expect_no_log() { grep -qF -- "$1" <<<"$LOG" && bad "unexpected call: $1" || ok; }
expect_no_eval() { grep -q '^eval' <<<"$LOG" && bad "expected no eval" || ok; }
# expect_order <a> <b>: call a appears before call b
expect_order() {
  local a b
  a=$(grep -nF -- "$1" <<<"$LOG" | head -1 | cut -d: -f1)
  b=$(grep -nF -- "$2" <<<"$LOG" | tail -1 | cut -d: -f1)
  [[ -n $a && -n $b && $a -lt $b ]] && ok || bad "expected [$1] before [$2]"
}

t() { CURRENT=$1; fresh_state; }

# ---- status ----
t "status extended";  run extended status; expect_eq "$OUT" extend
t "status laptop";    run laptop status;   expect_eq "$OUT" laptop
t "status mirror";    run mirror status;   expect_eq "$OUT" mirror
t "status external";  run external status; expect_eq "$OUT" external
t "status single";    run single status;   expect_eq "$OUT" single
t "status no eval";   run extended status; expect_no_eval

# ---- laptop ----
t "laptop from extend saves layout and disables external"
run extended laptop
expect_eq "$CODE" 0
expect_eq "$(cat "$STATE/omarchy-display-mode/layout" 2>/dev/null)" $'eDP-1 0x0\nHDMI-A-1 1200x0'
expect_log 'eval hl.monitor({ output = "HDMI-A-1", disabled = true })'
expect_no_log 'output = "eDP-1", disabled = true'
expect_log 'omarchy osd'

t "laptop from mirror un-mirrors before disabling"
run mirror laptop
expect_log 'output = "HDMI-A-1", mirror = ""'
expect_log 'output = "HDMI-A-1", disabled = true'
expect_order 'mirror = ""' 'disabled = true'

t "laptop when already laptop only is harmless"
run laptop laptop
expect_eq "$CODE" 0
expect_log 'omarchy osd'

# ---- extend ----
t "extend from laptop uses saved positions"
mkdir -p "$STATE/omarchy-display-mode"
printf 'eDP-1 0x0\nHDMI-A-1 1200x0\n' >"$STATE/omarchy-display-mode/layout"
run laptop extend
expect_eq "$CODE" 0
expect_log 'eval hl.monitor({ output = "HDMI-A-1", disabled = false, position = "1200x0" })'
expect_log 'eval hl.monitor({ output = "eDP-1", disabled = false, position = "0x0" })'

t "extend without saved layout uses auto"
run laptop extend
expect_log 'eval hl.monitor({ output = "HDMI-A-1", disabled = false, position = "auto" })'

t "extend from mirror cycles the mirrored monitor"
run mirror extend
expect_log 'output = "HDMI-A-1", mirror = ""'
expect_order 'mirror = ""' 'output = "HDMI-A-1", disabled = true'
expect_order 'output = "HDMI-A-1", disabled = true' 'output = "HDMI-A-1", disabled = false'

t "extend from external re-enables laptop panel"
mkdir -p "$STATE/omarchy-display-mode"
printf 'eDP-1 0x0\nHDMI-A-1 1200x0\n' >"$STATE/omarchy-display-mode/layout"
run external extend
expect_log 'output = "eDP-1", disabled = false, position = "0x0"'

t "extend with no external fails without changes"
run single extend
expect_eq "$CODE" 1
expect_no_eval
expect_log 'omarchy osd'

# ---- external ----
t "external enables external before disabling laptop"
run laptop external
expect_order 'output = "HDMI-A-1", disabled = false' 'output = "eDP-1", disabled = true'

t "external from extend saves layout"
run extended external
expect_eq "$(cat "$STATE/omarchy-display-mode/layout" 2>/dev/null)" $'eDP-1 0x0\nHDMI-A-1 1200x0'
expect_log 'output = "eDP-1", disabled = true'

t "external with no external fails"
run single external
expect_eq "$CODE" 1
expect_no_eval

t "external keeps laptop on when external never comes up"
ACTIVE="eDP-1" run laptop external
expect_eq "$CODE" 1
expect_no_log 'output = "eDP-1", disabled = true'
expect_log 'omarchy osd'

t "external keeps laptop on when enabling external is rejected"
FAIL_EVAL='output = "HDMI-A-1", disabled = false' run laptop external
expect_eq "$CODE" 1
expect_no_log 'output = "eDP-1", disabled = true'

t "external keeps laptop on when external disconnects mid-switch"
ACTIVE="eDP-1" run extended external
expect_eq "$CODE" 1
expect_no_log 'output = "eDP-1", disabled = true'

# ---- laptop safety ----
t "laptop keeps external on when panel never comes up"
ACTIVE="HDMI-A-1" run external laptop
expect_eq "$CODE" 1
expect_log 'output = "eDP-1", disabled = false'
expect_no_log 'output = "HDMI-A-1", disabled = true'

t "laptop keeps external on when enabling panel is rejected"
FAIL_EVAL='output = "eDP-1", disabled = false' run external laptop
expect_eq "$CODE" 1
expect_no_log 'output = "HDMI-A-1", disabled = true'

t "laptop from external enables panel before disabling external"
run external laptop
expect_eq "$CODE" 0
expect_order 'output = "eDP-1", disabled = false' 'output = "HDMI-A-1", disabled = true'

# ---- mirror ----
t "mirror mirrors external to primary"
run extended mirror
expect_log 'eval hl.monitor({ output = "HDMI-A-1", disabled = false, mirror = "eDP-1" })'
expect_no_log 'output = "eDP-1", mirror'

t "mirror from external-only re-enables primary first"
run external mirror
expect_order 'output = "eDP-1", disabled = false' 'mirror = "eDP-1"'

t "mirror with no external fails"
run single mirror
expect_eq "$CODE" 1
expect_no_eval

# ---- primary selection ----
t "desktop primary is lowest id"
run desktop laptop
expect_log 'output = "DP-2", disabled = true'
expect_no_log 'output = "DP-1", disabled = true'

t "DISPLAY_MODE_PRIMARY overrides primary"
DISPLAY_MODE_PRIMARY=DP-2 run desktop laptop
expect_log 'output = "DP-1", disabled = true'
expect_no_log 'output = "DP-2", disabled = true'

# ---- safety ----
t "unsafe monitor name is never interpolated"
run unsafe laptop
expect_no_log 'HDMI\'
expect_no_log 'HDMI"'

t "unknown mode is rejected"
run extended sideways
expect_eq "$CODE" 2
expect_no_eval

t "no argument prints usage"
run extended
expect_eq "$CODE" 2

echo
echo "passed: $PASS  failed: $FAIL"
((FAIL == 0))

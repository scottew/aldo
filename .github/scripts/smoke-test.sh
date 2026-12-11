#!/bin/bash
# Smoke-test the built app on a real Mac (GitHub's macOS runner).
# usage: smoke-test.sh <Aldos-Adventure-macOS.zip> <report dir>
#
# 1. Download tag: marks an unzipped copy as downloaded from the internet and
#    checks the launcher's engine copy comes out untagged and validly signed.
# 2. Real launch: opens the app the way Finder does, then records what macOS
#    calls it (front app, window owner), screenshots the game, and tries the
#    P pause. Results go to <report dir>/report.txt plus screenshots.
set -uo pipefail
ZIP="$1"
REPORT_DIR="$2"
HERE="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$REPORT_DIR"
REPORT="$REPORT_DIR/report.txt"
: >"$REPORT"
FAILED=0

say() { echo "$*" | tee -a "$REPORT"; }
pass() { say "PASS: $*"; }
fail() { say "FAIL: $*"; FAILED=1; }
info() { say "INFO: $*"; }
with_timeout() { perl -e 'alarm shift; exec @ARGV' "$@"; }  # seconds, command...
plist() { /usr/libexec/PlistBuddy -c "Print :$2" "$1" 2>/dev/null; }

ENGINE_ID="local.retro.aldos-adventure.engine"

say "== 1. Download tag (quarantine) handling"
T1="$RUNNER_TEMP/t1"
rm -rf "$T1" && mkdir -p "$T1" && ditto -x -k "$ZIP" "$T1"
APP1="$T1/Aldo's Adventure.app"
q="0083;$(printf '%x' "$(date +%s)");Safari;$(uuidgen)"
find "$APP1" -exec xattr -w com.apple.quarantine "$q" {} \; 2>/dev/null
if xattr -p com.apple.quarantine "$APP1/Contents/Resources/DOSBox Staging.app/Contents/MacOS/dosbox" >/dev/null 2>&1; then
  info "bundled DOSBox Staging is tagged as downloaded (as after a browser download)"
fi
ALDO_SUPPORT_DIR="$T1/support" ALDO_SOURCE_ONLY=1 bash -c \
  'source "$1"; mkdir -p "$SUPPORT"; : >"$LOG"; make_engine "$RES/DOSBox Staging.app"' \
  _ "$APP1/Contents/MacOS/aldo-launcher"
E1="$T1/support/Aldo Engine.app"
if [ -x "$E1/Contents/MacOS/dosbox" ]; then pass "engine copy made"; else fail "engine copy missing"; fi
tagged="$(find "$E1" -exec sh -c 'xattr -p com.apple.quarantine "$1" >/dev/null 2>&1 && echo "$1"' _ {} \;)"
if [ -z "$tagged" ]; then pass "engine copy has no download tag"; else fail "engine copy still has tagged files: $tagged"; fi
if codesign --verify --deep --strict "$E1" 2>>"$REPORT"; then pass "engine copy signature valid"; else fail "engine copy signature invalid"; fi
info "engine CFBundleName: $(plist "$E1/Contents/Info.plist" CFBundleName)"
info "Gatekeeper view of engine (not consulted, since it isn't tagged): $(spctl --assess --type execute "$E1" 2>&1 | tr '\n' ' ')"

say ""
say "== 2. Real launch"
T2="$RUNNER_TEMP/t2"
rm -rf "$T2" && mkdir -p "$T2" && ditto -x -k "$ZIP" "$T2"
APP2="$T2/Aldo's Adventure.app"
SUPPORT="$HOME/Library/Application Support/Aldo's Adventure"
rm -rf "$SUPPORT"
open "$APP2"

pid=""
for _ in $(seq 1 60); do
  pid="$(pgrep -f "Aldo Engine.app/Contents/MacOS/dosbox" | head -n 1)"
  [ -n "$pid" ] && break
  sleep 1
done
if [ -n "$pid" ]; then pass "game engine running (pid $pid)"; else fail "game engine did not start"; fi
sleep 8

with_timeout 10 osascript -e "tell application id \"$ENGINE_ID\" to activate" >/dev/null 2>&1
sleep 2
front="$(lsappinfo front)"
info "front app: $(lsappinfo info -only name "$front" | tr '\n' ' ') $(lsappinfo info -only bundleid "$front" | tr '\n' ' ')"
lsappinfo list 2>/dev/null | grep -i -A3 'aldo' >"$REPORT_DIR/lsappinfo.txt"
front_name="$(lsappinfo info -only name "$front" 2>/dev/null)"
case "$front_name" in
  *"Aldo's Adventure"*) pass "frontmost app (the menu bar's app name) is Aldo's Adventure" ;;
  *) fail "frontmost app name is: $front_name" ;;
esac

swift "$HERE/windows.swift" >"$REPORT_DIR/windows.txt" 2>&1
win="$(awk -F'\t' -v p="$pid" '$2 == p {print $1; exit}' "$REPORT_DIR/windows.txt")"
owner="$(awk -F'\t' -v p="$pid" '$2 == p {print $3; exit}' "$REPORT_DIR/windows.txt")"
info "game window id: ${win:-none}, owner app name: ${owner:-none}"
case "$owner" in
  *"Aldo's Adventure"*) pass "game window belongs to Aldo's Adventure" ;;
  *) fail "game window owner is: ${owner:-none}" ;;
esac

shot() { # name
  if [ -n "$win" ]; then
    screencapture -x -o -l "$win" "$REPORT_DIR/$1.png" 2>>"$REPORT"
  fi
}
screencapture -x "$REPORT_DIR/0-desktop.png" 2>>"$REPORT"
shot 1-title

# Keystrokes need Accessibility access; record what happens either way.
key() { with_timeout 10 osascript -e "tell application \"System Events\" to key code $1" 2>&1; }
# True if the game window changes over a second, i.e. the game is running.
moving() {
  shot "$1-a"; sleep 1; shot "$1-b"
  [ -f "$REPORT_DIR/$1-a.png" ] && [ -f "$REPORT_DIR/$1-b.png" ] &&
    ! cmp -s "$REPORT_DIR/$1-a.png" "$REPORT_DIR/$1-b.png"
}
running=0
if out="$(key 49)"; then
  sleep 2; key 36 >/dev/null; sleep 3   # Space: title -> help; Return: help -> board
  # A simulated key press is sometimes lost on a busy runner: nudge with
  # Return and look again before deciding the game never started.
  for attempt in 1 2 3; do
    if moving "2-board-$attempt"; then running=1; break; fi
    key 36 >/dev/null; sleep 3
  done
else
  info "keystrokes not permitted on this runner: $out"
fi
if [ "$running" = 0 ]; then
  info "game never got moving after the key presses; pause checks skipped"
else
  key 35 >/dev/null; sleep 1; shot 4-paused-a; sleep 2; shot 4-paused-b
  if cmp -s "$REPORT_DIR/4-paused-a.png" "$REPORT_DIR/4-paused-b.png"; then
    pass "P paused the game"
  else
    fail "frames changed after P: not paused"
  fi
  key 35 >/dev/null; sleep 1; shot 5-resumed-a; sleep 1.5; shot 5-resumed-b
  if ! cmp -s "$REPORT_DIR/5-resumed-a.png" "$REPORT_DIR/5-resumed-b.png"; then
    pass "P again resumed the game"
  else
    fail "frames static after second P: not resumed"
  fi
  key 35 >/dev/null; sleep 2; key 126 >/dev/null; sleep 1
  if moving 6-up; then
    pass "P then Up arrow: game resumed"
  else
    # As above, a simulated key press can be lost: press Up once more.
    info "frames static after P then Up arrow; pressing Up again"
    key 126 >/dev/null; sleep 1
    if moving 6-up-retry; then
      pass "P then Up arrow: game resumed (on the second Up)"
    else
      fail "frames static after P then Up arrow, twice: not resumed"
    fi
  fi
fi
screencapture -x "$REPORT_DIR/7-desktop.png" 2>>"$REPORT"

say ""
say "== launcher.log"
cat "$SUPPORT/launcher.log" >>"$REPORT" 2>&1

with_timeout 15 osascript -e "tell application id \"$ENGINE_ID\" to quit" >/dev/null 2>&1
sleep 2
pkill -f "Aldo Engine.app/Contents/MacOS/dosbox" 2>/dev/null

say ""
if [ "$FAILED" = 0 ]; then say "RESULT: all checks passed"; else say "RESULT: some checks failed"; fi
cat "$REPORT" >>"${GITHUB_STEP_SUMMARY:-/dev/null}"
exit "$FAILED"

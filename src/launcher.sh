#!/bin/bash
# Aldo's Adventure for macOS: launcher.
#
# Runs the original 1987 DOS game (unmodified) inside DOSBox Staging.
#
# The game runs in the app's own copy of DOSBox Staging (the "engine"),
# renamed to "Aldo's Adventure" and given Aldo's icon, so the menu bar,
# Dock and app switcher show Aldo's Adventure rather than DOSBox Staging.
# The engine is made once from, in order:
#   1. the DOSBox Staging bundled inside this app (Contents/Resources),
#   2. DOSBox Staging in /Applications or ~/Applications,
#   3. the official DOSBox Staging release, downloaded from GitHub once
#      (the user is asked first).
#
# Written for the bash 3.2 that ships with macOS.

APP_NAME="Aldo's Adventure"
ENGINE_ID="local.retro.aldos-adventure.engine"
STAGING_API="https://api.github.com/repos/dosbox-staging/dosbox-staging/releases/latest"
STAGING_SITE="https://www.dosbox-staging.org/releases/macos/"

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RES="$(cd "$HERE/../Resources" && pwd)"
SUPPORT="${ALDO_SUPPORT_DIR:-$HOME/Library/Application Support/$APP_NAME}"
ENGINE="$SUPPORT/Aldo Engine.app"
LOG="$SUPPORT/launcher.log"

log() { printf '%s %s\n' "$(date '+%H:%M:%S')" "$*" >>"$LOG"; }

# Modal dialog. Prints the button the user clicked.
dialog() { # message, buttons (AppleScript list body), default button
  osascript \
    -e 'on run argv' \
    -e "display dialog (item 1 of argv) with title \"$APP_NAME\" buttons {$2} default button \"$3\" with icon note" \
    -e 'return button returned of result' \
    -e 'end run' "$1" 2>/dev/null
}

notify() {
  osascript -e 'on run argv' \
    -e "display notification (item 1 of argv) with title \"$APP_NAME\"" \
    -e 'end run' "$1" >/dev/null 2>&1
}

fail() {
  log "ERROR: $1"
  local choice
  choice="$(dialog "$1

Details are in:
$LOG" '"Open DOSBox Staging Website", "Quit"' "Quit")"
  if [ "$choice" = "Open DOSBox Staging Website" ]; then
    open "$STAGING_SITE"
  fi
  exit 1
}

plist_get() { # plist, key
  /usr/libexec/PlistBuddy -c "Print :$2" "$1" 2>/dev/null
}

# Path of an app bundle's main executable, if it has one.
app_exe() {
  local exe
  exe="$(plist_get "$1/Contents/Info.plist" CFBundleExecutable)"
  [ -n "$exe" ] && [ -x "$1/Contents/MacOS/$exe" ] || return 1
  printf '%s' "$1/Contents/MacOS/$exe"
}

find_installed_staging() {
  local dir app
  for dir in "$RES" "/Applications" "$HOME/Applications"; do
    for app in "$dir/DOSBox Staging.app" "$dir/dosbox-staging.app"; do
      if app_exe "$app" >/dev/null; then
        printf '%s' "$app"
        return 0
      fi
    done
  done
  return 1
}

# Copy a DOSBox Staging app into ENGINE, renamed and with Aldo's icon.
make_engine() {
  local src="$1" info
  log "making engine from $src"
  rm -rf "$ENGINE"
  # Copy without the "downloaded from the internet" (quarantine) tag: macOS
  # would block the edited copy if it kept it. Some files in DOSBox Staging
  # are read-only, and a tag can only be removed from a writable file.
  ditto --noqtn "$src" "$ENGINE" >>"$LOG" 2>&1 || fail "Could not copy DOSBox Staging into $SUPPORT."
  chmod -R u+w "$ENGINE"
  info="$ENGINE/Contents/Info.plist"
  plutil -replace CFBundleName -string "$APP_NAME" "$info" &&
    plutil -replace CFBundleDisplayName -string "$APP_NAME" "$info" &&
    plutil -replace CFBundleIdentifier -string "$ENGINE_ID" "$info" &&
    plutil -replace CFBundleIconFile -string "AldoIcon" "$info" ||
    fail "Could not set up DOSBox Staging for $APP_NAME."
  plutil -remove CFBundleIconName "$info" >/dev/null 2>&1   # asset-catalog icon would win
  rm -f "$ENGINE"/Contents/Resources/*.lproj/InfoPlist.strings  # localized names would win
  cp -f "$RES/AppIcon.icns" "$ENGINE/Contents/Resources/AldoIcon.icns"
  # Last, so nothing copied in from this (downloaded) app brings a tag back.
  xattr -dr com.apple.quarantine "$ENGINE" >/dev/null 2>&1
  # The edits above break DOSBox Staging's signature; re-sign it for this Mac.
  if ! codesign --force --deep --sign - "$ENGINE" >>"$LOG" 2>&1; then
    log "WARNING: codesign failed; trying the engine anyway"
  fi
  touch "$ENGINE"   # make Finder/Dock pick up the new name and icon
}

# Pick the macOS .dmg from the GitHub release JSON on stdin.
pick_dmg_url() {
  local urls arch pick
  urls="$(grep -oE '"browser_download_url"[[:space:]]*:[[:space:]]*"[^"]+"' \
    | sed -E 's/.*"(https:[^"]+)"$/\1/' \
    | grep -iE 'mac.*\.dmg$' | grep -viE 'debug|symbol|dsym')"
  arch="$(uname -m)"
  pick="$(printf '%s\n' "$urls" | grep -i universal | head -n 1)"
  [ -n "$pick" ] || pick="$(printf '%s\n' "$urls" | grep -i "$arch" | head -n 1)"
  [ -n "$pick" ] || pick="$(printf '%s\n' "$urls" | head -n 1)"
  printf '%s' "$pick"
}

download_engine() {
  local tmp json url dmg mnt app
  tmp="$(mktemp -d "${TMPDIR:-/tmp}/aldo.XXXXXX")" || fail "Could not create a temporary folder."
  dmg="$tmp/dosbox-staging.dmg"
  mnt="$tmp/mnt"

  log "querying $STAGING_API"
  json="$(curl -fsSL --retry 2 -H 'Accept: application/vnd.github+json' "$STAGING_API")" \
    || fail "Could not reach GitHub to download DOSBox Staging. Check your internet connection and try again, or install DOSBox Staging yourself."
  url="$(printf '%s' "$json" | pick_dmg_url)"
  [ -n "$url" ] || fail "Could not find a macOS download in the latest DOSBox Staging release."

  log "downloading $url"
  notify "Downloading DOSBox Staging (one time only)…"
  curl -fL --retry 2 -o "$dmg" "$url" >>"$LOG" 2>&1 \
    || fail "The DOSBox Staging download failed. Try again later, or install it yourself."

  mkdir -p "$mnt"
  hdiutil attach -nobrowse -readonly -noautoopen -mountpoint "$mnt" "$dmg" </dev/null >>"$LOG" 2>&1 \
    || fail "Could not open the downloaded DOSBox Staging disk image."
  app="$(find "$mnt" -maxdepth 1 -name '*.app' -print | head -n 1)"
  if [ -z "$app" ]; then
    hdiutil detach "$mnt" -force >/dev/null 2>&1
    fail "The DOSBox Staging disk image did not contain an app."
  fi
  make_engine "$app"
  hdiutil detach "$mnt" -force >/dev/null 2>&1
  rm -rf "$tmp"
}

# Copy the game and configs out of the bundle to a plain, writable folder.
stage_files() {
  mkdir -p "$SUPPORT/game" "$SUPPORT/conf" || fail "Could not create $SUPPORT."
  if ! cp -f "$RES/game/"* "$SUPPORT/game/"; then
    fail "Could not copy the game files into $SUPPORT."
  fi
  if ! cp -f "$RES/conf/"*.conf "$SUPPORT/conf/"; then
    fail "Could not copy the game settings into $SUPPORT."
  fi
}

main() {
  mkdir -p "$SUPPORT" 2>/dev/null
  : >"$LOG"
  log "launcher started from $HERE"
  stage_files

  if ! app_exe "$ENGINE" >/dev/null; then
    local src choice
    if src="$(find_installed_staging)"; then
      make_engine "$src"
    else
      choice="$(dialog "$APP_NAME is a 1987 DOS game. It runs on DOSBox Staging, a free, open-source DOS emulator, which isn't on this Mac yet.

Download it now? It's a one-time download of about 40 MB from the official DOSBox Staging release on GitHub." \
        '"Quit", "Download"' "Download")"
      [ "$choice" = "Download" ] || exit 0
      download_engine
    fi
  fi

  local exe
  exe="$(app_exe "$ENGINE")" || fail "DOSBox Staging was set up but could not be started."
  log "running $exe"
  # ALDO.BAT loads PKEY.COM (P pauses) and then runs the game.
  exec "$exe" --noprimaryconf --nolocalconf \
    --conf "$SUPPORT/conf/common.conf" --conf "$SUPPORT/conf/staging.conf" \
    --exit "$SUPPORT/game/ALDO.BAT"
}

if [ "${ALDO_SOURCE_ONLY:-}" != 1 ]; then
  main "$@"
fi

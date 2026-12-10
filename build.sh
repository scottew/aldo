#!/bin/bash
# Build "Aldo's Adventure.app" and its distributable zip.
#
# usage: ./build.sh [path to Aldo.zip] [out dir]
#
# To bundle DOSBox Staging inside the app (no download on first launch), set:
#   DOSBOX_APP=path/to/DOSBox Staging.app   the official app, unmodified
#   DOSBOX_LICENSE=path/to/LICENSE          its GPL-2.0 license text
#   DOSBOX_VERSION=v0.83.1                  for the source-code notice
# Output: Aldos-Adventure-macOS.zip with DOSBox Staging bundled, otherwise
# Aldos-Adventure-macOS-lite.zip (downloads DOSBox Staging on first launch).
#
# Needs: python3 with Pillow, nasm, zip, unzip.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
SRC="$ROOT/src"
ZIP_IN="${1:-$ROOT/game/Aldo.zip}"
OUT="${2:-$ROOT/dist}"
STAGE="$OUT/.stage"
PKG="$STAGE/pkg"
APP="$PKG/Aldo's Adventure.app"
RES="$APP/Contents/Resources"

rm -rf "$STAGE"
mkdir -p "$STAGE/unzip" "$APP/Contents/MacOS" "$RES/game" "$RES/conf"

# Original game files, unmodified (DOS 8.3 upper-case names).
unzip -q "$ZIP_IN" -d "$STAGE/unzip"
cp "$STAGE/unzip/Aldo.exe"    "$RES/game/ALDO.EXE"
cp "$STAGE/unzip/Aldo.doc"    "$RES/game/ALDO.DOC"
cp "$STAGE/unzip/file_id.diz" "$RES/game/FILE_ID.DIZ"

# P-to-pause helper, and the batch file that loads it before the game.
nasm -f bin -o "$RES/game/PKEY.COM" "$SRC/dos/pkey.asm"
printf '@echo off\r\nPKEY\r\nALDO\r\n' > "$RES/game/ALDO.BAT"

cp "$SRC/Info.plist" "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"
cp "$SRC/launcher.sh" "$APP/Contents/MacOS/aldo-launcher"
chmod 755 "$APP/Contents/MacOS/aldo-launcher"
cp "$SRC/conf/"*.conf "$RES/conf/"
python3 -I "$SRC/make_icon.py" "$SRC/aldo-portrait.png" "$STAGE/icon"
cp "$STAGE/icon/AppIcon.icns" "$RES/AppIcon.icns"
cp "$SRC/Read Me First.txt" "$PKG/Read Me First.txt"

ZIP_NAME="Aldos-Adventure-macOS-lite.zip"
EXTRA=()
if [ -n "${DOSBOX_APP:-}" ]; then
  [ -x "$DOSBOX_APP/Contents/MacOS/dosbox" ] || { echo "not a DOSBox Staging app: $DOSBOX_APP" >&2; exit 1; }
  : "${DOSBOX_LICENSE:?set DOSBOX_LICENSE to DOSBox Staging\'s license file}"
  : "${DOSBOX_VERSION:?set DOSBOX_VERSION, e.g. v0.83.1}"
  if command -v ditto >/dev/null; then
    ditto "$DOSBOX_APP" "$RES/DOSBox Staging.app"
  else
    cp -a "$DOSBOX_APP" "$RES/DOSBox Staging.app"
  fi
  {
    echo "This download includes DOSBox Staging $DOSBOX_VERSION, unmodified, inside"
    echo "Aldo's Adventure.app/Contents/Resources/DOSBox Staging.app."
    echo
    echo "DOSBox Staging is free software under the GNU General Public License,"
    echo "version 2 (below). Its complete source code for this version is at:"
    echo "  https://github.com/dosbox-staging/dosbox-staging/tree/$DOSBOX_VERSION"
    echo
    echo "------------------------------------------------------------------------"
    echo
    cat "$DOSBOX_LICENSE"
  } > "$PKG/DOSBox Staging License.txt"
  EXTRA=("DOSBox Staging License.txt")
  ZIP_NAME="Aldos-Adventure-macOS.zip"
fi

# Zip with Unix permissions and symlinks so the app survives unzipping.
mkdir -p "$OUT"
rm -f "$OUT/$ZIP_NAME"
(cd "$PKG" && TZ=UTC zip -q -r -X -y "$OUT/$ZIP_NAME" "Aldo's Adventure.app" "Read Me First.txt" ${EXTRA[@]+"${EXTRA[@]}"})
rm -rf "$STAGE"
echo "built: $OUT/$ZIP_NAME"

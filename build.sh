#!/bin/bash
# Build "Aldo's Adventure.app" and the distributable zip.
# usage: ./build.sh [path to Aldo.zip] [out dir]
# Needs: python3 with Pillow, nasm, zip, unzip.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
SRC="$ROOT/src"
ZIP_IN="${1:-$ROOT/game/Aldo.zip}"
OUT="${2:-$ROOT/dist}"
STAGE="$OUT/.stage"
PKG="$STAGE/pkg"
APP="$PKG/Aldo's Adventure.app"

rm -rf "$STAGE"
mkdir -p "$STAGE/unzip" "$APP/Contents/MacOS" "$APP/Contents/Resources/game" "$APP/Contents/Resources/conf"

# Original game files, unmodified (DOS 8.3 upper-case names).
unzip -q "$ZIP_IN" -d "$STAGE/unzip"
cp "$STAGE/unzip/Aldo.exe"    "$APP/Contents/Resources/game/ALDO.EXE"
cp "$STAGE/unzip/Aldo.doc"    "$APP/Contents/Resources/game/ALDO.DOC"
cp "$STAGE/unzip/file_id.diz" "$APP/Contents/Resources/game/FILE_ID.DIZ"

# P-to-pause helper, and the batch file that loads it before the game.
nasm -f bin -o "$APP/Contents/Resources/game/PKEY.COM" "$SRC/dos/pkey.asm"
printf '@echo off\r\nPKEY\r\nALDO\r\n' > "$APP/Contents/Resources/game/ALDO.BAT"

cp "$SRC/Info.plist" "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"
cp "$SRC/launcher.sh" "$APP/Contents/MacOS/aldo-launcher"
chmod 755 "$APP/Contents/MacOS/aldo-launcher"
cp "$SRC/conf/"*.conf "$APP/Contents/Resources/conf/"
python3 -I "$SRC/make_icon.py" "$SRC/aldo-portrait.png" "$STAGE/icon"
cp "$STAGE/icon/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
cp "$SRC/Read Me First.txt" "$PKG/Read Me First.txt"

# Zip with Unix permissions so the launcher stays executable after unzip.
mkdir -p "$OUT"
rm -f "$OUT/Aldos-Adventure-macOS.zip"
(cd "$PKG" && TZ=UTC zip -q -r -X -y "$OUT/Aldos-Adventure-macOS.zip" "Aldo's Adventure.app" "Read Me First.txt")
rm -rf "$STAGE"
echo "built: $OUT/Aldos-Adventure-macOS.zip"

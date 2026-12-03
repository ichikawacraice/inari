#!/usr/bin/env bash
set -euo pipefail

raiz="$(cd "$(dirname "$0")/.." && pwd)"
cd "$raiz"

swift build -c release
produtos="$(swift build -c release --show-bin-path)"

app="$raiz/build/Inari.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Helpers" "$app/Contents/Resources"

cp "$produtos/Inari" "$app/Contents/MacOS/Inari"
cp "$produtos/inari-hook" "$app/Contents/Helpers/inari-hook"
cp -R "$produtos/Inari_Inari.bundle" "$app/Contents/Resources/"
cp "$raiz/scripts/Info.plist" "$app/Contents/Info.plist"

codesign --force --deep -s - "$app"
echo "$app"

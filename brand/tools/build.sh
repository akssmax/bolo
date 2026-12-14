#!/bin/sh
# Regenerates every Bolo brand asset, then builds AppIcon.icns and the hi-dpi DMG background TIFF.
set -e
BRAND="$(cd "$(dirname "$0")/.." && pwd)"
swift "$BRAND/tools/make_brand.swift"
TMP="$(mktemp -d)/AppIcon.iconset"
mkdir -p "$TMP"
cp "$BRAND"/AppIcon.appiconset/icon_*.png "$TMP"/
iconutil -c icns -o "$BRAND/AppIcon.icns" "$TMP"
rm -rf "$(dirname "$TMP")"
tiffutil -cathidpicheck "$BRAND/extras/dmg-background.png" "$BRAND/extras/dmg-background@2x.png" -out "$BRAND/extras/dmg-background.tiff" >/dev/null
echo "Built $BRAND/AppIcon.icns and extras/dmg-background.tiff"

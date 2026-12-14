#!/usr/bin/env bash
# Copies the brand files the website needs from ../brand into public/assets/.
# Rerun whenever the brand changes (the caret is still being redesigned):
#   ./scripts/sync-brand.sh
# The brand folder is the single source of truth; never edit the copies by hand.
set -euo pipefail

SITE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BRAND_DIR="${BRAND_DIR:-$SITE_DIR/../brand}"
OUT="$SITE_DIR/public/assets"

if [[ ! -d "$BRAND_DIR" ]]; then
  echo "Brand folder not found at $BRAND_DIR (set BRAND_DIR to override)" >&2
  exit 1
fi

mkdir -p "$OUT/fonts" "$OUT/logo" "$OUT/icons"

copy() { # copy <src relative to brand> <dest relative to assets>
  local src="$BRAND_DIR/$1" dest="$OUT/$2"
  if [[ ! -f "$src" ]]; then echo "missing: $1" >&2; exit 1; fi
  cp "$src" "$dest"
  echo "  $1 -> assets/$2"
}

echo "Syncing brand from $BRAND_DIR"
# Font (SIL OFL 1.1: the licence travels with the font)
copy fonts/Manrope-Variable-latin.woff2   fonts/Manrope-Variable-latin.woff2
copy fonts/OFL.txt                        fonts/OFL.txt
# Logo
copy logo/bolo-mark.svg                   logo/bolo-mark.svg
copy logo/bolo-mark-on-dark.svg           logo/bolo-mark-on-dark.svg
copy logo/bolo-lockup-light.svg           logo/bolo-lockup-light.svg
copy logo/bolo-lockup-dark.svg            logo/bolo-lockup-dark.svg
# Favicons, touch icon, manifest icons, social card
copy extras/favicon.svg                   icons/favicon.svg
copy extras/favicon-32.png                icons/favicon-32.png
copy extras/apple-touch-icon-180.png      icons/apple-touch-icon-180.png
copy AppIcon.appiconset/icon_256x256.png  icons/icon-256.png
copy AppIcon.appiconset/icon_256x256@2x.png icons/icon-512.png
copy extras/social-preview.png            social-preview.png

# Press kit downloads (/press): every lockup and mark as SVG and PNG, plus the app icon.
mkdir -p "$OUT/press"
for name in bolo-lockup-light bolo-lockup-dark bolo-lockup-black bolo-lockup-white \
            bolo-mark bolo-mark-on-dark bolo-mark-black bolo-mark-white; do
  copy "logo/$name.svg" "press/$name.svg"
  copy "logo/$name.png" "press/$name.png"
done
copy AppIcon-1024.png                     press/bolo-app-icon-1024.png

# Browsers ask for /favicon.ico at the root; serve the 32 px PNG under that name.
cp "$OUT/icons/favicon-32.png" "$SITE_DIR/public/favicon.ico"
echo "  extras/favicon-32.png -> favicon.ico"
echo "Done."

# Cache-bust the copied files (assets are cached for a year).
"$SITE_DIR/scripts/bump-assets.sh"

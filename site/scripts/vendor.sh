#!/usr/bin/env bash
# Copies third-party browser bundles from node_modules into public/assets/vendor/, so the
# site serves them from its own origin (no CDNs). Run after `npm install` or `npm update motion`:
#   npm run vendor
set -euo pipefail
SITE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$SITE_DIR/node_modules/motion"
OUT="$SITE_DIR/public/assets/vendor/motion"
if [[ ! -f "$SRC/dist/motion.js" ]]; then
  echo "motion is not installed. Run: npm install" >&2
  exit 1
fi
mkdir -p "$OUT"
# dist/motion.js is Motion's standalone, minified UMD browser bundle. Loaded with
# <script type="module"> it defines window.Motion (animate, scroll, inView, stagger, spring, hover, press).
cp "$SRC/dist/motion.js" "$OUT/motion.js"
cp "$SRC/LICENSE.md" "$OUT/LICENSE.md"
VERSION="$(node -p "require('$SRC/package.json').version" 2>/dev/null || echo unknown)"
echo "$VERSION" > "$OUT/VERSION"
echo "Vendored motion $VERSION -> public/assets/vendor/motion/"
"$SITE_DIR/scripts/bump-assets.sh"

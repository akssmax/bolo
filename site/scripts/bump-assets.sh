#!/usr/bin/env bash
# /assets/* is cached for a year (see public/_headers), so every reference carries ?v=<stamp>.
# Run this after changing anything under public/assets/ so browsers fetch the new files.
set -euo pipefail
SITE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STAMP="$(date +%Y%m%d%H%M)"
cd "$SITE_DIR/public"
find . -path ./assets/vendor -prune -o \( -name '*.html' -o -name '*.css' -o -name '*.webmanifest' -o -name '*.js' \) -type f -print0 |
  xargs -0 sed -i.bak -E "s/\?v=[0-9]{12}/?v=$STAMP/g"
find . -name '*.bak' -type f -delete
echo "Asset version set to $STAMP"

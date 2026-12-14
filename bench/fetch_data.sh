#!/bin/zsh
# Step 1: download the four small test sets into bench/data/ (gitignored). Needs ffmpeg.
# Usage: ./fetch_data.sh [en-us en-gb en-in hinglish]
set -euo pipefail
cd "$(dirname "$0")"
python3 -I scripts/fetch_data.py "$@"

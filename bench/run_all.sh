#!/bin/zsh
# Whole benchmark, end to end. Each step can also be run on its own (see README.md).
set -euo pipefail
cd "$(dirname "$0")"
./fetch_data.sh
python3 -I scripts/fetch_models.py
swift build -c release --package-path asr
python3 -I scripts/run_asr.py
uv run python scripts/score.py
asr/.build/release/cleanbench cleanup/cases.jsonl cleanup/prompt.txt results/raw/cleanup_swift.jsonl
uv run python cleanup/run_mlx.py mlx-community/Qwen3.5-0.8B-4bit qwen3.5-0.8b-4bit
uv run python cleanup/run_mlx.py mlx-community/Qwen3.5-2B-4bit qwen3.5-2b-4bit
uv run python cleanup/score_cleanup.py

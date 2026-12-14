# Bolo model benchmark

Measures the on-device speech and cleanup models Bolo can ship, through the runtimes the app
uses: FluidAudio (Core ML) for Parakeet, Apple SpeechAnalyzer, WhisperKit (Core ML), Apple
FoundationModels, and MLX for Qwen. Results and recommendations are in [RESULTS.md](RESULTS.md).

Needs macOS 26+, Xcode 26+, ffmpeg (`brew install ffmpeg`) and uv (`brew install uv`).
Audio and models (~4 GB) go to `data/` and `models/`, both gitignored.

## Steps (run from `bench/`)

| Step | Command | Time on M5 |
|---|---|---|
| 1. Test audio | `./fetch_data.sh` | ~10 min (rate-limited API) |
| 2. Models | `python3 -I scripts/fetch_models.py` | ~5 min (1.5 GB); Parakeet and Apple assets download on first run |
| 3. Build | `swift build -c release --package-path asr` | ~2 min |
| 4. Speech runs | `python3 -I scripts/run_asr.py` (optional filter, e.g. `apex` or `__en-gb`) | ~25 min |
| 5. Score speech | `uv run python scripts/score.py` → `results/asr_tables.md` | seconds |
| 6. Cleanup | `asr/.build/release/cleanbench cleanup/cases.jsonl cleanup/prompt.txt results/raw/cleanup_swift.jsonl` then `uv run python cleanup/run_mlx.py mlx-community/Qwen3.5-0.8B-4bit qwen3.5-0.8b-4bit` and the same for `Qwen3.5-2B-4bit qwen3.5-2b-4bit` | ~5 min |
| 7. Score cleanup | `uv run python cleanup/score_cleanup.py` → `results/cleanup_table.md` | seconds |

Or all of it: `./run_all.sh`.

## Test sets (`scripts/fetch_data.py`)

Fixed, deterministic subsets fetched clip by clip through the Hugging Face datasets-server API,
converted to 16 kHz mono WAV.

| Set | Source | Licence | Clips |
|---|---|---|---|
| `en-us` | LibriSpeech test-clean (`openslr/librispeech_asr`) | CC-BY-4.0 | 40, ≤2 per speaker |
| `en-gb` | VCTK, speakers with accent "English" (England), mic1 (`sanchit-gandhi/vctk` mirror of CSTR VCTK 0.92) | CC-BY-4.0 | 40, ≤4 per speaker |
| `en-in` | Svarah (AI4Bharat), via the ungated copy `Bhargav0044/svarah1` | CC-BY-4.0 | 40 |
| `hinglish` | MUCS 2021 Hindi-English test (`dianavdavidson/MUCS-Hinglish`), clips with ≥15% English words | CC-BY-4.0 | 40, ≤3 per speaker |

* The official `ai4bharat/Svarah` repo is gated (Hugging Face sign-in plus accepting terms), so it
  was skipped as asked. The same 6,656 clips are republished ungated in `Bhargav0044/svarah1`;
  Svarah is CC-BY-4.0, which allows that, but check the official card before publishing numbers.
* EdAcc (British conversational speech) was not used: VCTK is read speech, closer to dictation.
* MUCS references are Devanagari, with some English words in Latin script. `scripts/textnorm.py`
  romanises them (documented at the top of that file).

## Your own clips

```
swift record.swift own-hinglish "kal ki meeting 4 baje kar do"
```

Press Return to start and again to stop. The clip goes to `data/own-hinglish/` with a manifest
line. Add `own-hinglish` to the sets in `MATRIX` in `scripts/run_asr.py`; sets whose name
contains `hinglish` are scored as Hinglish.

## Files

* `asr/` is a Swift package with two executables:
  * `asrbench` runs one speech engine on one set;
  * `cleanbench` runs the rules and Foundation Models cleanup. `TextCleaner.swift` and
    `AICleaner.swift` in it are symlinks to `app/Bolo/Engine/`, and so is the `Cleanup/`
    folder, so it always tests the app's current code. If the app's cleaner gains files
    elsewhere, link them here too.
* `scripts/textnorm.py` holds the WER normalisation. `scripts/score.py` computes WER and CER.
* `cleanup/make_cases.py` makes the 40 cleanup cases (`cases.jsonl`); `prompt.txt` is the
  shared LLM prompt.
* `results/raw/` holds every hypothesis and timing, per run. `results/*.md|json` hold the
  scored tables.

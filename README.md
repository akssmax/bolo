# Bolo (working name)

Open-source, on-device voice dictation for Mac, an alternative to Wispr Flow. Hold a key, speak, and polished text appears in any app. Speech recognition and cleanup run on the Mac; no cloud, no account. Mac first; Windows and web later.

## Links
- Research and Mac-first plan (doc): https://claude.ai/artifact/Aw8QCG4335SQFe2gJQixcD
- Liquid Glass mockups (design canvas): https://claude.ai/artifact/XHs93eQ6HGX1U4HqRSQbLU
  - Canvas source: `design/project/` (canvas slug `f54cf58e-43c5-4fb1-a461-dd4acb9f1f59`)
- Build it yourself (fork, build and run your own copy, by hand or with a coding agent): [`/build` on the website](site/src/pages/build.html)

## In brief
- Native Swift/SwiftUI menu-bar app with Liquid Glass. Needs macOS 26+ on Apple silicon.
- Speech, all on-device: Parakeet TDT 0.6B v2 via FluidAudio (English, default) and Apple's built-in speech recognition (no download; also used for Hinglish via English (India)). Bolo doesn't train its own models.
- Cleanup: rules first (fillers, backtracking, lists, numbers, ₹/lakh), then Apple Foundation Models for English. Hinglish, code editors and the Raw style stay rules-only.
- Personal: dictionary with sounds-like fixes and learning from your corrections, snippets, per-app styles, US/UK/Indian spelling, command mode, accent colour.
- Edge: Indian English and Hinglish (Roman script output).
- Ships as a self-signed DMG with Sparkle updates (no Apple notarisation; see `docs/INSTALL.md`). Licence: MIT.

## Build

The Mac app lives in `app/` (phase 1: menu-bar app, push-to-talk, Apple Speech and Parakeet, rule cleanup, paste, history). Needs macOS 26+ and Xcode 26+ (built with Xcode 27.2 on macOS 27).

```bash
cd app
xcodegen generate        # only after adding/removing files; Bolo.xcodeproj is committed
open Bolo.xcodeproj      # then ⌘R
```

Command line: `xcodebuild -project app/Bolo.xcodeproj -scheme Bolo -derivedDataPath app/build build`, tests with `… test`. The first build fetches FluidAudio (Swift package, ~100 MB).

Signing: ad-hoc by default. macOS ties the Accessibility permission to the signature, so with ad-hoc builds you must re-allow Bolo after every rebuild. To keep it, add a git-ignored `app/Local.xcconfig` with `CODE_SIGN_IDENTITY = Apple Development` and `DEVELOPMENT_TEAM = <your team id>`.

First run: Bolo appears in the menu bar (no Dock icon) and opens a setup window. Allow **Microphone**, then switch Bolo on in **System Settings › Privacy & Security › Accessibility**. For the fn key, set **System Settings › Keyboard › Press 🌐 key to › Do Nothing**. Then hold fn in any text field, speak, and let go. Double-tap fn for hands-free (tap again to stop), Esc cancels.

## Model results

Benchmarked on an M5 with macOS 27 (`bench/`; full tables, method and M1 estimates in [bench/RESULTS.md](bench/RESULTS.md)):

- English (US, UK, India): **Parakeet v2**. WER 1.1% US, 0.4% UK, 6.2% Indian English; 150× real time; 0.06 s after you stop. Apple en-IN was worse on Indian speakers (8.9%), so it is only the no-download fallback.
- Hinglish: **Apple SpeechTranscriber hi-IN**. On macOS 27 it writes Roman-script Hinglish: 26.5% loose WER / 17.5% CER on MUCS 2021, against 35.1% / 24.6% for Whisper-Hindi2Hinglish-Apex. Apex stays an optional download until we test on our own recordings.
- Cleanup: rules for everything; add Foundation Models for English only, because it translates Hinglish into English. Qwen3.5 0.8B and 2B added nothing on our 40 cases, so they are out of the plan for now.

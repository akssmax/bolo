# Bolo (working name)

Open-source, on-device voice dictation for Mac, an alternative to Wispr Flow. Hold a key, speak, and polished text appears in any app. Speech recognition and cleanup run on the Mac; no cloud, no account. Mac first; Windows and web later.

## Links
- Research and Mac-first plan (doc): https://claude.ai/artifact/Aw8QCG4335SQFe2gJQixcD
- Liquid Glass mockups (design canvas): https://claude.ai/artifact/XHs93eQ6HGX1U4HqRSQbLU
  - Canvas source: `design/project/` (canvas slug `f54cf58e-43c5-4fb1-a461-dd4acb9f1f59`)

## Plan in brief
- Native Swift/SwiftUI menu-bar app, Liquid Glass on macOS 26 (min macOS 14 TBD).
- Speech: Parakeet TDT via FluidAudio (English default), Whisper large-v3-turbo via WhisperKit (99 languages, Hindi), Apple SpeechAnalyzer (en-IN, no download).
- Cleanup: Apple Foundation Models on macOS 26; llama.cpp small model fallback.
- Edge: Indian English and Hinglish (Roman script output).
- Ship: notarised DMG + Sparkle + Homebrew cask. Licence: MIT (to confirm).
- Reuse from Steady (`~/Speech-test`): AudioPipeline, LiveTranscriber (SpeechAnalyzer en-IN), Coach (Foundation Models).

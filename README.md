<p align="center">
  <img src="site/public/assets/social-preview.png" alt="Bolo: hold a key, speak, and polished text appears in any app" width="760">
</p>

<p align="center">
  <b>Private voice dictation for Mac.</b> Hold a key, speak, and clean, punctuated text appears wherever your cursor is.<br>
  Everything runs on your Mac: no cloud, no account, no subscription.
</p>

<p align="center">
  <a href="https://bolo.akshaysaini.xyz/download"><b>Download for Mac</b></a> ·
  <a href="https://bolo.akshaysaini.xyz">Website</a> ·
  <a href="https://bolo.akshaysaini.xyz/install">Install guide</a> ·
  <a href="https://bolo.akshaysaini.xyz/changelog">Changelog</a> ·
  <a href="https://bolo.akshaysaini.xyz/roadmap">Roadmap</a>
</p>

<p align="center">
  <a href="https://github.com/akssmax/bolo/releases/latest"><img alt="Latest release" src="https://img.shields.io/github/v/release/akssmax/bolo?label=release"></a>
  <img alt="macOS 26+ on Apple silicon" src="https://img.shields.io/badge/macOS-26%2B%20·%20Apple%20silicon-black">
  <a href="LICENSE"><img alt="MIT licence" src="https://img.shields.io/badge/licence-MIT-blue"></a>
</p>

---

**Bolo** (बोलो, Hindi for "speak") is a free, open-source alternative to Wispr Flow. It understands US, British and Indian English, and Hinglish written in Roman script.

<p align="center">
  <img src="docs/screenshots/pill.png" alt="The Bolo pill while recording: a red dot, a waveform, the words as you say them, a timer, and cancel and done buttons" width="620">
</p>

## How it works

| | |
|---|---|
| **Hold fn** | Speak, let go, and Bolo types the text into the app you're in. Your words scroll by in the pill as you talk. |
| **Double-tap fn** | Hands-free: talk as long as you like, tap fn again to finish. Or hold fn and press Space. |
| **fn + Control** | Command mode: select text and say "make this shorter", "more formal" or "bullet points". |
| **⌃ ⌘ V** | Paste your last dictation again. |
| **Esc** | Cancel. Nothing is typed. |

You can pick a different key in Settings if you'd rather not use fn.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-general-dark.png">
  <img src="docs/screenshots/settings-general-light.png" alt="General settings: dictation key, hands-free, cancel, and English, Hinglish or Auto" width="100%">
</picture>

## What it does

### Cleans up as you'd write it

Bolo removes "um" and "like", handles self-corrections ("3 pm, no wait, 4 pm" → "4 pm", "nahi, 5 baje"), and formats lists ("one… two… three", even "pehla, doosra"), numbers, times, emails, URLs, ₹, lakh and crore. Say "comma", "new line" or "question mark" when you want to be exact. For English, Apple's on-device Foundation Models can polish the result further.

### Writes for the app you're in

Per-app styles: formal for Mail, casual for Slack and WhatsApp, as-said for code editors and AI chats. Pick US, UK or Indian spelling and phrasing, and English, Hinglish or Auto for each app.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-language-style-dark.png">
  <img src="docs/screenshots/settings-language-style-light.png" alt="Language and style settings: US, UK or Indian spelling, Hinglish, and per-app styles for Mail, Slack, WhatsApp, Cursor and Notes" width="100%">
</picture>

### Learns your words

A personal dictionary for names and jargon, with how they sound ("zero dha" → Zerodha). Fix a word once and Bolo remembers it. An optional **AI and dev** starter pack gets Claude Code, MCP server, GitHub, Kubernetes and about 70 more right, while your own words always win.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-dictionary-dark.png">
  <img src="docs/screenshots/settings-dictionary-light.png" alt="Dictionary settings: add a word with how it sounds, learn from corrections, and the AI and dev starter pack" width="100%">
</picture>

### Snippets

Say a short cue and get a longer block of text: your booking link, address, standup template or sign-off. Add `{date}`, `{day}` or `{time}` and Bolo fills them in. Limit a snippet to certain apps if you like.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-snippets-dark.png">
  <img src="docs/screenshots/settings-snippets-light.png" alt="Snippets settings: a list of cues like my booking link and my standup, with the text Bolo types" width="100%">
</picture>

### Command mode

Select any text, hold **fn + Control** and say what to change. Bolo shows before and after, and you choose Replace, Copy or Try again. English only, using Apple's on-device model.

<p align="center">
  <img src="docs/screenshots/command-mode.png" alt="Command mode card: the instruction make this shorter, the 38-word original and a 16-word rewrite, with Replace, Copy and Try again" width="440">
</p>

### Hinglish

"Kal 3 baje milte hain, theek hai?" comes out the way you'd type it, in Roman script, never translated. Set Hinglish for WhatsApp and English for Mail, or let Auto decide.

### Your models, on your Mac

Parakeet v2 for fast, accurate English (a one-time 480 MB download), or Apple's built-in speech recognition with nothing to download. An optional dictionary boost checks your own words against the audio.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-models-dark.png">
  <img src="docs/screenshots/settings-models-light.png" alt="Models settings: Parakeet v2, Apple Speech, the dictionary boost and Apple Foundation Models for cleanup" width="100%">
</picture>

### Private by design

Audio and text stay on your Mac. No account, no analytics, no crash reports. The network is used only for model downloads you start and for update checks. History lives on your Mac and you can search or delete it any time.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/settings-privacy-dark.png">
  <img src="docs/screenshots/settings-privacy-light.png" alt="Privacy settings: speech and cleanup run on this Mac, the network is used only for downloads and updates, and what's stored where" width="100%">
</picture>

### And the rest

- **Hands-free** for long thoughts, with a live waveform and timer.
- **History** of what you said and what Bolo typed, with search.
- **Accent colour:** six presets, any hex colour, or the system accent.
- **Liquid Glass** throughout, in light and dark.
- **Updates itself** through [Sparkle](https://sparkle-project.org), with every update signed.

## Install

1. [Download Bolo.dmg](https://bolo.akshaysaini.xyz/download) and drag Bolo to Applications. Needs macOS 26 or later on an Apple silicon Mac.
2. Bolo isn't notarised by Apple yet, so the first launch needs **System Settings › Privacy & Security › Open Anyway**. The [install guide](https://bolo.akshaysaini.xyz/install) walks through it.
3. The setup window asks for **Microphone** and **Accessibility** (so Bolo can type for you). To use fn, set **System Settings › Keyboard › Press 🌐 key to › Do Nothing**.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/screenshots/setup-dark.png">
    <img src="docs/screenshots/setup-light.png" alt="Bolo's setup window: permissions, the globe key and the speech model" width="520">
  </picture>
</p>

## Under the hood

| | |
|---|---|
| **English speech** | [Parakeet TDT 0.6B v2](https://huggingface.co/nvidia/parakeet-tdt-0.6b-v2) on the Neural Engine via [FluidAudio](https://github.com/FluidInference/FluidAudio). About 0.06 s from the moment you let go. |
| **Hinglish speech** | Apple's built-in speech recognition, English (India). No download. |
| **Cleanup** | Fast, tested rules first, then Apple's on-device Foundation Models for English. Hinglish, code and the Raw style stay rules-only. |
| **App** | Swift and SwiftUI, Accessibility APIs to type, SwiftData for history. |

Bolo uses existing on-device models; it doesn't train its own. Benchmarks are in [bench/RESULTS.md](bench/RESULTS.md):

- **English:** Parakeet v2 scored 1.1% word error rate on US English, 0.4% on British and 6.2% on Indian English, at 150× real time. Apple's en-IN recogniser scored 8.9% on Indian English, so it's the no-download fallback.
- **Hinglish:** Apple's hi-IN recogniser on macOS 27 writes Roman-script Hinglish at 26.5% word error rate on MUCS 2021, against 35.1% for Whisper Hindi2Hinglish. Moving Hinglish to it is next on the [roadmap](https://bolo.akshaysaini.xyz/roadmap).

## Build it yourself

Needs macOS 26+, Xcode 26+ and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
git clone https://github.com/akssmax/bolo.git
cd bolo/app
open Bolo.xcodeproj      # then ⌘R
```

- Run `xcodegen generate` only after adding or removing files; `Bolo.xcodeproj` is committed.
- Command line: `xcodebuild -project app/Bolo.xcodeproj -scheme Bolo -derivedDataPath app/build build`, and `… test` for the test suite. The first build fetches FluidAudio (about 100 MB).
- **Signing:** builds are ad-hoc signed by default, and macOS ties the Accessibility permission to the signature, so you'd re-allow Bolo after every rebuild. To avoid that, add a git-ignored `app/Local.xcconfig` with `CODE_SIGN_IDENTITY = Apple Development` and `DEVELOPMENT_TEAM = <your team id>`.
- **Releases:** `app/scripts/release.sh` builds a signed DMG and Sparkle appcast entry ([docs/INSTALL.md](docs/INSTALL.md)).
- **Screenshots:** Debug builds open any screen for capture, e.g. `BOLO_UI_DEMO=settings BOLO_SETTINGS_SECTION=dictionary BOLO_APPEARANCE=dark`, or `BOLO_PILL_DEMO=hinglish` and `BOLO_COMMAND_DEMO=ready`.

Want a coding agent to fork and build it for you? The [build guide](https://bolo.akshaysaini.xyz/build) has a ready-made prompt.

## How Bolo compares

| | Bolo | Wispr Flow | Hex |
|---|---|---|---|
| Runs on your Mac, no account | ✓ | No: cloud, sign-in | ✓ |
| Price | Free, MIT | Free tier, Pro subscription | Free, MIT |
| Roman-script Hinglish | ✓ | ✓, in the cloud | iOS keyboard only |
| Per-app styles | ✓, with US/UK/Indian spelling | ✓, English only | Per-app output steps |
| Snippets | ✓ | ✓ | Requested |
| Command mode | ✓ | Pro | Requested |
| Windows, Linux, phones | Later | Windows and phones | ✓ |

As of December 2026.

### Every feature, side by side

38 features in eight groups. “Not documented” means we couldn’t find it in their docs; “Not yet (planned)” means it’s on the [roadmap](https://bolo.akshaysaini.xyz/roadmap). Wispr Flow details come from its website and plans; Hex details from [its repository](https://github.com/anomalyco/hex) and open issues.

#### Dictation

| Feature | Bolo | Wispr Flow | Hex |
|---|---|---|---|
| Hold to talk | **Hold fn, Right ⌥, Right ⌘ or ⌃⌥** | Hold fn, or Ctrl+Opt | Yes, hold or tap |
| Hands-free | **Double-tap, or hold and press Space; tap to stop** | Double-tap, or fn+Space | Tap mode |
| Cancel | **Esc; very short taps are ignored** | Esc | Not documented |
| Paste the last dictation again | **⌃⌘V** | ⌃⌘V | ⌥⇧V, with a picker of recent ones |
| Clipboard put back after pasting | **Yes, and hidden from clipboard managers** | Yes: text, rich text, links, files, an image | Not documented |
| Live status while you talk | **Pill with your words, waveform and timer** | Flow Bar, dockable to three edges | Small capsule |
| Your own shortcut, mouse buttons | **Partly: four preset keys** | Up to four per action, and mouse buttons | Custom hotkeys |
| Microphone picker | **Not yet (planned)** | Yes | Not documented |
| Undo | **Not yet (planned)** | Undo after cancel; retries failed dictations | Within 5 seconds |
| Pause music while you talk | **Not yet (planned)** | Yes, off by default | Not documented |

#### Cleanup

| Feature | Bolo | Wispr Flow | Hex |
|---|---|---|---|
| Punctuation and capitals | **Yes, by tested rules** | Yes | Yes, by an on-device model |
| Removes “um” and “like” | **Yes, with None, Light and Medium levels** | Yes, with None, Light and Medium (beta) | Yes; no levels |
| Self-corrections (“3 pm, no wait, 4 pm”) | **Yes, also “make that”, “actually” and Hindi “nahi”** | Yes: “actually”, “scratch that” | Partly, by its cleanup model |
| Lists and paragraphs from speech | **Yes, also “pehla, doosra”** | Yes | Not documented |
| Spoken punctuation (“comma”, “new line”) | **Yes** | Yes | Not documented |
| Emails, URLs, numbers | **Yes, plus ₹, lakh and crore** | Yes | Numbers |
| AI polish | **Optional, with Apple’s on-device model (English)** | Yes, in the cloud | Optional AI rewrite through transforms |
| See or undo the AI edit | **Partly: the original is kept in History** | Undo and redo the AI edit | Undo within 5 seconds |

#### Personalisation

| Feature | Bolo | Wispr Flow | Hex |
|---|---|---|---|
| Personal dictionary | **Yes, with how words sound; an optional AI and dev pack** | Yes, synced across devices | Vocabulary list and regex replacements |
| Learns from your corrections | **Yes** | Yes | Yes, on Mac |
| Snippets | **Yes, with date and time** | Yes, up to 4,000 characters | Not yet (requested) |
| Styles by app | **Six ready-made styles, per app or website** | Formal, Casual, Excited; English only | Output steps per app or site that you set up |
| Spelling: US, UK, Indian | **All three** | US, UK and Canada | Not documented |
| Accent colour | **Yes: presets, any colour, or the system’s** | Not documented | Not documented |

#### Editing

| Feature | Bolo | Wispr Flow | Hex |
|---|---|---|---|
| Command mode (edit selected text by voice) | **Yes, English, on-device** | Yes, on Pro | Not yet (requested) |
| History | **Searchable; stays on your Mac until you delete it** | Yes; audio kept 14 days for retries | Searchable, kept 7 days, CLI export |
| Notes panel | **No** | Yes | No |

#### Languages

| Feature | Bolo | Wispr Flow | Hex |
|---|---|---|---|
| Hinglish in Roman script | **Yes, never translated** | Yes, in the cloud | Only in its iPhone keyboard |
| Indian English | **Yes, tested at 6.2% word error rate** | English is supported; India isn’t listed as a variant | Through its models |
| Other languages | **Not for now** | 100+, with auto-detect for 23 | Many, with multilingual models |

#### Context and coding

| Feature | Bolo | Wispr Flow | Hex |
|---|---|---|---|
| Knows which app you’re in | **Yes, for styles** | Yes, and reads the screen (in the cloud) | Transforms can read the app and URL |
| AI apps and terminals | **Code and Raw styles type as said** | Skips formatting; splits long terminal pastes | Can press Return after pasting |
| Coding extras (variables, file tags) | **No** | Cursor, Windsurf, VS Code | No |

#### Beyond dictation

| Feature | Bolo | Wispr Flow | Hex |
|---|---|---|---|
| Meeting notes | **No** | Notetaker, without a bot | Records meetings, exports SRT, VTT, Markdown |
| CLI, local API, MCP | **No** | MCP for notes | CLI, local API, TypeScript SDK, MCP |
| Teams: shared dictionary, SSO | **No** | Team and Enterprise plans | No |

#### Privacy and price

| Feature | Bolo | Wispr Flow | Hex |
|---|---|---|---|
| Works offline, no account | **Yes** | No: cloud, sign-in needed | Yes |
| Price | **Free, MIT** | Free plan (2,000 words a week); Pro $15 a month | Free, MIT |

The same table, with the trade-offs explained, is on the [comparison page](https://bolo.akshaysaini.xyz/vs/wispr-flow#features).

## Repository

| Folder | What's in it |
|---|---|
| [`app/`](app) | The Mac app and its tests |
| [`site/`](site) | The website, [bolo.akshaysaini.xyz](https://bolo.akshaysaini.xyz) (static HTML on Cloudflare Workers) |
| [`bench/`](bench) | Speech and cleanup benchmarks |
| [`brand/`](brand) | Icon, logo and brand tools |
| [`design/`](design) | Design canvas source: [Liquid Glass screens and speaking-widget ideas](https://claude.ai/artifact/XHs93eQ6HGX1U4HqRSQbLU) |
| [`docs/`](docs) | Install and performance notes, and these screenshots |

The original research and Mac-first plan is [here](https://claude.ai/artifact/Aw8QCG4335SQFe2gJQixcD).

## Contributing

Issues and pull requests are welcome. Ideas for a new speaking widget? Duplicate a board on the [design canvas](https://claude.ai/artifact/XHs93eQ6HGX1U4HqRSQbLU#page-speaking-widget) and open an issue labelled `widget`.

## Licence

[MIT](LICENSE). Bolo builds on Parakeet (CC-BY-4.0), FluidAudio and Sparkle; Settings › About in the app lists every licence.

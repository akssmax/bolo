# Bolo performance pass

Measured on the M5 Mac, macOS 27.0.1 (26A434), Release builds, December 2026.
Nothing in these runs took focus or typed into another app:
- **Dictation stages** were timed with `bench/perf` (`perfbench`), a CLI that compiles the app's own Engine files and feeds WAVs from `bench/data`.
- **Idle and memory** were measured on Bolo launched as `open -g --env BOLO_HEADLESS=1`. That build used a separate bundle id (`app.bolo.BoloPerf`), so it had no hotkey tap, used no real history store and opened no windows.

## How to reproduce

```bash
cd bench/perf && swift build -c release
.build/release/perfbench parakeet --set ../data/en-us/manifest.jsonl --limit 8
.build/release/perfbench apple    --set ../data/en-us/manifest.jsonl --limit 4
.build/release/perfbench polish [--prewarm]
.build/release/perfbench rules --set ../data/en-us/manifest.jsonl --limit 40
.build/release/perfbench resample
.build/release/perfbench memreadout
```

Idle: build Release with `PRODUCT_BUNDLE_IDENTIFIER=app.bolo.BoloPerf`, then:
1. Run `open -g -n --env BOLO_HEADLESS=1 Bolo.app`.
2. Wait 30–45 s.
3. Run `top -l 61 -s 1 -pid PID -stats pid,cpu,idlew,power,mem` and `ps -o cputime= -p PID` before and after.
4. Run `footprint PID`, `vmmap --summary PID` and `leaks PID`.

Instruments: the app emits Points of Interest signposts (`PerfSignposts`): `Recording started`, `Transcribe`, `Polish` and `Insert`. Record them with `xcrun xctrace record --template Logging --attach Bolo`.

## Where the time goes after key release (before)

| Stage | Time | Notes |
|---|---|---|
| Audio stop | < 1 ms | `AVAudioEngine.stop` |
| Parakeet `finish()` | 48–101 ms (3–12 s clips) | first call after load ~60 ms, no warm-up needed |
| Apple Speech `finish()` | 26–144 ms | `begin()` is 0.01 ms: the pre-opened analyzer session works |
| Rules (`TextCleaner`) | 0.64 ms per dictation (0.27 ms with the new pipeline rules on main 48d893b) | |
| Foundation Models polish, model warm | 720–850 ms | ~85% of the wait |
| Foundation Models polish, model cold (after ~6 min unused) | 1,837 / 2,094 ms | |
| Paste | AX lookup + ⌘V; then a fixed 250 ms wait before the clipboard is restored and the pill hides | not timed in real apps (no-focus rule) |
| Resample 48 → 16 kHz per mic buffer | 5.4 µs (0.03% of real time) | buffer copies are not worth optimising |

Key press → recording: `recorder.start()` creates a fresh `AVAudioEngine` each time. It wasn't timed, because that needs the microphone under a granted identity. See the recommendations.

## Before / after

| Metric | Before | After | Commit |
|---|---|---|---|
| Idle wakeups/s (headless, 60 s) | 4.7–26 | **0** | Idle: 1 s refresh only while visible |
| Idle CPU | 0.10–0.15% (100–130 ms per min) | **0.000%** (0 ms per min) | same |
| Idle footprint | 50 MB | 46 MB | same |
| Release → text (Parakeet + rules + polish), model cold | ≈ 1.6–2.2 s | ≈ 0.8–0.9 s | prewarm |
| Release → text, model warm | ≈ 0.8–0.9 s | unchanged | (see recommendation 1) |
| Polish after key up, model cold (6 min unused, 2 s of speech) | 1,556 / 1,837 / 1,983 / 2,094 ms | **870 / 736 ms** | Latency: prewarm on key down |
| Polish after key up, model warm | 720–850 ms | unchanged (prewarm costs nothing when warm) | |

## Memory

| | Value |
|---|---|
| Bolo idle, Parakeet and Apple Speech loaded | 46–50 MB |
| Parakeet's share (perfbench, footprint before → after load) | +26–30 MB |
| Peak during launch (Parakeet load) | 485–487 MB, even with a warm compile cache |
| Leaks (`leaks`) | 416 objects / 20 KB, all inside Apple's App Intents (`com.apple.linkd.autoShortcut` XPC cycles); none in Bolo |

Unloading Parakeet after inactivity would save about 28 MB. Reloading costs 0.2 s with a warm cache, and that can overlap with speech, because transcription only starts at key up. It's recommended rather than done, because it touches `AppModel`'s engine handling, which the app session owns. It is also only cheap while the compile cache survives (next section).

## Neural Engine compile cache ("Preparing for your Mac")

- **Where it lives:** Core ML's compiled-for-this-Mac models are in `~/Library/Caches/<bundle id>/com.apple.e5rt.e5bundlecache/<macOS build>/`. For Bolo that's 443 MB.
- **Load times for Parakeet:**
  - First load under a new bundle id: 20.2 s.
  - Every load after that: 0.19–0.22 s.
- **What evicts it:**
  - Every macOS update. The cache is keyed by OS build (`26A434`), so each update recompiles once, and the old build's folder stays on disk.
  - Anything that clears `~/Library/Caches`: cleaner apps, or the system under low disk.
  - Running a model under another identity. Each CLI gets its own cache (`~/Library/Caches/perfbench`, `asrbench`), which is why the benchmarks kept recompiling.
- **The disk-full event during this pass evicted it.** perfbench's cache folder survived but its contents had been purged, and the next Parakeet load took 12.1 s instead of 0.19 s. A rebuilt binary alone doesn't invalidate it: rebuilding perfbench kept loads at 0.12 s. So app updates keep the cache, while low disk and OS updates don't.
- **What can't be changed:** `MLModelConfiguration` has no option for where this cache lives, and FluidAudio already keeps the `.mlmodelc` files in Application Support. So the 2-minute step can't be prevented from inside the app. It can be made rare and honest.

## Website (Lighthouse 12, headless Chrome, served with brotli + the `_headers` cache rules)

| Page | Mobile perf | Mobile LCP | Desktop perf | JS (transfer) |
|---|---|---|---|---|
| / | 99 | 2.03 s | 100 | 80 kB |
| /models | 100 | 1.90 s | 100 | 68 kB |
| /install | 99 | 2.04 s | 100 | 68 kB |
| /hinglish | 99 | 1.96 s | 100 | 71 kB |
| /privacy | 100 | 1.90 s | 100 | 68 kB |
| /help | 100 | 1.53 s | 100 | 6 kB |

CLS is 0 and TBT is 0 ms everywhere, so the 95+ mobile target is already met.
- **LCP on the home page** is the hero sub-heading, and 76% of its time is render delay. It stays at opacity 0 until Motion (62 kB brotli; Lighthouse marks 42 kB of it unused) and the module chain `site.js → util.js / fx.js` have loaded.
- **Fonts** are already right: one preloaded Latin-subset Manrope (24 kB).

## Recommendations not done (and why)

1. **Plain-text Foundation Models output instead of `@Generable`.** It's 590–604 ms vs 732–791 ms, about −160 ms per dictation, with identical output on the sample. It lives in `AICleaner`, which the personalisation work is rewriting. Re-measure with `perfbench polishx --variant plain` against the new prompts.
2. **Paste: replace the fixed 250 ms sleep in `Inserter` with a poll** (every 10 ms until the focused field's length changes, max 250 ms). Text appears just as fast, but the pill hides and the clipboard comes back sooner. It isn't measured, because timing it needs a real paste into a focused app.
3. **Key press → recording:** keep one `AVAudioEngine` prepared and only restart it on a device change (watch `AVAudioEngineConfigurationChange`), instead of building a new engine on every key press.
4. **Unload Parakeet after ~10 min idle**, and reload on key down (0.2 s, overlapped with speech). See Memory.
5. **Compile cache:**
   - At launch, delete `com.apple.e5rt.e5bundlecache/<build>` folders that don't match the running OS build (frees ~440 MB per macOS update).
   - Detect a cold load (when the `.compiling` phase takes more than 5 s) and tell the user it's one-time.
6. **Pill/waveform** (views belong to bolo-ui):
   - `levels` is replaced on every mic buffer, about 47 Hz. Have the pill read levels with `TimelineView(.animation)` from a non-observed ring buffer, so SwiftUI diffs once per display frame and not once per buffer.
   - Keep `liveSettled`/`liveVolatile` out of the views that draw the bars.
   - Not measured here: it needs a recording session.
7. **Site:** preload Motion and the module chain (`<link rel="modulepreload">`), and vendor a tree-shaken Motion with only `animate, inView, scroll, stagger, hover, press` (about −40 kB). Either one moves the mobile LCP earlier. They're left to the site session because it's editing `site/` now, and the score is already 99–100.

## Lands after other merges

- **Rebased onto `main` at 48d893b.** That `main` already has the cleanup pipeline, snippets, styles and the dictionary. The key-down prewarm now calls the pipeline's own `AICleaner.prewarm(CleanupRequest(level: cleanupLevel))`, and only when AI cleanup is on, the level isn't `.none` and the language isn't Hinglish.
- **Still to do after the merge:** the prewarm doesn't know the target app's style and vocabulary at key down, so it warms the model and the base instructions only. That's the expensive part when the model is cold (1.6–2.1 s → 0.7–0.9 s). Warming the exact prompt would need `AppContext` at key down. `contextTask` already reads it then, so it could chain off that later.
- **Signposts:** the cleanup interval now covers the whole `process()` (snippet → rules → Foundation Models → styles → dictionary): signpost `Cleanup`.
- **Linking for perfbench:** `bench/perf` links `Engine/Cleanup/` and the non-view files of `Personalization/Dictionary/`. New dependencies of `AICleaner` or `ParakeetTranscriber` need linking there too.

## Verification

- **Tests:** `xcodebuild test` (Debug, the scheme's test config) on the rebased branch (main 48d893b + perf) ran 200 tests: 0 failures, 2 skipped. A Release test run hung before the runner connected, both times, in this environment.
- **Builds:** the Release build with all three commits compiled. The idle numbers come from that build's headless launch.
- **Site:** I didn't touch any file in `site/`. The site session is editing it, and the score is already 99–100. The numbers above are for `main` at the time of measuring.
- **Not measured:** the pill/HUD's rendering cost while recording, key-press → recording-start time, and paste timing in real apps. All three need the mic or a focused app.

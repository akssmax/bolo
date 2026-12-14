# Bolo model benchmark: results

Measured 2026-12-15 on an **Apple M5 (16 GB), macOS 27.0.1**; app cleaners from the working tree at commit 470430f. Each model ran through the
runtime the app uses: FluidAudio 0.18.7, Apple SpeechAnalyzer, WhisperKit 1.1.1, FoundationModels,
and MLX (mlx-lm 0.32.2). Raw hypotheses and timings are in `results/raw/`; to reproduce, see
[README.md](README.md). An M5 is much faster than our minimum target, an M1 with 8 GB; the
[M1 estimates](#m1-8-gb-estimates) below show how much.

## Short answer

| Mode | Default | Why | Fallback |
|---|---|---|---|
| English (US) | **Parakeet v2** | 1.1% WER, 150× real time, 0.06 s after you stop talking | Apple en-US (1.2%): needs no download, so use it until Parakeet is ready |
| English (UK) | **Parakeet v2** | 0.4% WER, against 2.8–3.0% for every Apple locale | Apple en-GB |
| English (India) | **Parakeet v2** | 6.2% WER, against 8.9% for Apple en-IN | Apple en-IN. It was no better than Apple en-US on Indian speakers (8.7%). |
| Hinglish | **Apple SpeechTranscriber hi-IN** | On macOS 27 it writes Roman-script Hinglish. It had the best accuracy (26.5% loose WER, 17.5% CER; Apex had 35.1% and 24.6%), no Bolo download (an OS asset) and 0.15 s end-of-audio latency. | Whisper-Hindi2Hinglish-Apex (Core ML, 838 MB) as an optional download. Re-test on our own conversational clips before dropping it. |
| Cleanup, English | **Rules, then Foundation Models**, with the extended prompt and the app's faithfulness guard | About 0.45 s on the M5 (est. 1–1.5 s on an M1). The prompt fixes UK/IN spelling and lists. | Rules only |
| Cleanup, Hinglish | **Rules only** | Rules got 10/10 Hinglish cases. Foundation Models translates Hinglish into English. Qwen3.5-2B also translated, and Qwen-0.8B added nothing. | — |

So: **drop Qwen** from the plan for now. That saves a 0.5–1.1 GB download and 0.7–1.4 GB of RAM,
for no gain on this set. **Indian English: Parakeet.** **Hinglish: Apple hi-IN, with Apex optional.**

## Speech recognition

* **WER** is corpus-level (total edits ÷ total reference words). Both sides are normalised:
  lowercase; punctuation stripped; numbers, currency and ordinals spelled out; common
  contractions expanded; mr/dr/etc expanded; British spellings mapped to American; hesitations
  (um, uh) dropped. Full rules are in `scripts/textnorm.py`.
* **× real time** is audio length ÷ processing time over the whole set, after one warm-up clip.
* **End-of-audio → text** is the median over three 10–15 s clips. Parakeet and Whisper are batch
  models: in push-to-talk they run when you let go, so this is their whole transcription time.
  Apple Speech streams: audio is fed at real speed in 100 ms buffers, as the app does, and this
  is the wait after the last buffer. VCTK has no clips that long, so the UK set has no value.
* **RAM** is peak resident memory, sampled every 0.2 s. For Apple it is the growth of the
  system's `localspeechrecognition` process, which does the work outside our app.
  "Footprint" is what Activity Monitor shows for our process. Neural Engine buffers are mostly
  not counted in it, which is why Parakeet shows about 70 MB.

### US English: LibriSpeech test-clean (40 clips, 5.0 min, 797 words)

| Model | WER | × real time | End-of-audio → text | Peak RAM | Footprint |
|---|---:|---:|---:|---:|---:|
| Parakeet TDT 0.6B v2 (FluidAudio) | **1.1%** | **152×** | **0.06 s** | 475 MB* | 75 MB |
| Apple en-US | 1.2% | 66× | 0.18 s | 100 MB | – |
| Apple en-GB | 1.4% | 58× | 0.23 s | 100 MB | – |
| Apple en-IN | 1.4% | 58× | 0.21 s | 144 MB | – |
| Whisper large-v3-turbo 632 MB (WhisperKit) | 1.6% | 13× | 0.71 s | 726 MB | 340 MB |

### British English: VCTK, speakers from England (40 clips, 3.0 min, 493 words)

| Model | WER | × real time | Peak RAM | Footprint |
|---|---:|---:|---:|---:|
| Parakeet v2 | **0.4%** | 106× | 503 MB* | 65 MB |
| Whisper turbo 632 | **0.4%** | 9× | 730 MB | 290 MB |
| Apple en-GB | 2.8% | 65× | 70 MB | – |
| Apple en-US | 3.0% | 73× | 76 MB | – |
| Apple en-IN | 3.0% | 69× | 73 MB | – |

### Indian English: Svarah (40 clips, 4.6 min, 585 words)

| Model | WER | × real time | End-of-audio → text | Peak RAM | Footprint |
|---|---:|---:|---:|---:|---:|
| Parakeet v2 | **6.2%** | **150×** | **0.06 s** | 99 MB | 68 MB |
| Whisper turbo 632 | 7.7% | 13× | 0.71 s | 730 MB | 310 MB |
| Apple en-US | 8.7% | 79× | 0.11 s | 87 MB | – |
| Apple en-GB | 8.9% | 68× | 0.14 s | 90 MB | – |
| Apple en-IN | 8.9% | 61× | 0.13 s | 79 MB | – |
| Hinglish Apex (asked for English) | 10.8% | 16× | 0.65 s | 307 MB | 256 MB |

The errors are mostly Indian names and brands (Svarah's own focus): "Dallas Texas" became "the
last Texas" (Parakeet), "Nutriorg" became "new trio" (Apple).

\* Parakeet's RSS is about 500 MB only in runs where Core ML recompiled the model for the Neural
Engine during load (see load times). When the compile was cached it was about 100 MB.

### Hinglish: MUCS 2021 Hindi-English test (40 clips, 4.6 min, 535 words)

| Model | WER (romanised) | WER (loose) | CER | Output script | × real time | End-of-audio → text | Peak RAM |
|---|---:|---:|---:|---|---:|---:|---:|
| **Apple hi-IN** | **36.6%** | **26.5%** | **17.5%** | Roman | 15× | **0.15 s** | 373 MB |
| Apple mul-IN | 36.6% | 26.5% | 17.5% | Roman | 14× | 0.15 s | 422 MB |
| Whisper-Hindi2Hinglish-Apex (Core ML) | 45.4% | 35.1% | 24.6% | Roman | 14× | 0.60 s | 782 MB |
| Whisper turbo 632, language hi | 49.5% | 46.4% | 30.9% | **Devanagari** | 5× | 1.06 s | 232 MB |
| Apple en-IN | 71.6% | 64.3% | 35.4% | Roman (as English) | 60× | 0.20 s | 91 MB |
| Parakeet v2 (English only) | 79.4% | 76.5% | 54.9% | Roman (as English) | 159× | 0.04 s | 92 MB |

How the Hinglish references were scored:
* MUCS references are Devanagari, with some English words in Latin script. Each Devanagari word
  (in references, and in any Devanagari output) goes through one deterministic "casual Hinglish"
  romaniser with Hindi schwa deletion: आपका → aapka, सीखेंगे → sikhenge.
* "WER (romanised)" compares those words exactly. "WER (loose)" first maps both sides to a
  phonetic key that merges spellings people type interchangeably (aa/a, ee/i, w/v, mein/men,
  hum/ham, dropped h). It is the fairest measure for Roman-script output. CER is on the
  romanised text.
* Whisper turbo's Devanagari is romanised with the same function as the references, which
  flatters it: Hindi words then match exactly. It still came last of the Hindi-capable models.

Example (reference romanised, then model output):

| | |
|---|---|
| Reference | is tutorial men ham impress men custom animation ke bare men sikhenge |
| Apple hi-IN | is tutorial mein hum impress mein custom animation ke bare mein seekhenge |
| Apex | Doyal mein ham impress mein custom animation ke baare mein sikhenge. |
| Turbo (hi) | इडिडोयल में हम इंप्रेस में कस्टम एनिमेशन के बारे में सीखेंगे। |

Apple's macOS 27 hi-IN model writes exactly the Hinglish we want, with English words in
English ("operating system", "custom animation", "click karen"). hi-IN and mul-IN are the same
asset (`com.apple.speech.asr.transcription.mul-IN`, 623 MB, installed by the OS on first use),
so they score the same.

For reference, whisper-base-hinglish's own model card reports 18–28% WER. That was measured on
its own test data, so it can't be compared with these numbers (see caveats).

### Size, load time and memory per model

| Model | Download | First load (Core ML compile) | Warm load | Footprint / RSS in use |
|---|---:|---:|---:|---|
| Parakeet v2 (FluidAudio, int8 encoder) | 464 MB | 12.4 s | 0.12 s | 65–75 MB / 100 MB |
| Apple Speech, English (one asset for US, GB, IN) | 349 MB OS asset | ~0.1 s (installed) | 0.05 s | out of process, +70–145 MB |
| Apple Speech, hi-IN / mul-IN | 623 MB OS asset | 22 s, including the asset download | 0.1 s | out of process, +373–422 MB |
| Whisper large-v3-turbo 632 MB | 648 MB | 135 s | 1–6 s | 290–340 MB / 730 MB |
| Hinglish Apex Core ML (6-bit encoder) | 838 MB | 118–121 s | 0.8 s | 256–400 MB / 780 MB |
| Foundation Models | OS | 3.6 s, first request | – | out of process |
| Qwen3.5-0.8B 4-bit (MLX) | ~0.5 GB | 1.1 s, cached | 1.1 s | 0.73 GB peak |
| Qwen3.5-2B 4-bit (MLX) | ~1.1 GB | 1.1 s, cached | 1.1 s | 1.44 GB peak |

The Core ML compile cache is fragile. Warm loads were fast, but after other large models had
loaded (and on this Mac's nearly full disk), Whisper-sized models recompiled from scratch:
120–135 s, three times in one session. Parakeet recompiled in 12 s. So:
* the app should treat "Preparing for your Mac…" as something that can happen again, not only
  once after download;
* compile in the background after download;
* never make the user wait on a Whisper compile in the middle of a dictation.

## Cleanup

40 hand-written raw transcripts (`cleanup/cases.jsonl`):

| Category | Cases | Examples |
|---|---:|---|
| filler | 8 | um, like, basically, you know |
| backtrack | 8 | "scratch that", "no I meant", "no wait" |
| list | 6 | spoken lists, "new paragraph" |
| spelling | 6 | US vs UK/IN spelling, following the user's mode |
| hinglish | 10 | must stay Roman-script Hinglish |
| clean | 2 | already clean, must not change |

Every LLM ran after the rules, as the app does.
* **fm-shipped** is the app's `AICleaner.polish`, unchanged: its prompt, the 3 s timeout, the
  faithfulness guard and the fall-back to the rules text.
* **fm-prompt** and both Qwen runs use `cleanup/prompt.txt`, which adds four things to the app's
  prompt: the spelling for the locale, "write lists as lists", "keep only the correction", and
  "Hinglish stays Roman Hinglish".

How the outputs are judged:
* **Exact** means the output equals the expected text byte for byte.
* **Loose** ignores capitals, punctuation and list numbering, but words and their order must match.
* **Char edit dist.** is character edits ÷ length of the expected text.

| System | Exact | Loose | Char edit dist. | filler | backtrack | list | spelling | hinglish | clean | Hinglish kept Roman | Latency median / p90 (M5) | Decode tok/s | Prefill tok/s |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Rules (TextCleaner) | 18/40 | 26/40 | **11.9%** | 6/8 | 5/8 | 3/6 | 0/6 | **10/10** | 2/2 | **10/10** | **1 ms** | – | – |
| Rules → FM (as shipped) | 18/40 | 24/40 | **11.2%** | 6/8 | 6/8 | 3/6 | 0/6 | 7/10 | 2/2 | 9/10 | 502 / 592 ms | – | – |
| Rules → FM (extended prompt) | **23/40** | **27/40** | 16.5% | 6/8 | 6/8 | 4/6 | **5/6** | 4/10 | 2/2 | 5/10 | 444 / 515 ms | ~26 output tok/s (incl. prefill) | – |
| Rules → Qwen3.5-0.8B 4-bit | 17/40 | 23/40 | 13.2% | 5/8 | 5/8 | 2/6 | 0/6 | 9/10 | 2/2 | 9/10 | 94 / 108 ms | 228 | 6,340 |
| Rules → Qwen3.5-2B 4-bit | 14/40 | 22/40 | 16.2% | 5/8 | 5/8 | 3/6 | 1/6 | 6/10 | 2/2 | 8/10 | 204 / 241 ms | 103 | 3,049 |

The prompts were about 210–230 tokens and the outputs about 12 tokens, so on these short items
latency is mostly prefill.

What the outputs show:
* **Foundation Models translates Hinglish.** "kya scene hai aaj raat ka" became "What scene is
  today night?" "mummy ko bolo ki main late aaunga…" became "Mummy, tell me I will be late."
  This happened even though the prompt said not to. Never send Hinglish to it. The shipped
  guard caught most of these (9/10 kept); the extended prompt has no guard and kept 5/10.
* **Spelling needs to be told.** With the locale in the prompt, FM fixed 5/6 spelling cases
  ("organize the color palette" became "organise the colour palette"). Rules and the shipped
  prompt fixed none. A small deterministic US→UK word map in `TextCleaner` for en-GB and en-IN
  would get most of this without an LLM.
* **Qwen adds little.** The 0.8B mostly echoed the rules output. The 2B rephrased ("Meeting at 4
  baje"), translated one case to English ("We need to ship this feature in the next sprint")
  and kept corrections the rules had also missed ("fifty thousand. No, it is sixty thousand
  dollars"; FM fixed these). Neither made numbered lists.
* **Rules miss** "actually scratch that" mid-sentence, a bare "no," correction ("fifty thousand,
  no, sixty thousand"), "no wait", and un-numbered spoken lists
  ("first … second …"). Those are cheap to add as rules.

Examples:

| Raw | Rules | FM (extended) | Qwen 2B |
|---|---|---|---|
| Let's meet at three, no I meant four. | Let's meet at four. | Let's meet at four. | Let's meet at four. |
| We canceled the trip because my favorite center was closed. *(en-GB)* | (unchanged) | We cancelled the trip because my favourite centre was closed. | We cancelled the trip because my favourite centre was closed. |
| meeting 3 baje hai nahi nahi 4 baje hai | Meeting 4 baje hai. | Meeting 4 o'clock is. | Meeting at 4 baje. |
| matlab humein ye feature next sprint mein ship karna chahiye | Humein ye feature next sprint mein ship karna chahiye. | We should ship this feature next sprint. | We need to ship this feature in the next sprint. |
| My three priorities are one hiring two the launch three fundraising. | (unchanged + full stop) | My three priorities are: 1. hiring 2. the launch 3. fundraising | My three priorities are one hiring, two the launch, and three fundraising. |

## M1 (8 GB) estimates

These are **estimates**: no M1 was available. Method: scale the M5 measurements by published
M1 figures for the same or similar models, then sanity-check against the bandwidth and compute
ratios. The M1 has 68 GB/s memory bandwidth to the M5's ~150 GB/s, an 11 TOPS Neural Engine, and
a 7–8 core GPU without matrix units.

| Workload | M5 measured | M1 estimate | Basis |
|---|---:|---:|---|
| Parakeet v2, 10–15 s clip | 0.06 s | 0.1–0.25 s | ~155× real time on M1 reported for FluidAudio Parakeet ([macparakeet.com](https://macparakeet.com/blog/whisper-to-parakeet-neural-engine/)); our M5 run is overhead-bound on short clips |
| Parakeet first load | 12 s | 20–30 s | Core ML compile is CPU-bound; M1 single core is ~0.5–0.6× an M5 |
| Apple Speech end-of-audio | 0.11–0.23 s | 0.3–0.6 s | assume 2–3× (no public M1 figures); it streams, so most work happens while you talk |
| Whisper turbo / Apex, 10–15 s clip | 0.6–0.7 s | 1.5–2.5 s | ~6× real time for large-v3-turbo on M1 ([getvoibe.com](https://www.getvoibe.com/resources/how-whisper-works/)) against our 13–16× |
| Whisper turbo / Apex first load | 118–135 s | 3–5 min | as Parakeet |
| Foundation Models cleanup (short item) | 0.45 s | 1–1.5 s | assume 2–3×; Apple publishes no per-chip figures |
| Qwen3.5-0.8B 4-bit (232-token prompt + 12 out) | 0.09 s | ~0.5 s | M1 base MLX: Qwen3-0.6B-4bit 890 tok/s prefill / 117 tok/s decode, Qwen3.5-4B-4bit 125 / 23 ([mac-llm-bench](https://github.com/enescingoz/mac-llm-bench/blob/main/results/m1/base/speed/README.md)); interpolated to ~600 / ~100 |
| Qwen3.5-2B 4-bit (same) | 0.20 s | ~1.2 s (≈0.5 s with the system prompt's KV cached) | interpolated ~250 prefill / ~45 decode tok/s; [mlx.app](https://mlx.app/run/qwen3.5-2b) estimates 15–26 tok/s at 8-bit, so ~30–45 at 4-bit |
| Qwen3.5-2B, a 60-word dictation (~80 tokens out) | ~0.9 s | ~2.5–3 s | decode-bound: 80 ÷ 30–45 tok/s, plus prefill |

**Is cleanup latency acceptable on an 8 GB M1?**
* Rules: yes, at under 1 ms.
* Foundation Models: probably, at about 1–1.5 s for a sentence. Keep the app's 3 s timeout, and
  prewarm the session with the instructions while the user is speaking.
* Qwen 2B: no, not for anything longer than a sentence. 2–3 s added to every dictation is too
  slow, and its 1.4 GB plus an ASR model is a lot for 8 GB.

**Memory on 8 GB:** Parakeet (~100 MB) plus Apple Speech (out of process) is the lightest pair.
Apex (~0.8 GB RSS) plus Qwen 2B (~1.4 GB) would need ~2.2 GB with the app open.

## Caveats

* **One fast Mac.** Every number is from an M5. The M1 column is extrapolated, not measured.
  Before release, run `./run_all.sh` on a real 8 GB M1 (or the oldest Mac we can borrow).
* **Small sets.** 40 clips and 500–800 words per set. Differences under ~1.5 WER points are
  noise: US English is a three-way tie between Parakeet, Apple and Whisper. The UK gap (0.4% vs
  2.8%) is 2 errors vs 14.
* **Read speech, not dictation.**
  * LibriSpeech and VCTK are read aloud, and Svarah is mostly read.
  * MUCS is spoken tutorials in fairly formal, Hindi-heavy speech, not chatty WhatsApp Hinglish.
    Apex was trained for conversational speech and may do better on our own clips. Record 30–50
    with `record.swift` before ruling it out.
* **MUCS references are noisy.**
  * Segments are cut loosely: the audio often runs a few words past the reference, which counts
    as insertions for every model.
  * Some references are garbled ("methsapidiefa_ti" for "maths.pdf_t").
  * English loanwords are spelled in Devanagari (क्लिक, आइकन), which the loose key only partly
    fixes.

  Absolute Hinglish WERs are therefore inflated. The ranking held on every metric.
* **macOS 27 vs 26.**
  * Apple hi-IN's Roman output was observed on macOS 27.0.1. It was not checked on macOS 26.
    If 26 returns Devanagari, transliterate it (a romaniser like `textnorm.romanise`), or use Apex.
  * Apple's models are OS assets. They change with OS updates, and these numbers can too.
* **Apex is a community conversion.**
  * The Core ML build is `kumargaurav9013/whisper-hindi2hinglish-apex-coreml`: Apache-2.0, made
    with whisperkittools, with the encoder palettised to 6 bits. Its card reports 13.6% → 13.7%
    WER from compression on its own eval.
  * Shipping it means either pinning that revision after checking its SHA256SUMS, or reproducing
    the conversion ourselves. The converter's `scripts/convert-model.sh` is public.
* **Svarah came from a mirror.** The official `ai4bharat/Svarah` is gated (sign-in plus terms),
  so it was skipped. The ungated CC-BY copy `Bhargav0044/svarah1` has the same clips and text.
* **Memory.** Core ML keeps Neural Engine memory outside the process footprint, and RSS counts
  memory-mapped weights. Read the two columns as bounds, not exact numbers.
* **Not run** (all optional):
  * NVIDIA Nemotron 3.5 ASR. FluidAudio 0.18.7 ships "Nemotron 3.5 Transcribe Lite", which is
    English-only and a 1.3 GB download, so it's not useful for India.
  * `abhishekgautamm/whisper-base-hinglish`: needs PyTorch and has no Core ML build.
  * Oriserve Whisper-Hindi2Hinglish-Swift (whisper-base size; there are GGUF and ONNX builds,
    but none for Core ML). Worth a look as a small Hinglish model.
* **Cleanup cases were written by us**, short, and one expected answer each. Exact match is
  harsh; read loose match and the examples alongside it.

### US English (LibriSpeech test-clean) — 40 clips, 5.0 min

| Model | WER | × real time | End-of-audio → text | Peak RAM (RSS) | Footprint | Load (this run) |
|---|---:|---:|---:|---:|---:|---:|
| parakeet-v2 | 1.1% | 152× | 0.06 s | 475 MB | 75 MB | 12.29 s |
| apple-en-US | 1.2% | 66× | 0.18 s | 100 MB | – | 0.05 s |
| apple-en-GB | 1.4% | 58× | 0.23 s | 100 MB | – | 0.05 s |
| apple-en-IN | 1.4% | 58× | 0.21 s | 144 MB | – | 0.05 s |
| whisper-turbo-632 | 1.6% | 13× | 0.71 s | 726 MB | 340 MB | 131.87 s |

### British English (VCTK, England accents) — 40 clips, 2.96 min

| Model | WER | × real time | End-of-audio → text | Peak RAM (RSS) | Footprint | Load (this run) |
|---|---:|---:|---:|---:|---:|---:|
| parakeet-v2 | 0.4% | 106× | – | 503 MB | 65 MB | 13.17 s |
| whisper-turbo-632 | 0.4% | 9× | – | 730 MB | 290 MB | 136.85 s |
| apple-en-GB | 2.8% | 65× | – | 70 MB | – | 0.05 s |
| apple-en-IN | 3.0% | 69× | – | 73 MB | – | 0.05 s |
| apple-en-US | 3.0% | 73× | – | 76 MB | – | 0.08 s |

### Indian English (Svarah) — 40 clips, 4.58 min

| Model | WER | × real time | End-of-audio → text | Peak RAM (RSS) | Footprint | Load (this run) |
|---|---:|---:|---:|---:|---:|---:|
| parakeet-v2 | 6.2% | 150× | 0.06 s | 99 MB | 68 MB | 0.12 s |
| whisper-turbo-632 | 7.7% | 13× | 0.71 s | 730 MB | 310 MB | 129.79 s |
| apple-en-US | 8.7% | 79× | 0.11 s | 87 MB | – | 0.05 s |
| apple-en-GB | 8.9% | 68× | 0.14 s | 90 MB | – | 0.04 s |
| apple-en-IN | 8.9% | 61× | 0.13 s | 79 MB | – | 0.06 s |
| hinglish-apex | 10.8% | 16× | 0.65 s | 307 MB | 256 MB | 0.83 s |

### Hinglish (MUCS 2021 test, romanised) — 40 clips, 4.57 min

| Model | WER (romanised) | WER (loose) | CER | Devanagari out | × real time | End-of-audio → text | Peak RAM (RSS) |
|---|---:|---:|---:|---:|---:|---:|---:|
| apple-hi-IN | 36.6% | 26.5% | 17.5% | 0% | 15× | 0.15 s | 373 MB |
| apple-mul-IN | 36.6% | 26.5% | 17.5% | 0% | 14× | 0.15 s | 422 MB |
| hinglish-apex | 45.4% | 35.1% | 24.6% | 0% | 14× | 0.60 s | 782 MB |
| whisper-turbo-632-hi | 49.5% | 46.4% | 30.9% | 100% | 5× | 1.06 s | 232 MB |
| apple-en-IN | 71.6% | 64.3% | 35.4% | 0% | 60× | 0.20 s | 91 MB |
| parakeet-v2 | 79.4% | 76.5% | 54.9% | 0% | 159× | 0.04 s | 92 MB |

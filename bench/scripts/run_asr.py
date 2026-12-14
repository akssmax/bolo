#!/usr/bin/env python3
"""Step 3: run every speech model over every test set (see MATRIX) with asrbench.

While each run is going, samples resident memory (RSS) every 0.2 s of the asrbench process
and of Apple's out-of-process recogniser (localspeechrecognition XPC), because Apple Speech
does its work outside our process. RSS includes memory-mapped model weights; Core ML's
phys_footprint (reported by asrbench itself) does not.

Usage: scripts/run_asr.py [filter-substring ...]   (e.g. "apex" or "en-gb")
"""
import json, subprocess, sys, threading, time
from pathlib import Path

BENCH = Path(__file__).resolve().parent.parent
BIN = BENCH / "asr/.build/release/asrbench"
RAW = BENCH / "results/raw"
M = BENCH / "models"
EN = ["en-us", "en-gb", "en-in"]

MATRIX = [
    ("parakeet-v2", ["--engine", "parakeet"], EN + ["hinglish"]),
    ("apple-en-US", ["--engine", "apple", "--locale", "en-US"], EN),
    ("apple-en-GB", ["--engine", "apple", "--locale", "en-GB"], EN),
    ("apple-en-IN", ["--engine", "apple", "--locale", "en-IN"], EN + ["hinglish"]),
    ("apple-hi-IN", ["--engine", "apple", "--locale", "hi-IN"], ["hinglish"]),
    ("apple-mul-IN", ["--engine", "apple", "--locale", "mul-IN"], ["hinglish"]),
    ("whisper-turbo-632", ["--engine", "whisperkit", "--model-folder", str(M / "whisper-turbo-632"), "--language", "en"], EN),
    ("whisper-turbo-632-hi", ["--engine", "whisperkit", "--model-folder", str(M / "whisper-turbo-632"), "--language", "hi"], ["hinglish"]),
    ("hinglish-apex", ["--engine", "whisperkit", "--model-folder", str(M / "hinglish-apex-coreml"), "--language", "en"], ["hinglish", "en-in"]),
]


def rss_by_name():
    out = subprocess.run(["ps", "-axo", "pid=,rss=,comm="], capture_output=True, text=True).stdout
    procs = []
    for line in out.splitlines():
        parts = line.strip().split(None, 2)
        if len(parts) == 3:
            procs.append((int(parts[0]), int(parts[1]) / 1024, parts[2]))
    return procs


def run(label, args, sset):
    out = RAW / f"{label}__{sset}.jsonl"
    cmd = [str(BIN), *args, "--set", str(BENCH / f"data/{sset}/manifest.jsonl"), "--out", str(out), "--label", label]
    base_xpc = {p: r for p, r, c in rss_by_name() if "localspeechrecognition" in c}
    peak = {"self": 0.0, "xpc": 0.0}
    proc = subprocess.Popen(cmd, stderr=subprocess.PIPE, text=True)
    done = threading.Event()

    def sampler():
        while not done.is_set():
            ps = rss_by_name()
            me = sum(r for p, r, c in ps if p == proc.pid)
            # growth of the XPC recognisers over what they held before this run (new ones count fully)
            xpc = sum(max(0.0, r - base_xpc.get(p, 0.0)) for p, r, c in ps if "localspeechrecognition" in c)
            peak["self"] = max(peak["self"], me)
            peak["xpc"] = max(peak["xpc"], xpc)
            time.sleep(0.2)

    t = threading.Thread(target=sampler); t.start()
    err = proc.communicate()[1]
    done.set(); t.join()
    if proc.returncode != 0:
        print(f"!! {label} {sset} failed:\n{err[-2000:]}")
        return
    with open(out, "a") as f:
        f.write(json.dumps({"type": "memory", "peak_rss_mb": round(peak["self"], 1),
                            "peak_xpc_rss_growth_mb": round(peak["xpc"], 1)}) + "\n")
    print(f"{label:22s} {sset:9s} {err.strip().splitlines()[-1]}  rss {peak['self']:.0f} MB xpc+{peak['xpc']:.0f} MB", flush=True)


if __name__ == "__main__":
    RAW.mkdir(parents=True, exist_ok=True)
    filt = sys.argv[1:]
    for label, args, sets in MATRIX:
        for s in sets:
            key = f"{label}__{s}"
            if filt and not any(f in key for f in filt):
                continue
            if not (BENCH / f"data/{s}/manifest.jsonl").exists():
                print(f"-- skip {key}: no data (run ./fetch_data.sh)")
                continue
            run(label, args, s)

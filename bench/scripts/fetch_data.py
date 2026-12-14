#!/usr/bin/env python3
"""Fetch small, fixed test subsets for the Bolo ASR benchmark.

Uses the Hugging Face datasets-server /rows API so only the selected clips are downloaded
(not whole multi-GB archives). Every clip is converted to 16 kHz mono 16-bit WAV with ffmpeg.
Selection is deterministic (fixed offsets + filters), so reruns produce the same set.

Output: bench/data/<set>/<id>.wav and bench/data/<set>/manifest.jsonl
  {"id", "audio", "ref", "duration", "speaker", "source"}
"""
import json, os, subprocess, sys, time, urllib.parse, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent / "data"
API = "https://datasets-server.huggingface.co/rows"

SETS = {
    # US English, read audiobook speech. CC-BY-4.0.
    "en-us": dict(dataset="openslr/librispeech_asr", config="clean", split="test", total=2620,
                  text="text", speaker="speaker_id", want=40, min_dur=3, max_dur=20, per_speaker=2,
                  pages=26),
    # British (England) English, read sentences. VCTK, CC-BY-4.0. accent == "English" only.
    "en-gb": dict(dataset="sanchit-gandhi/vctk", config="default", split="train", total=88156,
                  text="text", speaker="speaker_id", want=40, min_dur=2.5, max_dur=15, per_speaker=4,
                  pages=120, length=100, per_page=2, filt=lambda r: r.get("accent") == "English" and "_mic1" in (r.get("file") or "")
                  and len(r["text"].split()) >= 10),
    # Indian English, 117 speakers across India. Svarah (AI4Bharat), CC-BY-4.0.
    # The official ai4bharat/Svarah copy is gated (sign-in + accept), so this uses the ungated
    # CC-BY redistribution Bhargav0044/svarah1 (same 6656 clips, same text).
    "en-in": dict(dataset="Bhargav0044/svarah1", config="default", split="train", total=6656,
                  text="text", speaker=None, want=40, min_dur=3, max_dur=15, per_speaker=1,
                  pages=40),
    # Hinglish: MUCS 2021 Hindi-English code-switch test (spoken tutorials). CC-BY-4.0.
    # References are Devanagari for Hindi words + Latin for some English words;
    # score.py romanises them (see README / RESULTS).
    "hinglish": dict(dataset="dianavdavidson/MUCS-Hinglish", config="default", split="test", total=3136,
                     text="transcript", speaker="speaker_id", want=40, min_dur=3, max_dur=15, per_speaker=3,
                     pages=32, filt=lambda r: (r.get("ratio_english_words") or 0) >= 0.15),
}


def get_json(url, tries=8):
    for i in range(tries):
        try:
            with urllib.request.urlopen(url, timeout=60) as f:
                return json.load(f)
        except Exception as e:  # rate limits / transient
            if i == tries - 1:
                raise
            time.sleep(15 * (i + 1))  # 429s from datasets-server


def download(url, dest, tries=8):
    for i in range(tries):
        try:
            urllib.request.urlretrieve(url, dest)
            return
        except Exception:
            if i == tries - 1:
                raise
            time.sleep(10 * (i + 1))


def to_wav16k(src, dst):
    subprocess.run(["ffmpeg", "-nostdin", "-loglevel", "error", "-y", "-i", src, "-ac", "1", "-ar", "16000",
                    "-sample_fmt", "s16", dst], check=True)


def duration(path):
    out = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                         capture_output=True, text=True, check=True).stdout
    return float(out.strip())


def fetch_set(name, cfg):
    outdir = ROOT / name
    manifest = outdir / "manifest.jsonl"
    if manifest.exists() and sum(1 for _ in open(manifest)) >= cfg["want"]:
        print(f"[{name}] already present, skipping")
        return
    outdir.mkdir(parents=True, exist_ok=True)
    tmp = outdir / "_tmp"
    tmp.mkdir(exist_ok=True)
    rows_out, per_spk, total_dur = [], {}, 0.0
    step = cfg["total"] // cfg["pages"]
    for p in range(cfg["pages"]):
        if len(rows_out) >= cfg["want"]:
            break
        q = dict(dataset=cfg["dataset"], config=cfg["config"], split=cfg["split"], offset=p * step, length=cfg.get("length", 20))
        data = get_json(API + "?" + urllib.parse.urlencode(q))
        taken = 0
        for item in data.get("rows", []):
            if len(rows_out) >= cfg["want"] or taken >= cfg.get("per_page", 2):
                break
            r = item["row"]
            if cfg.get("filt") and not cfg["filt"](r):
                continue
            spk = str(r.get(cfg["speaker"])) if cfg["speaker"] else f"row{item['row_idx']}"
            if per_spk.get(spk, 0) >= cfg["per_speaker"]:
                continue
            if "duration" in r and r["duration"] and not (cfg["min_dur"] <= r["duration"] <= cfg["max_dur"]):
                continue
            audio = r["audio"]
            src = audio[0]["src"] if isinstance(audio, list) else audio["src"]
            cid = f"{name}-{item['row_idx']:05d}"
            raw = tmp / (cid + ".bin")
            wav = outdir / (cid + ".wav")
            download(src, raw)
            to_wav16k(str(raw), str(wav))
            raw.unlink()
            d = duration(str(wav))
            if not (cfg["min_dur"] <= d <= cfg["max_dur"]):
                wav.unlink()
                continue
            per_spk[spk] = per_spk.get(spk, 0) + 1
            taken += 1
            total_dur += d
            rows_out.append(dict(id=cid, audio=wav.name, ref=r[cfg["text"]].strip(), duration=round(d, 3),
                                 speaker=spk, source=f"{cfg['dataset']}:{cfg['split']}:{item['row_idx']}"))
            print(f"[{name}] {len(rows_out):2d}/{cfg['want']} {cid} {d:5.1f}s")
        time.sleep(2)
    tmp.rmdir()
    with open(manifest, "w") as f:
        for r in rows_out:
            f.write(json.dumps(r, ensure_ascii=False) + "\n")
    print(f"[{name}] {len(rows_out)} clips, {total_dur/60:.1f} min")


if __name__ == "__main__":
    names = sys.argv[1:] or list(SETS)
    for n in names:
        fetch_set(n, SETS[n])

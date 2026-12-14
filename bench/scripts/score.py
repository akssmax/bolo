#!/usr/bin/env python3
"""Step 4: score results/raw/*.jsonl against the references; write results/asr_summary.json
and results/asr_tables.md. Normalisation is in textnorm.py (documented there).

WER and CER are corpus-level: total edits / total reference words (characters), so long
clips weigh more, as in most ASR papers.
"""
import json, statistics, sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from textnorm import has_devanagari, loose_key, normalise_en, normalise_hinglish  # noqa: E402

BENCH = Path(__file__).resolve().parent.parent
RAW = BENCH / "results/raw"


def edits(a, b):
    """Levenshtein distance between sequences a (ref) and b (hyp)."""
    prev = list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        cur = [i]
        for j, y in enumerate(b, 1):
            cur.append(min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (x != y)))
        prev = cur
    return prev[-1]


def refs(sset):
    return {json.loads(l)["id"]: json.loads(l) for l in open(BENCH / f"data/{sset}/manifest.jsonl")}


def score_file(path):
    label, sset = path.stem.split("__")
    R = refs(sset)
    rows = [json.loads(l) for l in open(path)]
    clips = [r for r in rows if r["type"] == "clip"]
    summ = next((r for r in rows if r["type"] == "summary"), None)
    if summ is None:  # run still going or failed
        return None
    mem = next((r for r in rows if r["type"] == "memory"), {})
    lat = [r["eoa_to_text_sec"] for r in rows if r["type"] == "latency"]
    hing = sset == "hinglish"
    norm = normalise_hinglish if hing else normalise_en
    we = wn = ce = cn = le = 0
    dev_out = 0
    worst = []
    for c in clips:
        ref, hyp = norm(R[c["id"]]["ref"]).split(), norm(c["hyp"]).split()
        e = edits(ref, hyp)
        we += e; wn += len(ref)
        worst.append((e / max(len(ref), 1), c["id"], R[c["id"]]["ref"], c["hyp"]))
        if hing:
            ce += edits("".join(ref), "".join(hyp)); cn += len("".join(ref))
            le += edits([loose_key(w) for w in ref], [loose_key(w) for w in hyp])
            dev_out += has_devanagari(c["hyp"])
    is_apple = "apple" in label
    out = {
        "label": label, "set": sset, "n": len(clips), "audio_min": round(summ["audio_sec"] / 60, 2),
        "wer": round(100 * we / wn, 2),
        "rtf": round(summ["rtf"], 4), "x_realtime": round(1 / max(summ["rtf"], 1e-6)),
        "eoa_latency_sec": round(statistics.median(lat), 3) if lat else None,
        "load_sec": round(summ["load_sec"], 2), "first_infer_sec": round(summ["first_infer_sec"], 2),
        "model_mb": round(summ["model_mb"]) if summ["model_mb"] > 0 else None,
        # Apple runs out of process: the recogniser daemon's growth is the meaningful number.
        "peak_rss_mb": mem.get("peak_xpc_rss_growth_mb") if is_apple else mem.get("peak_rss_mb"),
        "peak_footprint_mb": None if is_apple else round(summ["peak_footprint_mb"]),
        "worst": sorted(worst, reverse=True)[:3],
    }
    if hing:
        out.update(cer=round(100 * ce / cn, 2), wer_loose=round(100 * le / wn, 2),
                   devanagari_out_pct=round(100 * dev_out / len(clips)))
    return out


def main():
    results = [r for r in (score_file(p) for p in sorted(RAW.glob("*__*.jsonl"))) if r]
    (BENCH / "results/asr_summary.json").write_text(json.dumps(results, indent=1, ensure_ascii=False))
    by = defaultdict(list)
    for r in results:
        by[r["set"]].append(r)
    names = {"en-us": "US English (LibriSpeech test-clean)", "en-gb": "British English (VCTK, England accents)",
             "en-in": "Indian English (Svarah)", "hinglish": "Hinglish (MUCS 2021 test, romanised)"}
    md = []
    for s in ["en-us", "en-gb", "en-in", "hinglish"]:
        if s not in by:
            continue
        rs = sorted(by[s], key=lambda r: r.get("wer_loose", r["wer"]))
        n, mins = rs[0]["n"], rs[0]["audio_min"]
        md.append(f"### {names[s]} — {n} clips, {mins} min\n")
        if s == "hinglish":
            md.append("| Model | WER (romanised) | WER (loose) | CER | Devanagari out | × real time | End-of-audio → text | Peak RAM (RSS) |")
            md.append("|---|---:|---:|---:|---:|---:|---:|---:|")
        else:
            md.append("| Model | WER | × real time | End-of-audio → text | Peak RAM (RSS) | Footprint | Load (this run) |")
            md.append("|---|---:|---:|---:|---:|---:|---:|")
        for r in rs:
            lat = f"{r['eoa_latency_sec']:.2f} s" if r["eoa_latency_sec"] is not None else "–"
            ram = f"{r['peak_rss_mb']:.0f} MB" if r["peak_rss_mb"] is not None else "–"
            if s == "hinglish":
                md.append(f"| {r['label']} | {r['wer']:.1f}% | {r['wer_loose']:.1f}% | {r['cer']:.1f}% | "
                          f"{r['devanagari_out_pct']}% | {r['x_realtime']}× | {lat} | {ram} |")
            else:
                fp = f"{r['peak_footprint_mb']} MB" if r["peak_footprint_mb"] else "–"
                md.append(f"| {r['label']} | {r['wer']:.1f}% | {r['x_realtime']}× | {lat} | {ram} | {fp} | {r['load_sec']:.2f} s |")
        md.append("")
    (BENCH / "results/asr_tables.md").write_text("\n".join(md))
    print("\n".join(md))


if __name__ == "__main__":
    main()

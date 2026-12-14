#!/usr/bin/env python3
"""Score cleanup outputs (results/raw/cleanup_*.jsonl) against cleanup/cases.jsonl.

exact      output == expected, byte for byte (after trimming)
loose      equal after lowercasing, dropping punctuation and collapsing whitespace/newlines
           (so "1. Hiring" list formatting and capitals don't count, words and order do)
char_ed    character edit distance / length of expected (lower is better; 0 = perfect)
hinglish_kept  Hinglish cases only: no Devanagari and >= 70% of the expected words present
               (catches translation to English)
"""
import json, re, statistics, sys
from collections import defaultdict
from pathlib import Path

BENCH = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(BENCH / "scripts"))
from score import edits  # noqa: E402

cases = {c["id"]: c for c in map(json.loads, open(BENCH / "cleanup/cases.jsonl"))}


def loose(s):
    s = re.sub(r"(?m)^\s*\d+[.)]\s*", "", s.lower())
    return " ".join(re.sub(r"[^\w\s']", " ", s).split())


rows = defaultdict(dict)
meta = defaultdict(dict)
for f in sorted((BENCH / "results/raw").glob("cleanup_*.jsonl")):
    for r in map(json.loads, open(f)):
        if r["type"] == "case":
            rows[r["system"]][r["id"]] = r
        else:
            meta[r["system"]].update(r)

ORDER = ["rules", "fm-shipped", "fm-prompt", "qwen3.5-0.8b-4bit", "qwen3.5-2b-4bit"]
cats = ["filler", "backtrack", "list", "spelling", "hinglish", "clean"]
summary = []
for sysname in [s for s in ORDER if s in rows] + [s for s in rows if s not in ORDER]:
    R = rows[sysname]
    ex = lo = 0; ed = []; kept = []; per = defaultdict(lambda: [0, 0])
    for cid, c in cases.items():
        out = R[cid]["out"].strip()
        e, l = out == c["expected"], loose(out) == loose(c["expected"])
        ex += e; lo += l
        ed.append(edits(c["expected"], out) / max(1, len(c["expected"])))
        per[c["category"]][0] += l; per[c["category"]][1] += 1
        if c["category"] == "hinglish":
            exp_w = set(loose(c["expected"]).split()); got = set(loose(out).split())
            kept.append(not re.search(r"[ऀ-ॿ]", out) and len(exp_w & got) / len(exp_w) >= 0.7)
    lat = [R[c]["sec"] for c in cases]
    gen = [R[c].get("gen_tokens", -1) for c in cases]
    tps = sum(g for g in gen if g > 0) / sum(R[c]["sec"] for c, g in zip(cases, gen) if g > 0) if any(g > 0 for g in gen) else None
    gtps = [R[c]["gen_tps"] for c in cases if R[c].get("gen_tps")]
    ptps = [R[c]["prompt_tps"] for c in cases if R[c].get("prompt_tps")]
    ptok = [R[c]["prompt_tokens"] for c in cases if R[c].get("prompt_tokens", -1) > 0]
    summary.append(dict(decode_tps=round(statistics.median(gtps)) if gtps else None,
                        prefill_tps=round(statistics.median(ptps)) if ptps else None,
                        prompt_tokens=round(statistics.mean(ptok)) if ptok else None,
                        gen_tokens_mean=round(statistics.mean([g for g in gen if g > 0]), 1) if any(g > 0 for g in gen) else None,system=sysname, exact=ex, loose=lo, n=len(cases), char_ed=round(100 * statistics.mean(ed), 1),
                        hinglish_kept=f"{sum(kept)}/{len(kept)}", per_cat={k: f"{v[0]}/{v[1]}" for k, v in per.items()},
                        lat_med=round(statistics.median(lat), 3), lat_p90=round(sorted(lat)[int(0.9 * len(lat)) - 1], 3),
                        tok_s=round(tps) if tps else None, warmup=meta[sysname].get("sec") if sysname != "rules" else None,
                        load_sec=meta[sysname].get("load_sec"), peak_gb=meta[sysname].get("peak_mem_gb")))

md = ["| System | Exact | Loose match | Char edit dist. | " + " | ".join(cats) + " | Hinglish kept Roman | Latency median / p90 | Output tok ÷ total time | Decode tok/s | Prefill tok/s |",
      "|---|---:|---:|---:|" + "---:|" * len(cats) + "---:|---:|---:|---:|---:|"]
for s in summary:
    md.append(f"| {s['system']} | {s['exact']}/{s['n']} | {s['loose']}/{s['n']} | {s['char_ed']}% | "
              + " | ".join(s["per_cat"].get(k, "") for k in cats)
              + f" | {s['hinglish_kept']} | {s['lat_med']*1000:.0f} / {s['lat_p90']*1000:.0f} ms | {s['tok_s'] or '–'} | {s['decode_tps'] or '–'} | {s['prefill_tps'] or '–'} |")
(BENCH / "results/cleanup_summary.json").write_text(json.dumps(summary, indent=1))
(BENCH / "results/cleanup_table.md").write_text("\n".join(md) + "\n")
print("\n".join(md))

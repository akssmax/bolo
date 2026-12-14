#!/usr/bin/env python3
"""Run the cleanup cases through Qwen3.5 (4-bit, MLX) after the rule cleaner, with the same
prompt as fm-prompt (cleanup/prompt.txt). Needs results/raw/cleanup_swift.jsonl (rules output).

Usage: .venv/bin/python cleanup/run_mlx.py mlx-community/Qwen3.5-0.8B-4bit [label]
Records per case: latency, time to first token, prompt/generation tokens per second, and the
process's peak MLX memory (weights + KV cache)."""
import json, sys, time
from pathlib import Path

import mlx.core as mx
from mlx_lm import load, stream_generate

BENCH = Path(__file__).resolve().parent.parent
repo = sys.argv[1]
label = sys.argv[2] if len(sys.argv) > 2 else repo.split("/")[-1]
SPELL = {"en-US": "American English", "en-GB": "British English"}
prompt_t = (BENCH / "cleanup/prompt.txt").read_text()
cases = [json.loads(l) for l in open(BENCH / "cleanup/cases.jsonl")]
rules = {r["id"]: r["out"] for r in map(json.loads, open(BENCH / "results/raw/cleanup_swift.jsonl"))
         if r.get("system") == "rules"}

t0 = time.perf_counter()
model, tok = load(repo)
load_sec = time.perf_counter() - t0
weights_gb = mx.get_peak_memory() / 1e9


def run(system, user):
    msgs = [{"role": "system", "content": system}, {"role": "user", "content": user}]
    prompt = tok.apply_chat_template(msgs, add_generation_prompt=True, tokenize=False, enable_thinking=False)
    t = time.perf_counter(); first = None; text = ""; last = None
    for r in stream_generate(model, tok, prompt, max_tokens=256):
        if first is None:
            first = time.perf_counter() - t
        text += r.text; last = r
    return text.strip(), time.perf_counter() - t, first, last


# warm-up (first call compiles kernels)
tw = time.perf_counter(); run("Reply with OK.", "Hi"); warm = time.perf_counter() - tw
out = open(BENCH / f"results/raw/cleanup_{label}.jsonl", "w")
out.write(json.dumps({"type": "warmup", "system": label, "sec": warm, "load_sec": load_sec,
                      "weights_gb": weights_gb}) + "\n")
mx.reset_peak_memory()
for c in cases:
    system = prompt_t.replace("{SPELLING}", SPELL.get(c["locale"], "Indian English (British-style)"))
    text, sec, ttft, last = run(system, "Dictated text:\n" + rules[c["id"]])
    out.write(json.dumps({"type": "case", "system": label, "id": c["id"], "out": text, "sec": sec, "ttft": ttft,
                          "prompt_tokens": last.prompt_tokens, "gen_tokens": last.generation_tokens,
                          "prompt_tps": last.prompt_tps, "gen_tps": last.generation_tps}, ensure_ascii=False) + "\n")
    print(f"{c['id']:12s} {sec:5.2f}s {last.generation_tps:5.0f} tok/s | {text[:70]!r}", flush=True)
out.write(json.dumps({"type": "summary", "system": label, "peak_mem_gb": mx.get_peak_memory() / 1e9}) + "\n")
print(f"load {load_sec:.1f}s, weights {weights_gb:.2f} GB, peak {mx.get_peak_memory()/1e9:.2f} GB")

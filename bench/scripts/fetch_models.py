#!/usr/bin/env python3
"""Download model repos (or a subfolder) from Hugging Face into bench/models/<name>.
Parakeet (FluidAudio) and Apple Speech assets are fetched by their own runtimes instead."""
import json, sys, urllib.request, urllib.parse
from pathlib import Path

MODELS = Path(__file__).resolve().parent.parent / "models"
REPOS = {
    # WhisperKit's compressed large-v3-turbo build (~632 MB).
    "whisper-turbo-632": ("argmaxinc/whisperkit-coreml", "openai_whisper-large-v3-v20240930_turbo_632MB"),
    # Oriserve Whisper-Hindi2Hinglish-Apex (Apache-2.0) converted to Core ML for WhisperKit by
    # kumargaurav9013 with argmaxinc/whisperkittools; encoder palettised to 6 bits.
    "hinglish-apex-coreml": ("kumargaurav9013/whisper-hindi2hinglish-apex-coreml", ""),
}


def tree(repo, path=""):
    url = f"https://huggingface.co/api/models/{repo}/tree/main/{urllib.parse.quote(path)}?recursive=1"
    with urllib.request.urlopen(url) as f:
        return [x for x in json.load(f) if x["type"] == "file"]


def fetch(name):
    repo, sub = REPOS[name]
    dest = MODELS / name
    files = tree(repo, sub)
    for f in files:
        rel = f["path"][len(sub) + 1:] if sub else f["path"]
        out = dest / rel
        if out.exists() and out.stat().st_size == f["size"]:
            continue
        out.parent.mkdir(parents=True, exist_ok=True)
        url = f"https://huggingface.co/{repo}/resolve/main/{urllib.parse.quote(f['path'])}"
        print(f"[{name}] {rel} ({f['size']/1e6:.1f} MB)")
        urllib.request.urlretrieve(url, out)
    print(f"[{name}] {sum(f['size'] for f in files)/1e6:.0f} MB in {dest}")


if __name__ == "__main__":
    for n in sys.argv[1:] or list(REPOS):
        fetch(n)

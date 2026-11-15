"""Generate an image with a local Ollama image model into <project>/assets/_incoming/.

Usage:
  py ollama_image.py --project <dir> --name <base_name> --prompt "<text>"
                     [--model x/z-image-turbo] [--count 1] [--width 1024] [--height 1024] [--seed N]

Writes <name>_<timestamp>_<n>.png plus a matching .json sidecar (prompt, model, seed, time).
Stdlib only.
"""
import argparse
import base64
import datetime as dt
import json
import os
import random
import sys
import urllib.error
import urllib.request
from pathlib import Path


def generate(host: str, model: str, prompt: str, width: int, height: int, seed: int) -> bytes:
    body = {
        "model": model,
        "prompt": prompt,
        "stream": False,
        "width": width,
        "height": height,
        "options": {"seed": seed},
    }
    req = urllib.request.Request(
        f"{host}/api/generate",
        data=json.dumps(body).encode(),
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=600) as resp:
        data = json.loads(resp.read())
    # Image models return base64 in "image" (or "images": [...]) — accept either.
    b64 = data.get("image") or (data.get("images") or [None])[0]
    if not b64:
        keys = ", ".join(data.keys())
        raise RuntimeError(f"No image in response (keys: {keys}). Is '{model}' an image model?")
    return base64.b64decode(b64)


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--project", required=True, help="Godot project folder")
    p.add_argument("--name", required=True, help="base file name, snake_case")
    p.add_argument("--prompt", required=True)
    p.add_argument("--model", default=os.environ.get("OLLAMA_IMAGE_MODEL", "x/z-image-turbo"))
    p.add_argument("--count", type=int, default=1)
    p.add_argument("--width", type=int, default=1024)
    p.add_argument("--height", type=int, default=1024)
    p.add_argument("--seed", type=int, default=None)
    a = p.parse_args()

    host = os.environ.get("OLLAMA_HOST", "http://localhost:11434").rstrip("/")
    if not host.startswith("http"):
        host = "http://" + host
    host = host.replace("0.0.0.0", "localhost")  # OLLAMA_HOST is often a server bind address

    out_dir = Path(a.project) / "assets" / "_incoming"
    out_dir.mkdir(parents=True, exist_ok=True)
    stamp = dt.datetime.now().strftime("%Y%m%d_%H%M%S")

    for i in range(1, a.count + 1):
        seed = a.seed + i - 1 if a.seed is not None else random.randint(0, 2**31 - 1)
        try:
            png = generate(host, a.model, a.prompt, a.width, a.height, seed)
        except urllib.error.URLError as e:
            print(f"Can't reach Ollama at {host} ({e}). Is `ollama serve` running?", file=sys.stderr)
            return 1
        base = out_dir / f"{a.name}_{stamp}_{i:02d}"
        base.with_suffix(".png").write_bytes(png)
        base.with_suffix(".json").write_text(json.dumps({
            "source": "ollama",
            "model": a.model,
            "prompt": a.prompt,
            "seed": seed,
            "width": a.width,
            "height": a.height,
            "created": dt.datetime.now().isoformat(timespec="seconds"),
            "status": "incoming",
        }, indent=2))
        print(base.with_suffix(".png"))
    return 0


if __name__ == "__main__":
    sys.exit(main())

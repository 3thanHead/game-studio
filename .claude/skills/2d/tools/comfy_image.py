"""Generate images through a local ComfyUI server into <project>/assets/_incoming/.

Usage:
  py comfy_image.py --project <dir> --name <base_name> --prompt "<text>"
                    [--workflow sprite_sdxl_pixel] [--negative "<text>"] [--count 4]
                    [--width 1024] [--height 1024] [--seed N] [--steps N] [--cfg F]
                    [--input reference.png]   (edit workflows such as flux_kontext_edit)

Workflows are ComfyUI "Export (API)" JSON files in ../workflows/. The script finds nodes
by their title (_meta.title), so any exported workflow works if you title its nodes:
  POSITIVE (text), NEGATIVE (text), LATENT (width/height/batch_size),
  SAMPLER (seed/steps/cfg), SAVE (filename_prefix). Missing titles are simply skipped.

Each image is written as <name>_<timestamp>_<n>.png with a .json sidecar describing how it
was made. Stdlib only. Server URL: env COMFYUI_URL (default http://127.0.0.1:8188).
"""
import argparse
import datetime as dt
import json
import os
import random
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import uuid
from pathlib import Path

WORKFLOW_DIR = Path(__file__).resolve().parent.parent / "workflows"


def http(url: str, body: dict | None = None) -> bytes:
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(url, data=data, headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.read()
    except urllib.error.HTTPError as e:
        raise RuntimeError(f"{e.code} from {url}:\n{e.read().decode(errors='replace')}") from None


def upload(url: str, path: Path) -> str:
    """Upload an image to ComfyUI's input folder; returns the stored file name."""
    boundary = uuid.uuid4().hex
    crlf = "\r\n"
    head = crlf.join([
        f"--{boundary}",
        f'Content-Disposition: form-data; name="image"; filename="{path.name}"',
        "Content-Type: image/png", "", ""]).encode()
    tail = crlf.join([
        "", f"--{boundary}",
        'Content-Disposition: form-data; name="overwrite"', "", "true",
        f"--{boundary}--", ""]).encode()
    req = urllib.request.Request(f"{url}/upload/image", data=head + path.read_bytes() + tail,
                                 headers={"Content-Type": f"multipart/form-data; boundary={boundary}"})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read())["name"]


def by_title(wf: dict, title: str) -> dict | None:
    for node in wf.values():
        if node.get("_meta", {}).get("title") == title:
            return node["inputs"]
    return None


def set_if(wf: dict, title: str, **values) -> None:
    inputs = by_title(wf, title)
    if inputs is None:
        return
    for k, v in values.items():
        if v is not None and k in inputs:
            inputs[k] = v


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--project", required=True, help="Godot project folder")
    p.add_argument("--name", required=True, help="base file name, snake_case")
    p.add_argument("--prompt", required=True)
    p.add_argument("--negative", default=None, help="override the workflow's negative prompt")
    p.add_argument("--workflow", default="sprite_sdxl_pixel", help="name in workflows/ or a path")
    p.add_argument("--count", type=int, default=4, help="images in one batch")
    p.add_argument("--width", type=int, default=None)
    p.add_argument("--height", type=int, default=None)
    p.add_argument("--seed", type=int, default=None)
    p.add_argument("--steps", type=int, default=None)
    p.add_argument("--cfg", type=float, default=None)
    p.add_argument("--input", default=None, help="reference image for edit workflows (node titled INPUT)")
    a = p.parse_args()

    url = os.environ.get("COMFYUI_URL", "http://127.0.0.1:8188").rstrip("/")
    wf_path = Path(a.workflow)
    if not wf_path.suffix:
        wf_path = WORKFLOW_DIR / f"{a.workflow}.json"
    wf = json.loads(wf_path.read_text())

    seed = a.seed if a.seed is not None else random.randint(0, 2**31 - 1)
    set_if(wf, "POSITIVE", text=a.prompt)
    set_if(wf, "NEGATIVE", text=a.negative)
    set_if(wf, "LATENT", width=a.width, height=a.height, batch_size=a.count)
    set_if(wf, "SAMPLER", seed=seed, steps=a.steps, cfg=a.cfg)
    set_if(wf, "BATCH", amount=a.count)
    set_if(wf, "SAVE", filename_prefix=f"claude/{a.name}")
    if a.input:
        up = upload(url, Path(a.input))
        set_if(wf, "INPUT", image=up)

    try:
        resp = json.loads(http(f"{url}/prompt", {"prompt": wf, "client_id": str(uuid.uuid4())}))
    except urllib.error.URLError as e:
        print(f"Can't reach ComfyUI at {url} ({e.reason}). Start it with tools/start_comfyui.ps1", file=sys.stderr)
        return 1
    prompt_id = resp["prompt_id"]
    print(f"queued {prompt_id} (seed {seed}, {a.count} image(s))", file=sys.stderr)

    started = time.time()
    while True:
        hist = json.loads(http(f"{url}/history/{prompt_id}"))
        if prompt_id in hist:
            entry = hist[prompt_id]
            break
        if time.time() - started > 900:
            print("Timed out after 15 min.", file=sys.stderr)
            return 1
        time.sleep(1)

    status = entry.get("status", {})
    if status.get("status_str") == "error":
        print(json.dumps(status.get("messages", []), indent=2), file=sys.stderr)
        return 1

    out_dir = Path(a.project) / "assets" / "_incoming"
    out_dir.mkdir(parents=True, exist_ok=True)
    stamp = dt.datetime.now().strftime("%Y%m%d_%H%M%S")
    n = 0
    for node_out in entry["outputs"].values():
        for img in node_out.get("images", []):
            if img.get("type") != "output":
                continue
            n += 1
            q = urllib.parse.urlencode({k: img[k] for k in ("filename", "subfolder", "type")})
            base = out_dir / f"{a.name}_{stamp}_{n:02d}"
            base.with_suffix(".png").write_bytes(http(f"{url}/view?{q}"))
            base.with_suffix(".json").write_text(json.dumps({
                "source": "comfyui",
                "workflow": wf_path.name,
                "input": a.input,
                "prompt": a.prompt,
                "negative": (by_title(wf, "NEGATIVE") or {}).get("text"),
                "seed": seed,
                "batch_index": n - 1,
                "width": (by_title(wf, "LATENT") or {}).get("width"),
                "height": (by_title(wf, "LATENT") or {}).get("height"),
                "created": dt.datetime.now().isoformat(timespec="seconds"),
                "status": "incoming",
            }, indent=2))
            print(base.with_suffix(".png"))
    print(f"done in {time.time() - started:.0f}s", file=sys.stderr)
    return 0 if n else 1


if __name__ == "__main__":
    sys.exit(main())

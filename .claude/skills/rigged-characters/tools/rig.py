"""Rigged 2D characters: ComfyUI concept -> body parts -> Godot Skeleton2D rig + animations.

Usage (run from anywhere; the spec lives inside a Godot project, e.g. <project>/rigs/<name>.json):
  py rig.py concept <spec> [--count 2]            generate concept candidates (FLUX, style preset)
  py rig.py concept <spec> --approve <png>        copy the chosen concept to the spec's concept path
  py rig.py parts   <spec> [--part head ...] [--count 2] [--force] [--dry-run]
                                                  cut each body part out of the concept (FLUX Kontext)
  py rig.py build   <spec> [--pick head=2 ...] [--relayout]
                                                  matte + scale parts, lay out bones, write the Godot
                                                  scene, animation library and a preview contact sheet
--pick part=K uses candidate K of the newest batch (default 1), or part=<path to png>.
--relayout skips matting and re-uses assets/characters/<c>/parts/<part>.png (fast anchor tweaks).
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import shutil
import subprocess
import sys
from pathlib import Path

from PIL import Image

import gait
import rigkit as rk

WORKFLOWS = rk.SKILL_DIR / "workflows"


def comfy(spec: dict, name: str, prompt: str, seed: int, count: int, workflow: Path,
          image: Path | None = None) -> int:
    cmd = [sys.executable, str(rk.STUDIO_TOOLS / "comfy_image.py"), "--project", str(spec["_project"]),
           "--workflow", str(workflow), "--name", name, "--count", str(count), "--seed", str(seed),
           "--prompt", prompt]
    if image:
        cmd += ["--input", str(image)]
    return subprocess.run(cmd).returncode


def cmd_concept(spec: dict, a) -> int:
    d = rk.char_dirs(spec)
    if a.approve:
        d["concept"].parent.mkdir(parents=True, exist_ok=True)
        img = Image.open(a.approve)
        (img.transpose(Image.FLIP_LEFT_RIGHT) if a.flip else img).save(d["concept"])
        side = Path(a.approve).with_suffix(".json")
        if side.exists():
            shutil.copy2(side, d["concept"].with_suffix(".json"))
        print(f"approved concept -> {d['concept']}")
        return 0
    prompt = (f"Side view character design sheet: {spec['description']}. Seen exactly from the side in full profile, "
              f"like a 2D side-scrolling platformer character, only one eye visible, nose pointing to the side, "
              f"body turned 90 degrees away from the camera. Full body, standing upright in a neutral relaxed pose, "
              f"arms hanging down at the sides, legs straight, nothing held across the body, the whole body visible "
              f"with empty margin around it. {spec['_style']['concept']}. "
              f"Plain flat white background, no ground, no shadow, no text.")
    return comfy(spec, f"{spec['character']}_concept", prompt, a.seed or spec["seed"], a.count,
                 WORKFLOWS / "concept_flux.json")


def cmd_parts(spec: dict, a) -> int:
    d = rk.char_dirs(spec)
    if not d["concept"].exists():
        print(f"no approved concept at {d['concept']} (run: concept --approve)", file=sys.stderr)
        return 1
    keep = spec["_style"].get("keep", "")
    for i, (name, part) in enumerate(spec["_parts"].items()):
        if a.part and name not in a.part:
            continue
        base = f"{spec['character']}_{name}"
        if not a.force and list(d["incoming"].glob(f"{base}_2*.png")):
            print(f"skip {name} (candidates exist; --force to regenerate)")
            continue
        bg = rk.KEY_WORDS[part.get("bg", "magenta")]
        if part.get("method") == "crop":
            prompt = (f"{part['prompt']}. Keep exactly the same character design, clothing, colors, line work, "
                      f"shading and art style, {keep}, same side view. Flat solid {bg} background, no shadow, no ground.")
        else:
            prompt = (f"Remove everything except {part['prompt']}. Show ONLY that one part, isolated and centered with "
                      f"empty space around it, as a separate cut-out game asset for a 2D skeletal animation rig. "
                      f"Keep exactly the same character design, colors, line work, shading and art style, {keep}. "
                      f"Flat solid {bg} background, no shadow, no ground, no gradient.")
        print(f"[{name}] seed {spec['seed'] + i}")
        if a.dry_run:
            print("   ", prompt)
            continue
        rc = comfy(spec, base, prompt, spec["seed"] + i, a.count, rk.STUDIO_TOOLS.parent / "workflows" /
                   "flux_kontext_edit.json", d["concept"])
        if rc:
            return rc
    return 0


def newest_candidate(incoming: Path, base: str, k: int) -> Path:
    found = sorted(incoming.glob(f"{base}_2*_{k:02d}.png"))
    if not found:
        raise SystemExit(f"no candidate {k} for {base} in {incoming}")
    return found[-1]


def cmd_build(spec: dict, a) -> int:
    d = rk.char_dirs(spec)
    proj, c = spec["_project"], spec["character"]
    picks = dict(p.split("=", 1) for p in a.pick)
    d["parts"].mkdir(parents=True, exist_ok=True)
    wholes, sources = {}, {}
    for name, part in spec["_parts"].items():
        out = d["parts"] / f"_{name}_whole.png"
        if a.relayout and out.exists():
            wholes[name] = Image.open(out).convert("RGBA")
            continue
        choice = picks.get(name, "1")
        src = Path(choice) if not choice.isdigit() else newest_candidate(d["incoming"], f"{c}_{name}", int(choice))
        print(f"[{name}] matting {src.name}")
        wholes[name] = rk.clean_part(src, spec, part)
        wholes[name].save(out)
        sources[name] = src
    bones = rk.build_layout(spec, wholes)
    gait.apply(spec, bones)
    part_res = {}
    for b in bones:
        if b.piece not in part_res:
            p = d["parts"] / f"{b.piece}.png"
            b.image.save(p)
            part_res[b.piece] = "res://" + p.relative_to(proj).as_posix()
    lib = d["char"] / f"{c}_anims.tres"
    rk.write_anim_library(spec, bones, lib)
    if not d["script"].exists():
        d["script"].parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(rk.SKILL_DIR / "templates" / "godot" / "rig_character.gd", d["script"])
    rk.write_scene(spec, bones, d["scene"], "res://" + lib.relative_to(proj).as_posix(), part_res,
                   "res://" + d["script"].relative_to(proj).as_posix())
    preview = d["char"] / f"_{c}_preview.png"
    rk.contact_sheet(spec, bones).save(preview)
    if sources:
        update_manifest(spec, sources, part_res)
    print(f"scene   {d['scene']}\nanims   {lib}\npreview {preview}")
    return 0


def update_manifest(spec: dict, sources: dict[str, Path], part_res: dict[str, str]) -> None:
    path = spec["_project"] / "assets" / "asset_manifest.json"
    entries = json.loads(path.read_text()) if path.exists() else []
    pieces = rk.piece_map(spec)
    new = {}
    for piece, res in part_res.items():
        part = pieces[piece][0]
        if part not in sources:
            continue
        side = sources[part].with_suffix(".json")
        meta = json.loads(side.read_text()) if side.exists() else {}
        rel = res.removeprefix("res://")
        new[rel] = {"path": rel, "source": "comfyui", "workflow": "flux_kontext_edit.json",
                    "input": rk.char_dirs(spec)["concept"].relative_to(spec["_project"]).as_posix(),
                    "prompt": meta.get("prompt", ""), "seed": meta.get("seed"),
                    "batch_index": meta.get("batch_index"), "style": spec.get("style"),
                    "cleanup": f"rigged-characters build ({spec['_style'].get('matte')} matte), part '{part}'",
                    "created": dt.date.today().isoformat(), "status": "pending_review", "notes": ""}
    entries = [e for e in entries if e.get("path") not in new] + list(new.values())
    path.write_text(json.dumps(entries, indent=2) + "\n")


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    c = sub.add_parser("concept"); c.add_argument("spec"); c.add_argument("--count", type=int, default=2)
    c.add_argument("--approve"); c.add_argument("--flip", action="store_true", help="mirror a right-facing concept")
    c.add_argument("--seed", type=int)
    q = sub.add_parser("parts"); q.add_argument("spec"); q.add_argument("--part", nargs="*")
    q.add_argument("--count", type=int, default=2); q.add_argument("--force", action="store_true")
    q.add_argument("--dry-run", action="store_true")
    b = sub.add_parser("build"); b.add_argument("spec"); b.add_argument("--pick", nargs="*", default=[])
    b.add_argument("--relayout", action="store_true")
    a = p.parse_args()
    spec = rk.load_spec(Path(a.spec))
    return {"concept": cmd_concept, "parts": cmd_parts, "build": cmd_build}[a.cmd](spec, a)


if __name__ == "__main__":
    sys.exit(main())

"""Scaffold a new Godot 4.7 project in the monorepo and register it.

lab-* kinds create labs/<name>/ (experiments, flat layout, art in code; see the labs skill).
studio-* kinds create studio/<name>/ (games meant to ship, studio layout with assets/,
a manifest and ART_STYLE.md). Each gets a project.godot, a main scene and script, and a
"Run <Title>" entry in .vscode/launch.json. Prints what is still manual (README + CLAUDE.md tables).

  py tools/new_project.py <kebab-name> --title "Display Name" --kind lab-2d|lab-3d|studio-2d|studio-3d
"""
from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

KINDS = {
    # kind: (is_3d, renderer feature, rendering_method or None, is_lab layout)
    "lab-2d": (False, "GL Compatibility", "gl_compatibility", True),
    "lab-3d": (True, "GL Compatibility", "gl_compatibility", True),
    "studio-2d": (False, "GL Compatibility", "gl_compatibility", False),
    "studio-3d": (True, "Forward Plus", None, False),
}

ICON_SVG = """<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128">
<rect width="128" height="128" rx="24" fill="#478cbf"/>
<circle cx="64" cy="64" r="36" fill="#fff"/>
</svg>
"""


def project_godot(title: str, kind: str, main_scene: str, icon: bool) -> str:
    _, feature, method, _ = KINDS[kind]
    lines = [
        "; Engine configuration file.",
        "",
        "config_version=5",
        "",
        "[application]",
        "",
        f'config/name="{title}"',
        f'run/main_scene="{main_scene}"',
        f'config/features=PackedStringArray("4.7", "{feature}")',
    ]
    if icon:
        lines.append('config/icon="res://icon.svg"')
    lines += [
        "",
        "[display]",
        "",
        "window/size/viewport_width=1280",
        "window/size/viewport_height=720",
        'window/stretch/mode="canvas_items"',
        'window/stretch/aspect="expand"',
    ]
    if method:
        lines += [
            "",
            "[rendering]",
            "",
            f'renderer/rendering_method="{method}"',
            f'renderer/rendering_method.mobile="{method}"',
        ]
    return "\n".join(lines) + "\n"


def main_script(class_name: str, is_3d: bool, is_lab: bool) -> str:
    base = "Node3D" if is_3d else "Node2D"
    doc = ("## Builds the level in code, one beat at a time (see the labs skill)."
           if is_lab else "## Root of the main scene.")
    return f"class_name {class_name}\nextends {base}\n{doc}\n\n\nfunc _ready() -> void:\n\tpass\n"


def main_scene(script_path: str, is_3d: bool) -> str:
    node = "Node3D" if is_3d else "Node2D"
    return (
        "[gd_scene load_steps=2 format=3]\n\n"
        f'[ext_resource type="Script" path="{script_path}" id="1_main"]\n\n'
        f'[node name="Main" type="{node}"]\n'
        'script = ExtResource("1_main")\n'
    )


def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")


def add_launch_entry(title: str, rel: str) -> None:
    launch = ROOT / ".vscode" / "launch.json"
    data = json.loads(launch.read_text(encoding="utf-8"))
    configs = data["configurations"]
    name = f"Run {title}"
    if any(c.get("name") == name for c in configs):
        return
    entry = {"name": name, "type": "godot", "request": "launch",
             "project": "${workspaceFolder}/" + rel, "scene": "main"}
    # Keep "Run current scene" last.
    idx = next((i for i, c in enumerate(configs) if c.get("scene") == "current"), len(configs))
    configs.insert(idx, entry)
    launch.write_text(json.dumps(data, indent=4) + "\n", encoding="utf-8", newline="\n")


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("name", help="kebab-case folder name, e.g. rocket-frog")
    ap.add_argument("--title", required=True, help='display name, e.g. "Rocket Frog"')
    ap.add_argument("--kind", required=True, choices=sorted(KINDS))
    args = ap.parse_args()

    if not re.fullmatch(r"[a-z0-9]+(-[a-z0-9]+)*", args.name):
        ap.error("name must be kebab-case")
    is_3d, _, _, is_lab = KINDS[args.kind]
    rel = f"{'labs' if is_lab else 'studio'}/{args.name}"
    proj = ROOT / rel
    if proj.exists():
        ap.error(f"{rel} already exists")

    class_name = "".join(p.capitalize() for p in args.name.split("-")) + "Main"

    if is_lab:
        # labs layout: flat scripts/, main.gd builds the level, art in code.
        script_rel, scene_rel = "scripts/main.gd", "scenes/main.tscn"
        write(proj / "icon.svg", ICON_SVG)
    else:
        # studio layout: feature folders, assets with a manifest, ART_STYLE.md.
        script_rel, scene_rel = "scripts/world/main.gd", "scenes/main.tscn"
        for d in ("sprites", "textures", "ui", "concept"):
            (proj / "assets" / d).mkdir(parents=True, exist_ok=True)
            write(proj / "assets" / d / ".gitkeep", "")
        write(proj / "assets" / "asset_manifest.json", "[]\n")
        write(proj / "ART_STYLE.md",
              f"# {args.title} — art style\n\nStyle suffix (append to every ComfyUI prompt):\n`TODO`\n")

    write(proj / "project.godot", project_godot(args.title, args.kind, f"res://{scene_rel}", is_lab))
    write(proj / script_rel, main_script(class_name, is_3d, is_lab))
    write(proj / scene_rel, main_scene(f"res://{script_rel}", is_3d))
    add_launch_entry(args.title, rel)

    print(f"Created {rel} ({args.kind}) and added 'Run {args.title}' to .vscode/launch.json.")
    print("Still to do by hand:")
    print("  - add it to the layout and Projects table in README.md (Status: prototype)")
    print("  - add it to the 'Which skill applies where' table in CLAUDE.md")
    print(f"  - check it imports: godot --headless --path {rel} --import")
    return 0


if __name__ == "__main__":
    sys.exit(main())

"""Smoke-test every Godot project in labs/ and studio/.

For each project: import it headless, then run its main scene headless for a few seconds.
Fails if Godot prints an engine error, script error or parse error, or if the project
has no main scene. Warnings are reported but don't fail the run.

  py tools/ci/godot_check.py --godot <path to Godot console exe> [--frames 180] [project ...]

The Godot path can also come from the GODOT environment variable. With no project
arguments, every labs/*/project.godot and studio/*/project.godot is checked.
"""
from __future__ import annotations

import argparse
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ERROR_RE = re.compile(r"^\s*(ERROR:|SCRIPT ERROR:|USER ERROR:|Parse Error:|Failed to load)", re.I)
WARNING_RE = re.compile(r"^\s*(WARNING:|USER WARNING:|SCRIPT WARNING:)", re.I)


def find_projects() -> list[Path]:
    return sorted(p.parent for top in ("labs", "studio") for p in (ROOT / top).glob("*/project.godot"))


def run_godot(godot: str, project: Path, args: list[str], timeout: int) -> tuple[int, list[str]]:
    cmd = [godot, "--headless", "--path", str(project), *args]
    try:
        proc = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8",
                              errors="replace", timeout=timeout)
    except subprocess.TimeoutExpired:
        return -1, [f"ERROR: timed out after {timeout}s: {' '.join(args)}"]
    return proc.returncode, (proc.stdout + proc.stderr).splitlines()


def check(godot: str, project: Path, frames: int) -> tuple[list[str], list[str]]:
    errors: list[str] = []
    warnings: list[str] = []
    text = (project / "project.godot").read_text(encoding="utf-8")
    if "run/main_scene=" not in text:
        return [f"{project.name}: no run/main_scene in project.godot"], []

    for label, args, timeout in (("import", ["--import"], 600),
                                 ("run", ["--quit-after", str(frames)], 300)):
        code, lines = run_godot(godot, project, args, timeout)
        for line in lines:
            if ERROR_RE.match(line):
                errors.append(f"{project.name} [{label}] {line.strip()}")
            elif WARNING_RE.match(line):
                warnings.append(f"{project.name} [{label}] {line.strip()}")
        if code not in (0, None) and not any(e.startswith(f"{project.name} [{label}]") for e in errors):
            errors.append(f"{project.name} [{label}] Godot exited with code {code}")
    return errors, warnings


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--godot", default=os.environ.get("GODOT"), help="Godot executable (console build on Windows)")
    ap.add_argument("--frames", type=int, default=180, help="frames to run each main scene for")
    ap.add_argument("projects", nargs="*", help="project folders (default: all in labs/ and studio/)")
    args = ap.parse_args()
    if not args.godot:
        ap.error("pass --godot or set GODOT")

    projects = [Path(p).resolve() for p in args.projects] or find_projects()
    all_errors: list[str] = []
    for project in projects:
        errors, warnings = check(args.godot, project, args.frames)
        status = "FAIL" if errors else "ok"
        shown = project.relative_to(ROOT).as_posix() if project.is_relative_to(ROOT) else str(project)
        print(f"[{status}] {shown}"
              f" ({len(errors)} errors, {len(warnings)} warnings)", flush=True)
        for line in errors + warnings:
            print(f"    {line}")
        all_errors += errors

    print(f"\n{len(projects)} projects checked, {len(all_errors)} errors")
    return 1 if all_errors else 0


if __name__ == "__main__":
    sys.exit(main())

"""Tests for tools/new_project.py, run against a throwaway copy of the repo root.

Run from the repo root: py -m unittest discover -s tests -v
"""
from __future__ import annotations

import contextlib
import importlib.util
import io
import json
import shutil
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def load_module():
    spec = importlib.util.spec_from_file_location("new_project", ROOT / "tools" / "new_project.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class NewProjectTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = Path(tempfile.mkdtemp())
        (self.tmp / ".vscode").mkdir()
        shutil.copy(ROOT / ".vscode" / "launch.json", self.tmp / ".vscode" / "launch.json")
        self.mod = load_module()
        self.mod.ROOT = self.tmp

    def tearDown(self) -> None:
        shutil.rmtree(self.tmp, ignore_errors=True)

    def run_tool(self, *argv: str) -> int:
        old = sys.argv
        sys.argv = ["new_project.py", *argv]
        try:
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
                return self.mod.main()
        finally:
            sys.argv = old

    def launch_targets(self) -> dict[str, str]:
        data = json.loads((self.tmp / ".vscode" / "launch.json").read_text(encoding="utf-8"))
        return {c["name"]: c["project"] for c in data["configurations"]}

    def test_lab_kinds_go_to_labs_with_flat_layout(self) -> None:
        for kind in ("lab-2d", "lab-3d"):
            with self.subTest(kind=kind):
                name = f"test-{kind}"
                self.assertEqual(self.run_tool(name, "--title", f"T {kind}", "--kind", kind), 0)
                proj = self.tmp / "labs" / name
                for rel in ("project.godot", "icon.svg", "scenes/main.tscn", "scripts/main.gd"):
                    self.assertTrue((proj / rel).is_file(), rel)
                self.assertFalse((proj / "assets").exists())
                self.assertEqual(self.launch_targets()[f"Run T {kind}"], f"${{workspaceFolder}}/labs/{name}")

    def test_studio_kinds_go_to_studio_with_asset_layout(self) -> None:
        for kind in ("studio-2d", "studio-3d"):
            with self.subTest(kind=kind):
                name = f"test-{kind}"
                self.assertEqual(self.run_tool(name, "--title", f"T {kind}", "--kind", kind), 0)
                proj = self.tmp / "studio" / name
                for rel in ("project.godot", "ART_STYLE.md", "assets/asset_manifest.json",
                            "scenes/main.tscn", "scripts/world/main.gd"):
                    self.assertTrue((proj / rel).is_file(), rel)
                self.assertEqual(json.loads((proj / "assets/asset_manifest.json").read_text()), [])

    def test_project_godot_matches_kind(self) -> None:
        self.run_tool("game-3d", "--title", "Game 3D", "--kind", "studio-3d")
        text = (self.tmp / "studio/game-3d/project.godot").read_text(encoding="utf-8")
        self.assertIn('config/features=PackedStringArray("4.7", "Forward Plus")', text)
        self.assertIn('run/main_scene="res://scenes/main.tscn"', text)
        self.run_tool("lab-2", "--title", "Lab 2", "--kind", "lab-2d")
        text = (self.tmp / "labs/lab-2/project.godot").read_text(encoding="utf-8")
        self.assertIn('renderer/rendering_method="gl_compatibility"', text)

    def test_main_script_is_typed_and_documented(self) -> None:
        self.run_tool("rocket-frog", "--title", "Rocket Frog", "--kind", "lab-2d")
        script = (self.tmp / "labs/rocket-frog/scripts/main.gd").read_text(encoding="utf-8")
        self.assertTrue(script.startswith("class_name RocketFrogMain\nextends Node2D\n##"))
        self.assertIn("func _ready() -> void:", script)

    def test_current_scene_entry_stays_last(self) -> None:
        self.run_tool("last-check", "--title", "Last Check", "--kind", "lab-3d")
        names = list(self.launch_targets())
        self.assertEqual(names[-1], "Run current scene")

    def test_rejects_bad_names_and_existing_folders(self) -> None:
        with self.assertRaises(SystemExit):
            self.run_tool("Not_Kebab", "--title", "X", "--kind", "lab-2d")
        self.run_tool("twice", "--title", "Twice", "--kind", "lab-2d")
        with self.assertRaises(SystemExit):
            self.run_tool("twice", "--title", "Twice", "--kind", "lab-2d")


if __name__ == "__main__":
    unittest.main()

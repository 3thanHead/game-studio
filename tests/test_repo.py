"""Repo convention checks: projects, launch configs, skills and data files.

Run from the repo root: py -m unittest discover -s tests -v
"""
from __future__ import annotations

import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
PROJECT_TOPS = ("labs", "studio")


def projects() -> list[Path]:
    return sorted(p.parent for top in PROJECT_TOPS for p in (ROOT / top).glob("*/project.godot"))


class ProjectTests(unittest.TestCase):
    def test_only_labs_and_studio_hold_projects(self) -> None:
        stray = [p.parent.relative_to(ROOT).as_posix() for p in ROOT.glob("*/*/project.godot")
                 if p.parent.parent.name not in PROJECT_TOPS and not p.parent.parent.name.startswith(".")]
        self.assertEqual(stray, [], "projects must live in labs/ or studio/")

    def test_project_settings(self) -> None:
        for proj in projects():
            with self.subTest(project=proj.name):
                self.assertRegex(proj.name, r"^[a-z0-9]+(-[a-z0-9]+)*$", "folder must be kebab-case")
                text = (proj / "project.godot").read_text(encoding="utf-8")
                self.assertIn('"4.7"', text, "config/features must include 4.7")
                self.assertRegex(text, r'config/name="[^"]+"')
                m = re.search(r'run/main_scene="res://([^"]+)"', text)
                self.assertIsNotNone(m, "run/main_scene missing")
                self.assertTrue((proj / m.group(1)).is_file(), f"main scene {m.group(1)} missing")

    def test_no_per_project_repo_config(self) -> None:
        for proj in projects():
            for name in (".gitignore", ".gitattributes", ".editorconfig"):
                with self.subTest(project=proj.name, file=name):
                    self.assertFalse((proj / name).exists(), "root config covers this; remove the copy")

    def test_scripts_have_doc_comment(self) -> None:
        for proj in projects():
            for gd in proj.rglob("*.gd"):
                if ".godot" in gd.parts or "addons" in gd.parts:
                    continue
                with self.subTest(script=gd.relative_to(ROOT).as_posix()):
                    head = gd.read_text(encoding="utf-8").splitlines()[:6]
                    self.assertTrue(any(line.startswith("##") for line in head),
                                    "start the script with a ## doc comment saying what it is for")

    def test_manifests_are_valid(self) -> None:
        for manifest in ROOT.glob("*/*/assets/asset_manifest.json"):
            with self.subTest(manifest=manifest.relative_to(ROOT).as_posix()):
                entries = json.loads(manifest.read_text(encoding="utf-8"))
                self.assertIsInstance(entries, list)
                for e in entries:
                    self.assertIn("path", e)
                    self.assertIn("status", e)
                    self.assertTrue((manifest.parent.parent / e["path"]).exists(),
                                    f"manifest path {e['path']} does not exist")


class LaunchConfigTests(unittest.TestCase):
    def setUp(self) -> None:
        data = json.loads((ROOT / ".vscode" / "launch.json").read_text(encoding="utf-8"))
        self.configs = data["configurations"]

    def test_every_project_has_a_launch_entry(self) -> None:
        targets = {c["project"].replace("${workspaceFolder}/", "") for c in self.configs
                   if c.get("scene") == "main"}
        for proj in projects():
            rel = proj.relative_to(ROOT).as_posix()
            with self.subTest(project=rel):
                self.assertIn(rel, targets, f'add a "Run <Title>" entry for {rel} to .vscode/launch.json')

    def test_launch_entries_point_at_projects(self) -> None:
        for c in self.configs:
            rel = c["project"].replace("${workspaceFolder}/", "")
            with self.subTest(entry=c["name"]):
                self.assertTrue((ROOT / rel / "project.godot").is_file(), f"{rel} is not a Godot project")
                self.assertTrue(c["name"].startswith("Run "), 'launch entries are named "Run <Title>"')


class SkillTests(unittest.TestCase):
    def test_skill_frontmatter(self) -> None:
        for skill in sorted((ROOT / ".claude" / "skills").glob("*/SKILL.md")):
            with self.subTest(skill=skill.parent.name):
                text = skill.read_text(encoding="utf-8")
                m = re.match(r"---\nname: (.+)\ndescription: (.+)\n---\n", text)
                self.assertIsNotNone(m, "SKILL.md needs name + description frontmatter")
                self.assertEqual(m.group(1).strip(), skill.parent.name, "name must match the folder")

    def test_skill_json_files_parse(self) -> None:
        for path in sorted((ROOT / ".claude" / "skills").rglob("*.json")):
            with self.subTest(file=path.relative_to(ROOT).as_posix()):
                json.loads(path.read_text(encoding="utf-8"))

    def test_skill_links_resolve(self) -> None:
        link = re.compile(r"\]\(([^)#\s]+)\)")
        for md in sorted((ROOT / ".claude" / "skills").rglob("*.md")):
            for target in link.findall(md.read_text(encoding="utf-8")):
                if target.startswith("http"):
                    continue
                with self.subTest(file=md.relative_to(ROOT).as_posix(), link=target):
                    self.assertTrue((md.parent / target).exists(), "broken relative link")

    def test_dimension_skills_link_their_topics(self) -> None:
        """2D/ and 3D/ each have a rigging.md, and every topic file is linked from SKILL.md."""
        skills = ROOT / ".claude" / "skills"
        for dim in ("2D", "3D"):
            folder = skills / dim
            self.assertIn(dim, [p.name for p in skills.iterdir()], "dimension skills are named 2D and 3D")
            self.assertTrue((folder / "rigging.md").is_file(), f"{dim}/rigging.md is missing")
            text = (folder / "SKILL.md").read_text(encoding="utf-8")
            for topic in sorted(folder.glob("*.md")):
                if topic.name == "SKILL.md":
                    continue
                with self.subTest(skill=dim, topic=topic.name):
                    self.assertIn(f"]({topic.name})", text, "SKILL.md must link to its topic files")


if __name__ == "__main__":
    unittest.main()

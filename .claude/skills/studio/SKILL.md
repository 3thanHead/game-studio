---
name: studio
description: The intent behind studio projects - games in the repo's studio/ folder that are meant to ship, where work is predictable, traceable and approved. Use when starting or working on a studio game, or when promoting a lab into one. Technical standards and pipelines live in the 2D and 3D skills.
---

# Studio

Studio is where games are made to ship. Each lives in `studio/<name>/`. Labs answer "what if?";
studio answers "is this good enough to put in front of players?"

What that means here:
- **Traceable.** Every asset can say where it came from, what made it, and whether it's
  approved (the asset manifest in the root `CLAUDE.md`).
- **Approved.** Generated art never reaches a scene without the user's explicit OK.
- **Structured.** Scenes over code-built levels, feature folders (`scenes/<feature>/`,
  `scripts/<feature>/`), one responsibility per script, signals instead of reaching across the
  scene tree, an `ART_STYLE.md` that keeps the look consistent.
- **Finished means finished.** It runs, there are no new warnings, the manifest is current.

Start one with `py tools/new_project.py <name> --title "<Name>" --kind studio-2d` (or `studio-3d`),
or promote a lab with `git mv labs/<name> studio/<name>` and bring it up to these rules.

How to build it is in `2D` or `3D`.

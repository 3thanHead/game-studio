# How skills work

A *skill* is a folder in `.claude/skills/` with a `SKILL.md` file: a short frontmatter
(`name`, `description`) followed by instructions. Next to it sit the scripts, ComfyUI workflows
and templates those instructions use; the skill calls that folder `SKILL_DIR`.

- **Discovery:** Claude Code picks up every skill in `.claude/skills/` when it runs from the repo
  root or any folder below it. Only the `description` is always in context; the full
  instructions load when the skill is used.
- **Triggering:** describe the task ("make an animated goblin character", "let's make a fun demo")
  and Claude loads the skill whose description matches, or call it directly with `/<name>`
  (e.g. `/rigged-characters`).
- **Layering:** instructions stack from general to specific, and the more specific wins:
  1. `CLAUDE.md` (root): repo structure, shared rules, tool locations, git.
  2. The skill: how to do one kind of work (house rules + pipeline commands).
  3. The project's `CLAUDE.md` and `ART_STYLE.md`: decisions, deviations and the style suffix
     for that one project.
- **Learning:** skills record what was tested and how models actually behave ("Known model
  habits", dated). When a pipeline decision changes, the skill is updated so the next project
  starts from it.
- **Versioned with the repo:** skills are committed like code, so everyone who clones the repo
  gets them. Per-machine settings (`.claude/settings.local.json`) and `__pycache__/` are ignored.

## The three skills

### [studio-assets](../.claude/skills/studio-assets/SKILL.md): the base for all non-family work
- Project layout: `assets/_incoming/` for raw output, `assets/<type>/<category>/` for approved
  files, `scenes/<feature>/`, `scripts/<feature>/`, `ART_STYLE.md`.
- Traceability: every approved asset has an `asset_manifest.json` entry with source, prompt,
  seed, workflow, cleanup and status (`approved`, `pending_review`, `placeholder`). Nothing is
  promoted without the user's explicit approval.
- Image generation: `tools/comfy_image.py` against a local ComfyUI server (SDXL + pixel-art
  LoRA workflow), `tools/sprite_cleanup.py` for background removal, pixel snapping and palette
  reduction, with Ollama as a fallback.
- FLUX Kontext notes (magenta key, mirroring, what it ignores) shared with `rigged-characters`.

### [rigged-characters](../.claude/skills/rigged-characters/SKILL.md): the default for animated 2D characters
- The art is drawn once and the motion comes from a skeleton, so the character looks identical
  in every frame and characters on the same rig share animations.
- `tools/rig.py concept` (FLUX) → `rig.py parts` (Kontext cuts out head, arm, leg, foot, tail,
  weapon) → `rig.py build` (mattes, finds joints, writes a Skeleton2D scene, an AnimationLibrary
  and a preview contact sheet).
- Any art style: presets in `styles.json` (storybook, anime cel, watercolor, flat vector, ...)
  or a custom one. Reusable rigs and animations in `templates/rigs/<rig>/`. Walk and run are
  generated with IK by `tools/gait.py`, so the feet stay planted.
- Not used by a current project (its test bench, rig-lab, was removed 2026-11-15). dino-cartoon followed the same concept → parts flow, but cut the parts
  by hand and rigged them in Rigby2D because Kontext failed on that concept.

### [family-demo](../.claude/skills/family-demo/SKILL.md): quick games made by a parent and child together
- A 2–5 minute demo made of 3–6 "beats", each showing one mechanic or physics idea, with a
  celebration at the end.
- No asset files: art is drawn in code (`_draw()` in 2D, primitive meshes in 3D), and
  `main.gd` builds the level.
- Kid-tweakable code: named tuning constants at the top of every script ("Bigger = higher
  jumps. Try 900!"), short scripts, and an explanation of each physics idea as it's built.

## Which skill to use

| You want to... | Skill |
|---|---|
| make a quick fun game with your kid | `family-demo` |
| make an animated 2D character (any style) | `rigged-characters` |
| make a sprite, texture, icon, UI element or concept art | `studio-assets` |
| start or tidy up a professional project, or organize assets | `studio-assets` |
| make a 3D model | Blender MCP, following the `studio-assets` house rules |

## Which project uses which skill

| Project | Skill(s) |
|---|---|
| pips-platformer, pips-3d-adventure, plunger-chicken, plunger-chicken-3d | `family-demo` |
| dino-cartoon | `studio-assets` + its own [CLAUDE.md](../games/dino-cartoon/CLAUDE.md) (Rigby2D) |
| dino-walk | `studio-assets` house rules + Blender MCP |

## Adding a skill

See [.claude/skills/README.md](../.claude/skills/README.md).

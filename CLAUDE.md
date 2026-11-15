# Game Studio monorepo

Godot 4.7 games and prototypes, plus the Claude Code skills and art pipelines that build them.
Human-facing overview: `README.md`; more in `docs/` (`skills.md`, `pipelines.md`).
Skill authoring guide: `.claude/skills/README.md`.

## Structure

- `games/<name>/`: every Godot 4.7 project, games and experiments alike, one self-contained
  project per folder with its own `project.godot`; run with `godot --path games/<name>`.
  Projects never share `res://` paths or scripts; copy code between projects when needed.
- Project conventions: folder name in kebab-case (`plunger-chicken-3d`), `config/name` in
  `project.godot` is the display title, the launch entry is `"Run <Title>"`. Whether a project
  is a game or an experiment is recorded in the Status column of the README projects table
  (`playable`, `prototype`, `experiment`, `archived`), not by folder.
- `tools/`: repo-level scripts (`new_project.py`). Project-specific pipeline scripts stay in
  that project's own `tools/` (e.g. `games/dino-cartoon/tools/`).
- `.gitignore`, `.gitattributes` and `.editorconfig` exist only at the root; don't add
  per-project copies (a nested `.editorconfig` with `root = true` cuts off the root rules).
- Inside a project: family demos use flat `scenes/` + `scripts/`; studio projects use
  `scenes/<feature>/`, `scripts/<feature>/`, `assets/<type>/<category>/` (studio-assets layout).
- `.claude/skills/<name>/SKILL.md`: shared skills (below). Their tools, workflows and templates
  live next to the SKILL.md; skills refer to that folder as `SKILL_DIR`.
- A project's own `CLAUDE.md` (currently only `games/dino-cartoon/`) documents its pipeline and
  decisions. Read it before working there and update it when a decision changes.
- `ART_STYLE.md` in a project holds the style suffix that is appended to every image prompt.
- `assets/asset_manifest.json` in a project records where every approved asset came from.

## Which skill applies where

Load the skill before working on a project of that kind. Instructions layer: this file →
skill → project `CLAUDE.md`; the more specific one wins.

| Project | Kind | Skill(s) | Pipeline |
|---|---|---|---|
| `games/pips-platformer` | family demo, 2D | `family-demo` | art drawn in code (`_draw()`), level built in `main.gd` |
| `games/pips-3d-adventure` | family demo, 3D | `family-demo` | primitive meshes + `StandardMaterial3D` |
| `games/plunger-chicken` | family demo, 2D | `family-demo` | art drawn in code |
| `games/plunger-chicken-3d` | family demo, 3D | `family-demo` | primitive meshes |
| `games/dino-cartoon` | 2D rigged character | `studio-assets` + its `CLAUDE.md` | concept → hand-cut parts → Rigby2D rig (`tools/build_rig.mjs`) |
| `games/dino-walk` | 3D walk demo | `studio-assets` (house rules) | Blender via Blender MCP → `.glb` |

- **family-demo**: kid-friendly 2–5 minute demos in "beats". No asset files, tuning constants
  at the top of each script, scripts under ~150 lines. Its rules override studio-assets
  (e.g. levels may be built in code).
- **studio-assets**: professional house rules (layout, `_incoming/`, manifest, explicit
  approval) and ComfyUI image generation. Applies to every non-family project.
- **rigged-characters**: the default way to make any new animated 2D character (not sprite
  sheets). Builds on studio-assets' rules and ComfyUI setup.
- New animated 2D character → `rigged-characters`. New 2D art (sprite/texture/icon/UI) →
  `studio-assets`. New "fun demo with my son" → `family-demo`.

## Rules for every project

- Godot 4.7, typed GDScript (`var speed := 200.0`, `func _ready() -> void:`), `class_name`
  plus a `##` doc comment at the top of each script saying what it is for.
- Scenes never reference `assets/_incoming/`. Approved assets get a manifest entry
  (`source`, prompt/seed/workflow, `status`). Never mark art `approved`, or promote it out of
  `_incoming/`, without the user's explicit OK; new generated art starts as `pending_review`.
- Read every generated image yourself before showing the user the best ones.
- Don't generate art that copies existing franchises, characters or logos.
- Done means: the project runs (`godot --headless --path <project> --import` at minimum), no new
  warnings, manifest up to date.

## External tools on this machine

- Godot 4.7.2 (mono): path in `.vscode/settings.json`.
- ComfyUI: `C:\Users\ethan\ComfyUI`, server http://127.0.0.1:8188. Check with
  `curl -s -m 3 http://127.0.0.1:8188/system_stats`; start in the background with
  `.claude/skills/studio-assets/tools/start_comfyui.ps1`. Models: SDXL + pixel-art LoRA, FLUX, FLUX Kontext.
- Python tools run with `py`; dino-cartoon's Node tools run with `node`.
- Rigby2D: `C:\Users\ethan\tools\rigby2d` (hard-coded in `games/dino-cartoon/tools/*.mjs`).
  Its MCP server (`rigby2d`) has this repo as root, so `.rigby` paths are relative to it
  (e.g. `games/dino-cartoon/rigs/dinosaur.rigby`). Its tools load only in a fresh session.
- Blender MCP server: used for 3D models (dino-walk). Keep the `.blend` in `assets/source/`
  (has a `.gdignore`) and export `.glb` to `assets/models/`.

## New project checklist

1. `py tools/new_project.py <kebab-name> --title "Name" --kind family-2d|family-3d|studio-2d|studio-3d`
   creates the project with the matching skill's layout and adds its `"Run <Name>"` entry to
   `.vscode/launch.json`.
2. Check it imports: `godot --headless --path <project> --import`.
3. Add the project to the layout and projects table in `README.md`, and to the table above.
4. If it has a non-trivial pipeline, give it its own `CLAUDE.md`.

## Git

- Work on `develop` (or a feature branch off it); `main` is the stable branch. Commit only when
  asked. (The repo currently has no commits and only `main`; create `develop` after the first commit.)
- Never commit `assets/_incoming/`, `rigs/_review/` or `.godot/` (all gitignored).
- Binaries (images, models, audio, `.rigby`, `.psd`, `.dll`, fonts) go through Git LFS
  (`.gitattributes`). Line endings are LF except `.ps1`/`.bat`.
- `.claude/settings.local.json` is per-machine and not committed.

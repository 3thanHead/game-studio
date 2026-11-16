# Game Studio monorepo

Godot 4.7 projects plus the Claude Code skills and art pipelines that build them, split into two
concepts that show up both as folders and as skills:

| Concept | Folder | Skill | What it is |
|---|---|---|---|
| **Labs** | `labs/<name>/` | `labs` | free experiments with the medium: mechanics, feel, rendering, pipelines, quick demos |
| **Studio** | `studio/<name>/` | `studio` | games meant to ship: traceable assets, approvals, clean structure |

Human-facing overview: `README.md`; more in `docs/` (`skills.md`, `pipelines.md`).
Skill authoring guide: `.claude/skills/README.md`.

## Structure

- Every project is a self-contained Godot 4.7 project with its own `project.godot`, in either
  `labs/` or `studio/`; run with `godot --path labs/<name>`. Projects never share `res://` paths
  or scripts; copy code between projects when needed.
- Everything so far is a lab; `studio/` is empty. A lab that grows into a real game moves with
  `git mv labs/<name> studio/<name>` and is brought up to the studio intent.
- Project conventions: folder name in kebab-case (`plunger-chicken-3d`), `config/name` in
  `project.godot` is the display title, the launch entry is `"Run <Title>"`.
- `tools/`: repo-level scripts (`new_project.py`). Project-specific pipeline scripts stay in
  that project's own `tools/` (e.g. `labs/dino-cartoon/tools/`).
- `.gitignore`, `.gitattributes` and `.editorconfig` exist only at the root; don't add
  per-project copies (a nested `.editorconfig` with `root = true` cuts off the root rules).
- Inside a project: quick labs use flat `scenes/` + `scripts/` with art drawn in code; studio
  games and pipeline labs use `scenes/<feature>/`, `scripts/<feature>/`,
  `assets/<type>/<category>/` + `asset_manifest.json` + `ART_STYLE.md` (studio layout).
- `.claude/skills/<name>/SKILL.md`: shared skills (below). Their tools, workflows and templates
  live next to the SKILL.md; skills refer to that folder as `SKILL_DIR`.
- A project's own `CLAUDE.md` (currently only `labs/dino-cartoon/`) documents its pipeline and
  decisions. Read it before working there and update it when a decision changes.

## Skills

Load the skill before working on a project of that kind. Instructions layer: this file →
skill → project `CLAUDE.md`; the more specific one wins.

- **labs** / **studio**: short statements of intent only. Labs: free experiments with the
  medium, one question each, any subject or tone (family mode optional). Studio: games meant to
  ship, traceable, approved and structured.
- **2D** / **3D**: the technical standards and pipelines for each dimension, distilled from
  the labs: project and renderer settings, scene structure, movement with animation synced to
  ground speed, cameras, quick code-drawn/primitive art.
  - `2D`: ComfyUI image generation (`tools/`, `workflows/`, `styles.json`,
    `image-generation.md`) and animated characters as cut-out rigs built with the **Rigby2D MCP
    server** (`rigging.md`: concept → parts → AutoRig → generated gait → `RigbySkeleton2D`).
  - `3D`: models and animated characters built, rigged and animated with the **Blender MCP
    server** → glTF (`rigging.md`); lighting/environment, body +
    brain controllers, navigation, MultiMesh scenery and shaders.
  - A craft that exists in both dimensions (like rigging) gets a same-named file in each skill
    (`2D/rigging.md`, `3D/rigging.md`), linked from its `SKILL.md`, with the shared principles
    kept in step.

The skills combine on two axes: **labs or studio** (how rigorous) × **2D or 3D** (how it's
built). A new 2D experiment loads `labs` + `2D`; a 3D game meant to ship loads `studio` + `3D`.

| Project | Question it explores | Skill(s) | Pipeline |
|---|---|---|---|
| `labs/pips-platformer` | 2D platformer in beats (family mode) | `labs` + `2D` | art drawn in code (`_draw()`), level built in `main.gd` |
| `labs/pips-3d-adventure` | 3D platformer in beats (family mode) | `labs` + `3D` | primitive meshes + `StandardMaterial3D` |
| `labs/plunger-chicken` | plunger-grapple mechanic, 2D (family mode) | `labs` + `2D` | art drawn in code |
| `labs/plunger-chicken-3d` | the same mechanic in 3D (family mode) | `labs` + `3D` | primitive meshes |
| `labs/dino-walk` | 3D creature locomotion; the walk quality bar | `labs` + `3D` | Blender via Blender MCP → `.glb` |
| `labs/dino-cartoon` | can a 2D rig walk as well as the 3D one? | `labs` + `2D` + its `CLAUDE.md` | concept → hand-cut parts → Rigby2D rig (`tools/build_rig.mjs`) |

## Rules for every project

- Godot 4.7, typed GDScript (`var speed := 200.0`, `func _ready() -> void:`), `class_name`
  plus a `##` doc comment at the top of each script saying what it is for.
- Assets (any project that has an `assets/` folder): raw generator output goes to
  `assets/_incoming/` and scenes never reference it; approved files go to
  `assets/<type>/<category>/` with snake_case names; `assets/concept/` holds references.
  Never mark art `approved`, or promote it out of `_incoming/`, without the user's explicit OK;
  new generated art starts as `pending_review`, placeholders as `placeholder`.
- Every promoted asset gets an entry in `assets/asset_manifest.json`:
  ```json
  {"path": "assets/sprites/enemies/enemy_slime_idle_01.png", "source": "comfyui",
   "workflow": "sprite_sdxl_pixel.json", "prompt": "...", "seed": 1234,
   "cleanup": "--remove-bg --pixel 8", "created": "2026-11-07", "status": "approved", "notes": ""}
  ```
  `source` is `comfyui`, `ollama`, `hand-made`, `purchased` (add `license`) or `placeholder`;
  3D models add `tool`, `source_file`, `rig`, `animations`, `export`. Commit an asset together
  with its manifest entry.
- Read every generated image yourself before showing the user the best ones.
- Don't generate art that copies existing franchises, characters or logos.
- Done means: the project runs (`godot --headless --path <project> --import` at minimum), no new
  warnings, manifest up to date (if it has one), and the CI checks pass locally:
  `py -m unittest discover -s tests` and `py tools/ci/godot_check.py --godot <console exe> <project>`.
  CI (`.github/workflows/ci.yml`) runs both on every push and PR; `claude-review.yml` has
  Claude review each PR for intent, bugs and risks (Blocker/High/Medium/Low; inline comments at
  every occurrence of a Medium-or-worse finding, Low only in the summary). When you add a repo convention, add a test for it in `tests/`.

## External tools on this machine

- Godot 4.7.2 (mono): path in `.vscode/settings.json`.
- ComfyUI: `C:\Users\ethan\ComfyUI`, server http://127.0.0.1:8188. Check with
  `curl -s -m 3 http://127.0.0.1:8188/system_stats`; start in the background with
  `.claude/skills/2D/tools/start_comfyui.ps1` (full process: `.claude/skills/2D/image-generation.md`). Models: SDXL + pixel-art LoRA, FLUX, FLUX Kontext.
- Python tools run with `py`; dino-cartoon's Node tools run with `node`.
- Rigby2D: `C:\Users\ethan\tools\rigby2d` (hard-coded in `labs/dino-cartoon/tools/*.mjs`).
  Its MCP server (`rigby2d`) has this repo as root, so `.rigby` paths are relative to it
  (e.g. `labs/dino-cartoon/rigs/dinosaur.rigby`). Its tools load only in a fresh session.
- Blender MCP server: used for 3D models (dino-walk). Keep the `.blend` in `assets/source/`
  (has a `.gdignore`) and export `.glb` to `assets/models/`.
- Git pushes over SSH use Windows OpenSSH (`core.sshCommand`) with the key in its ssh-agent.

## New project checklist

1. `py tools/new_project.py <kebab-name> --title "Name" --kind lab-2d|lab-3d|studio-2d|studio-3d`
   creates `labs/<name>/` (lab kinds) or `studio/<name>/` (studio kinds) with the matching
   skill's layout and adds its `"Run <Name>"` entry to `.vscode/launch.json`.
2. Check it imports: `godot --headless --path <project> --import`.
3. Add the project to the layout and projects table in `README.md`, and to the table above.
4. If it has a non-trivial pipeline, give it its own `CLAUDE.md`.

## Git

- Work on `develop` (or a feature branch off it); `main` is the stable, default branch and
  `develop` merges into it when things are stable. Commit only when asked.
- Never commit `assets/_incoming/`, `rigs/_review/` or `.godot/` (all gitignored).
- Binaries (images, models, audio, `.rigby`, `.psd`, `.dll`, fonts) go through Git LFS
  (`.gitattributes`). Line endings are LF except `.ps1`/`.bat`.
- `.claude/settings.local.json` is per-machine and not committed.

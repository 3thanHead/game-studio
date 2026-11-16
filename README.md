# Game Studio

A monorepo of Godot 4.7 projects, plus the Claude Code skills and pipelines used to build them:
AI concept art (ComfyUI with SDXL, FLUX and FLUX Kontext), 2D cut-out characters rigged through
the Rigby2D MCP server, and 3D characters made in Blender through its MCP server.

## Studio and labs

The repo is split into two concepts, and each one has a folder and a matching skill:

| | Folder | Skill | For |
|---|---|---|---|
| **Labs** | `labs/` | `labs` | free experiments with the medium: a mechanic, a feel, a shader, a pipeline, a quick demo. Fast, playful, unpolished. |
| **Studio** | `studio/` | `studio` | games meant to ship: traceable assets, explicit approvals, clean project structure. |

Everything so far is a lab. A lab that grows into a real game moves to `studio/`
(`git mv labs/<name> studio/<name>`) and is brought up to the studio intent.

## Layout

```
labs/                   experiments and demos, one Godot project per folder
  dino-cartoon/           2D cartoon sauropod: Rigby2D rig, procedural walk, parallax meadow
  dino-walk/              3D dinosaur walk (Blender-made model, the walk quality bar)
  pips-platformer/        2D platformer built in beats
  pips-3d-adventure/      3D platformer built in beats
  plunger-chicken/        plunger-grapple mechanic in 2D
  plunger-chicken-3d/     the same mechanic in 3D
studio/                 games meant to ship (empty for now)
tools/                  repo-level scripts (ci/godot_check.py: headless smoke test)
  new_project.py          scaffolds a lab or studio project and registers its launch config
tests/                  unittest checks of repo conventions and the scaffold
.github/workflows/      CI (tests + Godot smoke test) and the Claude PR review
docs/                   repo-wide docs
  skills.md               how skills work and which project uses which
  pipelines.md            art/animation pipelines and toolchain
.claude/skills/         Claude Code skills shared by every project
  labs/                   intent: free experiments with the medium (optional family mode)
  studio/                 intent: games meant to ship, traceable and approved
  2D/                     2D standards, ComfyUI art tools, characters via the Rigby2D MCP
  3D/                     3D standards, models and characters via the Blender MCP
.vscode/                launch configs (one "Run <Project>" entry per project) + Godot path
CLAUDE.md               instructions Claude Code reads in every session
```

Each project is opened in Godot on its own (`project.godot` lives in its folder), and projects
don't share `res://` paths. Folder names are kebab-case, `config/name` in `project.godot` is
the display title, and the VS Code launch entry is "Run <Title>". Repo-wide config
(`.gitignore`, `.gitattributes`, `.editorconfig`) lives only at the root. A project's own
`CLAUDE.md` (where present) documents its pipeline.

Inside a project, quick labs use a flat `scenes/` + `scripts/` layout with art drawn in code.
Studio games, and labs that test an art pipeline, use the studio layout:
`assets/<type>/<category>/` plus `asset_manifest.json`, `scenes/<feature>/`,
`scripts/<feature>/`, `ART_STYLE.md`, and project-specific pipeline scripts in `tools/`.

## Projects

| Project | What it explores | Renderer | Made with |
|---|---|---|---|
| [pips-platformer](labs/pips-platformer/) | a 2D platformer built in beats (made with my son) | Compatibility | `labs` + `2D`, art drawn in code |
| [pips-3d-adventure](labs/pips-3d-adventure/) | the same idea in 3D (made with my son) | Forward+ | `labs` + `3D`, primitive meshes |
| [plunger-chicken](labs/plunger-chicken/) | a plunger-grapple mechanic in 2D (made with my son) | Compatibility | `labs` + `2D`, art drawn in code |
| [plunger-chicken-3d](labs/plunger-chicken-3d/) | the plunger grapple in 3D (made with my son) | Compatibility | `labs` + `3D`, primitive meshes |
| [dino-walk](labs/dino-walk/) | 3D creature locomotion: a sauropod you steer or that wanders | Forward+ | `labs` + `3D`, Blender MCP model |
| [dino-cartoon](labs/dino-cartoon/) | can a 2D cut-out rig walk as well as the 3D one? | Forward+ | `labs` + `2D`, Rigby2D rig ([CLAUDE.md](labs/dino-cartoon/CLAUDE.md)) |

Controls in brief: the four beat demos show their controls on screen. dino-walk: WASD/arrows to
steer relative to the camera, Shift to hurry, Tab toggles autopilot, drag the mouse to orbit,
scroll to zoom. dino-cartoon: A/D or arrows, Shift to hurry (`-- --autopilot` plays a scripted demo).

## Running

- **VS Code:** install the *godot-tools* extension, then pick a "Run <Project>" configuration in
  Run and Debug. The Godot executable path is set in `.vscode/settings.json`.
- **Command line:** `godot --path labs/<name>` (or `studio/<name>`). For a quick headless check
  that a project imports cleanly: `godot --headless --path labs/<name> --import`.

## Skills

Claude Code builds these projects using the skills in `.claude/skills/`. Each skill is a
`SKILL.md` with instructions plus the scripts, workflows and reference files it uses. Claude loads a
skill when a task matches its description, or you can call one with `/<name>`. Instructions
layer from the root `CLAUDE.md` to the skill to the project's own `CLAUDE.md`, and the most
specific wins.

| Skill | What it holds | Projects |
|---|---|---|
| `labs` | intent only: free experiments with the medium, one question each (optional family mode) | every lab |
| `studio` | intent only: games meant to ship, traceable, approved and structured | studio games |
| `2D` | 2D standards; ComfyUI art (sprites, textures, concepts); animated characters with the Rigby2D MCP server (`rigging.md`); code-drawn art | pips-platformer, plunger-chicken, dino-cartoon |
| `3D` | 3D standards; models and animated characters with the Blender MCP server (`rigging.md`); lighting, controllers, navigation, scenery, shaders | pips-3d-adventure, plunger-chicken-3d, dino-walk |

Every project uses one skill from each axis: `labs` or `studio` says why (the intent), and `2D`
or `3D` says how (standards and pipelines). A 2D experiment uses `labs` + `2D`; a 3D game meant
to ship uses `studio` + `3D`.

Details: [docs/skills.md](docs/skills.md). Pipelines and toolchain:
[docs/pipelines.md](docs/pipelines.md). Adding a skill: [.claude/skills/README.md](.claude/skills/README.md).

## Adding a project

```
py tools/new_project.py <kebab-name> --title "Display Name" --kind lab-2d|lab-3d|studio-2d|studio-3d
```

Lab kinds create `labs/<name>/` with the flat labs layout; studio kinds create
`studio/<name>/` with the studio layout. Both get a main scene and script and a "Run <Title>"
entry in `.vscode/launch.json`. Then, by hand: add the project to the layout and the projects
table above, to the table in `CLAUDE.md`, and give it its own `CLAUDE.md` if it has a
non-trivial pipeline.

## Tests and CI

GitHub Actions runs on every push to `main`/`develop` and on every pull request:

| Workflow | Job | What it checks |
|---|---|---|
| `ci.yml` | Repo tests (Ubuntu) | Python tools compile; `tests/` (unittest): every project is kebab-case with a 4.7 `project.godot`, an existing main scene and a launch entry; no per-project git/editor config; every script starts with a `##` doc comment; manifests and skill JSON parse; skill frontmatter and links are valid; `tools/new_project.py` scaffolds every kind correctly |
| `ci.yml` | Godot smoke test (Windows) | Downloads Godot 4.7.2, then imports and runs every project in `labs/` and `studio/` headless and fails on any engine or script error (Windows because the Rigby2D GDExtension only ships a Windows build) |
| `claude-review.yml` | Claude review | Claude Code reviews each non-draft PR for intent (does it do what it says and fit the repo?), bugs and risks; it investigates each suspected issue (callers, references, git history) before reporting it, rates findings Blocker / High / Medium / Low, posts an inline comment with issue and suggested solution at every place a Medium-or-worse finding occurs, and lists everything (Low only here) in one summary comment, using your Claude subscription |

Run the same checks locally:

```
py -m unittest discover -s tests -v
py tools/ci/godot_check.py --godot "<path to Godot console exe>"   # optional: list project folders
```

Claude review setup (once): install the Claude GitHub App on the repo
(https://github.com/apps/claude), run `claude setup-token` (Pro/Max), and store the token with
`gh secret set CLAUDE_CODE_OAUTH_TOKEN`. Until the secret exists, the review job skips itself.

## Branches

- `main`: stable, default branch.
- `develop`: integration branch; feature branches start from and merge back into `develop`,
  and `develop` merges into `main` when things are stable.

## Git conventions

- Raw generator output (`assets/_incoming/`), review renders (`rigs/_review/`) and Godot's
  `.godot/` cache are not committed.
- Binary assets (images, models, audio, rig files, PSDs, fonts, native libraries) are stored with
  Git LFS (see `.gitattributes`). Run `git lfs install` once per machine before cloning.
- Text files use LF line endings (`.editorconfig`); GDScript is tab-indented.

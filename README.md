# Game Studio

A monorepo of Godot 4.7 games and prototypes, plus the Claude Code skills and pipelines used to
build them: AI concept art (ComfyUI with SDXL, FLUX and FLUX Kontext), 2D cut-out rigging
(Godot Skeleton2D and Rigby2D), and 3D characters made in Blender through its MCP server.

## Layout

```
games/                  every Godot project (games and experiments), one per folder
  dino-cartoon/           2D cartoon sauropod: Rigby2D rig, procedural walk, parallax meadow
  dino-walk/              3D dinosaur walk (Blender-made model, the walk quality bar)
  pips-platformer/        family demo: 2D platformer
  pips-3d-adventure/      family demo: 3D adventure
  plunger-chicken/        family demo: 2D plunger-hook game
  plunger-chicken-3d/     family demo: 3D version
tools/                  repo-level scripts
  new_project.py          scaffolds a project and registers its launch config
docs/                   repo-wide docs
  skills.md               how skills work and which project uses which
  pipelines.md            art/animation pipelines and toolchain
.claude/skills/         Claude Code skills shared by every project
  studio-assets/          house rules, asset manifest, ComfyUI sprite/texture generation
  rigged-characters/      ComfyUI concept + body parts -> Godot Skeleton2D rigs
  family-demo/            short kid-friendly demo games built in "beats"
.vscode/                launch configs (one "Run <Project>" entry per project) + Godot path
CLAUDE.md               instructions Claude Code reads in every session
```

Each project is opened in Godot on its own (`project.godot` lives in its folder), and projects
don't share `res://` paths. Folder names are kebab-case, `config/name` in `project.godot` is
the display title, and the VS Code launch entry is "Run <Title>". Experiments sit next to the
games; the Status column below says which is which. Repo-wide config (`.gitignore`, `.gitattributes`, `.editorconfig`)
lives only at the root. A project's own `CLAUDE.md` (where present) documents its pipeline.

Inside a project, family demos use a flat `scenes/` + `scripts/` layout with art drawn in code.
Studio projects follow the `studio-assets` layout: `assets/<type>/<category>/` plus
`asset_manifest.json`, `scenes/<feature>/`, `scripts/<feature>/`, `ART_STYLE.md`, and
project-specific pipeline scripts in `tools/`.

## Projects

| Project | What it is | Renderer | Made with | Status |
|---|---|---|---|---|
| [pips-platformer](games/pips-platformer/) | 2D platformer family demo | Compatibility | `family-demo`, art drawn in code | playable |
| [pips-3d-adventure](games/pips-3d-adventure/) | 3D adventure family demo | Forward+ | `family-demo`, primitive meshes | playable |
| [plunger-chicken](games/plunger-chicken/) | 2D plunger-grapple family demo | Compatibility | `family-demo`, art drawn in code | playable |
| [plunger-chicken-3d](games/plunger-chicken-3d/) | 3D version of Plunger Chicken | Compatibility | `family-demo`, primitive meshes | playable |
| [dino-walk](games/dino-walk/) | 3D sauropod walking a meadow; you steer or it wanders | Forward+ | Blender MCP model, `studio-assets` rules | prototype (model `pending_review`) |
| [dino-cartoon](games/dino-cartoon/) | 2D cartoon sauropod with a hand-tuned procedural walk | Forward+ | ComfyUI concept, Rigby2D rig ([CLAUDE.md](games/dino-cartoon/CLAUDE.md)) | prototype (parts `pending_review`) |

Status values: **playable** (finished enough to hand to someone), **prototype** (in progress
towards a game), **experiment** (a tooling or pipeline test, not meant to become a game),
**archived** (kept for reference, not maintained).

Controls in brief: family demos show their controls on screen. dino-walk: WASD/arrows to steer
relative to the camera, Shift to hurry, Tab toggles autopilot, drag the mouse to orbit, scroll to
zoom. dino-cartoon: A/D or arrows, Shift to hurry (`-- --autopilot` plays a scripted demo).

## Running

- **VS Code:** install the *godot-tools* extension, then pick a "Run <Project>" configuration in
  Run and Debug. The Godot executable path is set in `.vscode/settings.json`.
- **Command line:** `godot --path games/<name>`. For a quick headless check
  that a project imports cleanly: `godot --headless --path games/<name> --import`.

## Skills

Claude Code builds these projects using the skills in `.claude/skills/`. Each skill is a
`SKILL.md` with instructions plus the scripts, workflows and templates it uses. Claude loads a
skill when a task matches its description, or you can call one with `/<name>`. Instructions
layer from the root `CLAUDE.md` to the skill to the project's own `CLAUDE.md`, and the most
specific wins.

| Skill | Use it for | Projects |
|---|---|---|
| `family-demo` | quick kid-friendly demos built in beats, art drawn in code | the four family demos |
| `rigged-characters` | animated 2D characters in any style as Skeleton2D rigs | none yet (use it for the next 2D character) |
| `studio-assets` | professional house rules, asset manifest, ComfyUI sprites/textures | dino-cartoon, dino-walk |

Details: [docs/skills.md](docs/skills.md). Pipelines and toolchain:
[docs/pipelines.md](docs/pipelines.md). Adding a skill: [.claude/skills/README.md](.claude/skills/README.md).

## Adding a project

```
py tools/new_project.py <kebab-name> --title "Display Name" --kind family-2d|family-3d|studio-2d|studio-3d
```

This creates `games/<name>/` with the matching skill's layout, a main scene
and script, and adds a "Run <Title>" entry to `.vscode/launch.json`. Then, by hand: add the
project to the layout and the projects table above, to the skill table in `CLAUDE.md`, and give
it its own `CLAUDE.md` if it has a non-trivial pipeline.

## Branches

- `main`: stable, playable state of every project.
- `develop`: integration branch; feature branches start from and merge back into `develop`,
  and `develop` merges into `main` when things are stable.

## Git conventions

- Raw generator output (`assets/_incoming/`), review renders (`rigs/_review/`) and Godot's
  `.godot/` cache are not committed.
- Binary assets (images, models, audio, rig files, PSDs, fonts, native libraries) are stored with
  Git LFS (see `.gitattributes`). Run `git lfs install` once per machine before cloning.
- Text files use LF line endings (`.editorconfig`); GDScript is tab-indented.

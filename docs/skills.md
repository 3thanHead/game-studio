# How skills work

A *skill* is a folder in `.claude/skills/` with a `SKILL.md` file: a short frontmatter
(`name`, `description`) followed by instructions. Next to it can sit the scripts, ComfyUI
workflows and reference files those instructions use; the skill calls that folder `SKILL_DIR`.

- **Discovery:** Claude Code picks up every skill in `.claude/skills/` when it runs from the repo
  root or any folder below it. Only the `description` is always in context; the full
  instructions load when the skill is used, and reference files only when the skill points to them.
- **Triggering:** describe the task ("make an animated goblin", "let's try a grappling hook")
  and Claude loads the skills whose descriptions match, or call one directly with `/<name>`
  (e.g. `/2D`).
- **Layering:** instructions stack from general to specific, and the more specific wins:
  1. `CLAUDE.md` (root): repo structure, rules for every project (including the asset
     manifest), tool locations, git.
  2. The skills: intent (`labs` / `studio`), and how to build (`2D` / `3D`).
  3. The project's `CLAUDE.md` and `ART_STYLE.md`: decisions, deviations and the style suffix
     for that one project.
- **Learning:** the technical skills record what was tested and how models actually behave
  ("Known model habits", dated). When a lab changes how we work, the skill is updated so the
  next project starts from it.
- **Versioned with the repo:** skills are committed like code, so everyone who clones the repo
  gets them. Per-machine settings (`.claude/settings.local.json`) and `__pycache__/` are ignored.

## Two axes

Every project picks one skill from each axis:

| | 2D | 3D |
|---|---|---|
| **Labs** (experiment) | `labs` + `2D` | `labs` + `3D` |
| **Studio** (ship it) | `studio` + `2D` | `studio` + `3D` |

`labs` and `studio` are deliberately short: they state the intent of each kind of project.
`2D` and `3D` hold the standards and pipelines for their dimension.

A craft that exists in both dimensions gets a file of the same name in each skill:
`2D/rigging.md` (Rigby2D) and `3D/rigging.md` (Blender). Each stands on its own for its
dimension; their shared principles (gait-phase cycles, ground speed, review) are kept in step.

## The skills

### [labs](../.claude/skills/labs/SKILL.md): why we experiment
Free experiments with the medium in `labs/`: one question per lab, any subject or tone, the
smallest playable version first, knobs to play with, and what was learned written down.
Existing labs are records, not templates. Family mode (labs made with my son) is optional.

### [studio](../.claude/skills/studio/SKILL.md): why we ship
Games meant to ship in `studio/`: every asset traceable and approved, scenes over code-built
levels, feature folders, signals, and "done" meaning it runs clean with the manifest current.

### [2D](../.claude/skills/2D/SKILL.md): how we build 2D
- Project settings, texture filtering that matches the art (Nearest for pixel art; Linear +
  mipmaps for painted or scaled art), `CharacterBody2D` structure, parallax backgrounds.
- Movement with accel/decel and animation playback tied to the real ground speed, so feet
  never slide; a `-- --autopilot` mode for recorded reviews.
- Code-drawn art for quick labs.
- **2D art with ComfyUI** ([image-generation.md](../.claude/skills/2D/image-generation.md)):
  server start-up, SDXL sprites, FLUX concepts, Kontext edits, cleanup, promotion, known model
  habits. Tools in `2D/tools/`, workflows in `2D/workflows/`, style presets in `2D/styles.json`.
- **Animated characters with the Rigby2D MCP server**
  ([rigging.md](../.claude/skills/2D/rigging.md)): FLUX concept → parts → layered PSD →
  AutoRig → fix-ups → animation generated from a gait phase → `RigbySkeleton2D`, reviewed
  against the dino-walk bar. Proven in dino-cartoon.

### [3D](../.claude/skills/3D/SKILL.md): how we build 3D
- Project settings: Forward+ when the look matters, Jolt physics, MSAA 2×, 8192 soft shadows;
  metres, +Y up, characters face −Z.
- The dino-walk look: procedural sky, ACES tonemapping, SSAO, glow, aerial-perspective fog,
  one shadowed sun.
- Primitive meshes for quick labs.
- **Models with the Blender MCP server**: materials baked to textures, `.glb` export, `.blend`
  kept in `assets/source/`.
- **Animated characters** ([rigging.md](../.claude/skills/3D/rigging.md)): armature with `.L/.R`
  bones, in-place cycles generated from a gait phase at 24 fps → `.glb`. Proven in dino-walk.
- Body + brain controllers (`PlayerBrain`, `WanderBrain` on a runtime-baked navmesh),
  big-animal turning, animation synced to ground speed, a spring-arm orbit camera.
- Scenery: prop scenes, seeded MultiMesh vegetation, small commented shaders; check frame time.

## Which skill to use

| You want to... | Skills |
|---|---|
| try out a mechanic, effect, shader or idea, or make a quick demo | `labs` + `2D` or `3D` |
| make a quick fun game with your kid | `labs` (family mode) + `2D` or `3D` |
| start or work on a game meant to ship | `studio` + `2D` or `3D` |
| make a sprite, texture, icon, UI element or concept art | `2D` |
| make an animated 2D character, rig or skeleton | `2D` (Rigby2D MCP) |
| make a 3D model | `3D` (Blender MCP) |
| make an animated 3D character, rig or skeleton | `3D` (Blender MCP) |

## Which project uses which skill

| Project | Skills |
|---|---|
| labs/pips-platformer, labs/plunger-chicken | `labs` (family mode) + `2D` |
| labs/pips-3d-adventure, labs/plunger-chicken-3d | `labs` (family mode) + `3D` |
| labs/dino-walk | `labs` + `3D` |
| labs/dino-cartoon | `labs` + `2D` + its own [CLAUDE.md](../labs/dino-cartoon/CLAUDE.md) |

## Adding a skill

See [.claude/skills/README.md](../.claude/skills/README.md).

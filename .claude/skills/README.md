# Godot Claude Skills

Claude Code automatically picks up every `<name>/SKILL.md` in this folder whenever
it runs from the repo root or any folder below it. Type `/<name>` to call one directly,
or just describe the task and Claude will load the matching skill.

| Skill | Use it for |
|-------|------------|
| [labs](labs/SKILL.md) | Intent only: free experiments with the medium in `labs/` (optional family mode) |
| [studio](studio/SKILL.md) | Intent only: games meant to ship in `studio/`, traceable and approved |
| [2D](2D/SKILL.md) | 2D standards: settings and filtering, movement synced to animation, ComfyUI art (`tools/`, `workflows/`, `image-generation.md`), Rigby2D characters (`rigging.md`), code-drawn art |
| [3D](3D/SKILL.md) | 3D standards: models and characters with the Blender MCP server → glTF (`rigging.md`), lighting, body + brain controllers, navigation, cameras, MultiMesh scenery and shaders |

Every project uses one skill from each axis: `labs` or `studio` (intent) plus `2D` or `3D`
(how it's built). Keep the intent skills short; put standards and pipelines in `2D`/`3D`.

A craft that exists in both dimensions (like rigging) gets a file of the same name in each,
`2D/<topic>.md` and `3D/<topic>.md`, linked from that skill's `SKILL.md`. Each file stands on its
own for its dimension; keep their shared principles in step.

## Adding a new skill

1. Make a folder: `.claude/skills/<kebab-name>/`
2. Add `SKILL.md` with frontmatter:
   ```markdown
   ---
   name: kebab-name
   description: What it does and when Claude should use it (this is what triggers it).
   ---
   ```
3. Put the instructions below the frontmatter. Keep it short; put long reference material
   or scripts in sibling files and link to them from SKILL.md.
4. Add a row to the table above.

## Shared house rules (all skills)

- Godot **4.7**, typed GDScript (`var speed := 200.0`, `func _ready() -> void:`).
- One Godot project per folder: experiments in `labs/<name>/`, games meant to ship in
  `studio/<name>/` (see the root README).
- `class_name` + a `##` doc comment at the top of each script, saying what the script is for.
- Create new projects with `py tools/new_project.py` (adds the `.vscode/launch.json` entry).
- No per-project `.gitignore`/`.gitattributes`/`.editorconfig`; the root ones cover everything.

# Godot Claude Skills

Claude Code automatically picks up every `<name>/SKILL.md` in this folder whenever
it runs from the repo root or any folder below it. Type `/<name>` to call one directly,
or just describe the task and Claude will load the matching skill.

| Skill | Use it for |
|-------|------------|
| [family-demo](family-demo/SKILL.md) | Short 2D/3D demo games built with my son: a quick sequence of beats, each showing off one gameplay or physics idea |
| [studio-assets](studio-assets/SKILL.md) | Professional game work: project layout, the asset pipeline, and generating sprites from prompts with local ComfyUI (Ollama as fallback) |
| [rigged-characters](rigged-characters/SKILL.md) | Animated characters in any art style (painterly, anime, watercolor, vector...): ComfyUI concept + body parts, built into a Godot Skeleton2D rig with shared animations |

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
- One Godot project per folder: every project, game or experiment, in `games/<name>/` (see the root README).
- `class_name` + a `##` doc comment at the top of each script, saying what the script is for.
- Create new projects with `py tools/new_project.py` (adds the `.vscode/launch.json` entry).
- No per-project `.gitignore`/`.gitattributes`/`.editorconfig`; the root ones cover everything.

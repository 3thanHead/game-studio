# Art and animation pipelines

```
family demos     code (_draw / primitive meshes) ─────────────────────────────▶ scene
2D sprites       prompt + ART_STYLE suffix ─▶ ComfyUI SDXL ─▶ review ─▶ sprite_cleanup ─▶ manifest
2D rigs          FLUX concept ─▶ Kontext parts ─▶ rig.py build ─▶ Skeleton2D scene + anims
2D Rigby2D       concept ─▶ cut_parts.py ─▶ PSD ─▶ AutoRig ─▶ scripted anims ─▶ RigbySkeleton2D
3D               Blender (MCP) .blend ─▶ .glb ─▶ Godot scene
```

Whatever the pipeline, raw output lands in `assets/_incoming/` first and scenes never reference
it. An asset is promoted, with a manifest entry, only after the user approves it.

| Pipeline | Where it's documented | Used by |
|---|---|---|
| Code-drawn art | [family-demo skill](../.claude/skills/family-demo/SKILL.md) | the four family demos |
| ComfyUI sprites and textures | [studio-assets skill](../.claude/skills/studio-assets/SKILL.md) | any studio project |
| Skeleton2D rigs | [rigged-characters skill](../.claude/skills/rigged-characters/SKILL.md) | none yet (the next 2D biped) |
| Rigby2D rig | [games/dino-cartoon/CLAUDE.md](../games/dino-cartoon/CLAUDE.md) | dino-cartoon |
| Blender 3D | Blender MCP server; `.blend` in `assets/source/`, `.glb` in `assets/models/` | dino-walk |

## Toolchain

| Piece | What it does |
|---|---|
| Godot 4.7 | Engine; typed GDScript. Executable path in `.vscode/settings.json` |
| Claude Code + `.claude/skills` | Builds the projects; the skills hold the house rules and pipelines |
| ComfyUI (SDXL, FLUX, FLUX Kontext) | Local image generation (`C:\Users\ethan\ComfyUI`, http://127.0.0.1:8188) |
| Python (`py`) + Pillow | Skill tools: generation clients, cleanup, rig building |
| Node | dino-cartoon's Rigby2D build scripts |
| Rigby2D (+ MCP server, Godot GDExtension) | 2D skeletal rigging and animation; installed at `C:\Users\ethan\tools\rigby2d` |
| Blender (+ Blender MCP server) | 3D modelling and animation |

# Art and animation pipelines

```
quick (2D/3D)    code (_draw / primitive meshes) ─────────────────────────────▶ scene
2D art           prompt + ART_STYLE suffix ─▶ ComfyUI (SDXL / FLUX) ─▶ review ─▶ sprite_cleanup ─▶ manifest
2D characters    FLUX concept ─▶ parts (Kontext or cut) ─▶ PSD ─▶ Rigby2D MCP: AutoRig ─▶ generated anims ─▶ RigbySkeleton2D
3D characters    Blender MCP: model ─▶ rig ─▶ bake textures ─▶ animate ─▶ .glb ─▶ Godot scene
```

Whatever the pipeline, raw output lands in `assets/_incoming/` first and scenes never reference
it. An asset is promoted, with a manifest entry, only after the user approves it (rules and
manifest format in the root `CLAUDE.md`).

| Pipeline | Where it's documented | Proven in |
|---|---|---|
| Code-drawn 2D art | [2D skill](../.claude/skills/2D/SKILL.md) | the 2D beat demos |
| Primitive-mesh 3D | [3D skill](../.claude/skills/3D/SKILL.md) | the 3D beat demos |
| ComfyUI 2D art | [2D/image-generation.md](../.claude/skills/2D/image-generation.md) | dino-cartoon (concept, head views) |
| 2D characters (Rigby2D MCP) | [2D/rigging.md](../.claude/skills/2D/rigging.md) + [labs/dino-cartoon/CLAUDE.md](../labs/dino-cartoon/CLAUDE.md) | dino-cartoon |
| 3D models (Blender MCP) | [3D skill](../.claude/skills/3D/SKILL.md) | dino-walk |
| 3D characters (Blender MCP) | [3D/rigging.md](../.claude/skills/3D/rigging.md) | dino-walk |

## Toolchain

| Piece | What it does |
|---|---|
| Godot 4.7 | Engine; typed GDScript. Executable path in `.vscode/settings.json` |
| Claude Code + `.claude/skills` | Builds the projects; `2D`/`3D` hold the standards and pipelines |
| ComfyUI (SDXL, FLUX, FLUX Kontext) | Local image generation (`C:\Users\ethan\ComfyUI`, http://127.0.0.1:8188); client tools in `.claude/skills/2D/tools/` |
| Python (`py`) + Pillow | Generation clients, cleanup, part cutting, review sheets |
| Node | dino-cartoon's Rigby2D build scripts |
| Rigby2D (+ MCP server `rigby2d`, Godot GDExtension) | 2D cut-out rigging and animation; installed at `C:\Users\ethan\tools\rigby2d` |
| Blender (+ Blender MCP server) | 3D modelling, rigging and animation |

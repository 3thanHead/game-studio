---
name: studio-assets
description: House rules for professional Godot 4.7 game development, covering project layout, asset management, and generating 2D art (sprites, textures, icons, UI, concept art) from prompts with a local ComfyUI server (Ollama as a fallback). Use when starting a professional project, when the user asks for a sprite or image to be made, or when adding, cleaning up, or organizing art assets.
---

# Studio Game Development & Asset Pipeline

This is for professional work. Here, being predictable and traceable matters more than
being fast. Every asset should answer: *where did it come from, what made it, and is it approved?*

## Project layout

```
<project>/
  project.godot
  addons/
  assets/
    _incoming/            # raw generator output, NOT referenced by scenes (gitignored by default)
    sprites/<category>/   # approved, game-ready files only
    textures/
    ui/
    concept/              # reference/concept art, not shipped
    asset_manifest.json   # one entry per approved asset (see below)
  scenes/<feature>/
  scripts/<feature>/
  ART_STYLE.md            # the project's style suffix + palette notes
```

- File names: `snake_case`, `category_name_variant.png` (e.g. `enemy_slime_idle_01.png`).
- Scenes never reference anything in `_incoming/`.
- Use git from day one; commit approved assets along with their manifest entry in the same commit.

## Local image generation (ComfyUI)

- Install: `C:\Users\ethan\ComfyUI` (git checkout + `venv`, CUDA PyTorch, RTX 5070 Ti 12 GB)
- Models: `models/checkpoints/sd_xl_base_1.0.safetensors`, `models/loras/pixel-art-xl.safetensors`
- Server/UI: http://127.0.0.1:8188

All tools live in this skill folder: `.claude/skills/studio-assets/` (written `SKILL_DIR` below).

### 1. Make sure the server is up
```bash
curl -s -m 3 http://127.0.0.1:8188/system_stats
```
If it isn't running, start it **in the background** (`run_in_background`) with
`powershell -File SKILL_DIR/tools/start_comfyui.ps1` and wait until it prints
`To see the GUI go to`. The first run loads the model, which takes about 30 s.

### 2. Generate
```bash
py SKILL_DIR/tools/comfy_image.py --project <project> --name enemy_slime_idle \
   --prompt "pixel art, cute green slime enemy, side view, game sprite, plain white background, <style suffix>"
```
- The default is 4 images per batch at 1024×1024 (SDXL works best at that size). The
  script prints the PNG paths, and each has a `.json` sidecar.
- `--workflow` picks a file in `SKILL_DIR/workflows/`. Current options:
  - `sprite_sdxl_pixel`: SDXL plus the pixel-art LoRA. Always include `pixel art` in the prompt.
- Re-run the exact image with `--seed <seed from sidecar>`.

### 3. Review (Claude looks first)
**Read every generated PNG** to see it. Throw out bad ones (extra limbs, cropped, busy
background, off-style), and if they're all bad, change the prompt and regenerate. Then show
the user the best 1–2 and get an explicit approval. Never promote an asset without one.

### 4. Clean up
```bash
py SKILL_DIR/tools/sprite_cleanup.py in.png out.png --remove-bg --remove-shadow --pixel 8 --palette 16 --trim --size 64x64
```
Order: remove background (+ gray drop shadow) → snap to the pixel grid (`--pixel 8` matches
pixel-art-xl's roughly 8× output) → reduce colors → trim → fit to size → pad. To check the
result, composite it on a solid color, enlarge 8× with nearest-neighbor, and Read that
preview. Lower `--tolerance` if background removal is eating into the sprite.

Known model habits (tested 2026-11-07): about 1 in 4 images comes out as a whole sprite sheet
or collage (throw those out), and SDXL tends to add a soft drop shadow
(`--remove-shadow` handles it). A batch of 4 takes about 50 s on this GPU.

### 5. Promote and record
Move the cleaned file to `assets/<type>/<category>/<final_name>.png` and add an entry to
`asset_manifest.json` (copy prompt/seed/workflow from the sidecar):
```json
{
  "path": "assets/sprites/enemies/enemy_slime_idle_01.png",
  "source": "comfyui",
  "workflow": "sprite_sdxl_pixel.json",
  "prompt": "...",
  "seed": 1234,
  "cleanup": "--remove-bg --pixel 8 --palette 16 --trim --size 64x64",
  "created": "2026-11-07",
  "status": "approved",
  "notes": ""
}
```
`source` is one of `comfyui`, `ollama`, `hand-made`, `purchased`, `placeholder`. Purchased
assets need a `license` field. Then delete the unused `_incoming` files for that asset.

In Godot, set the import settings: pixel art → Filter **Off** (or set the project default
`rendering/textures/canvas_textures/default_texture_filter = Nearest`); textures → mipmaps on.

### Adding or changing workflows
The user builds a workflow in the ComfyUI browser tab, then uses **Workflow → Export (API)**
to save it into `SKILL_DIR/workflows/<name>.json`. Give nodes these titles so
`comfy_image.py` can fill them in: `POSITIVE`, `NEGATIVE`, `LATENT`, `SAMPLER`, `SAVE`.
Claude can edit these JSON files directly (swap the LoRA, change steps/cfg/sampler, and so
on). New models go in `C:\Users\ethan\ComfyUI\models\{checkpoints,loras}`.

### Prompting conventions
- Always state: subject, view (side/top-down/isometric/front), pose or state (idle/run/hit),
  "game sprite" or "tileable texture", and "plain white background" for sprites.
- Append the project's style suffix from `ART_STYLE.md` to every prompt.
- To keep a set of sprites consistent, reuse a good seed and change only the subject words.

### Fallback: Ollama
`SKILL_DIR/tools/ollama_image.py` works the same way, for when ComfyUI isn't available (needs
an Ollama image model, e.g. `ollama pull x/z-image-turbo`). Set `"source": "ollama"`.

## House rules

- Placeholder art is fine, but mark it `"status": "placeholder"` so we can find it later.
- Don't generate art that copies existing franchises, characters, or logos.
- Keep the code clean: typed GDScript, one responsibility per script, scenes over code-built
  levels (unlike the family demos), and signals instead of reaching across the scene tree.
- Before saying a task is done: the project runs, there are no new warnings in the output,
  and the manifest is up to date.

## Animated characters

Use the `rigged-characters` skill (ComfyUI concept + body parts → Godot Skeleton2D). AI sprite
sheets were dropped on 2026-11-12: frames drifted off-model and every new animation cost GPU
time. For quadrupeds or characters that need mesh deformation, see the Rigby2D pipeline in
`games/dino-cartoon/CLAUDE.md`.

## FLUX Kontext notes (`workflows/flux_kontext_edit.json`, tested 2026-11-11)

Kontext edits an input image (`comfy_image.py --workflow flux_kontext_edit --input <png>`,
~1 min per image). It is used by `rigged-characters` for body parts and by dino-cartoon.
- Generate on flat magenta (`#FF00FF`), not grey (grey eats grey fur). Clean up with
  `sprite_cleanup.py --key-magenta`; `--remove-bg` can't handle the noisy magenta vignette.
- It ignores "facing right": generate facing left and mirror.
- It ignores pose guides: stitching `[character | stick figure]` or `[character | posed example]`
  recolours the second panel and keeps the original pose. Don't retry; for pose control use an
  OpenPose ControlNet or a pose-aware edit model once one is installed.
- Keep approved reference images in `assets/concept/`, never only in `_incoming/` (it can be
  emptied by something outside the pipeline).

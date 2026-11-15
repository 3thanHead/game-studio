# Generating 2D art with ComfyUI

Reference for the `2d` skill. `SKILL_DIR` = `.claude/skills/2d/`. Used for sprites, textures,
UI and concept art, and for the concepts and part edits of animated characters.

- Install: `C:\Users\ethan\ComfyUI` (git checkout + `venv`, CUDA PyTorch, RTX 5070 Ti 12 GB)
- Models: SDXL base + `pixel-art-xl` LoRA, FLUX (concepts), FLUX Kontext (image edits)
- Server/UI: http://127.0.0.1:8188

## 1. Make sure the server is up
```bash
curl -s -m 3 http://127.0.0.1:8188/system_stats
```
If it isn't running, start it **in the background** (`run_in_background`) with
`powershell -File SKILL_DIR/tools/start_comfyui.ps1` and wait until it prints
`To see the GUI go to`. The first run loads the model, which takes about 30 s.

## 2. Generate
```bash
py SKILL_DIR/tools/comfy_image.py --project <project> --name enemy_slime_idle \
   --prompt "pixel art, cute green slime enemy, side view, game sprite, plain white background, <style suffix>"
```
- Output goes to `<project>/assets/_incoming/`: 4 images per batch at 1024×1024 by default,
  each with a `.json` sidecar (prompt, seed, workflow).
- `--workflow` picks a file in `SKILL_DIR/workflows/`:
  - `sprite_sdxl_pixel` (default): SDXL + pixel-art LoRA. Always include `pixel art` in the prompt.
  - `concept_flux`: FLUX text-to-image for painterly/cartoon concepts and character sheets
    (~30 s per image).
  - `flux_kontext_edit`: edits an `--input` image (see Kontext notes below).
- `SKILL_DIR/styles.json` holds art-style presets (storybook, anime cel, ink & watercolour,
  flat vector, comic ink, dark fantasy, gouache, pixel art): `concept` words for the prompt,
  `keep` words for edits, and the matching Godot texture filter. Use one, or the project's
  `ART_STYLE.md`.
- Re-run the exact image with `--seed <seed from sidecar>`.

Prompting: state the subject, view (side/top-down/isometric/front), pose or state, "game
sprite" or "tileable texture", and "plain white background" for sprites. Append the project's
style suffix from `ART_STYLE.md`. For a consistent set, reuse a good seed and change only the
subject words.

## 3. Review (Claude looks first)
**Read every generated PNG.** Throw out bad ones (extra limbs, cropped, busy background,
off-style, collages); if they're all bad, change the prompt and regenerate. Show the user the
best 1–2 and get explicit approval. Never promote an asset without it.

## 4. Clean up
```bash
py SKILL_DIR/tools/sprite_cleanup.py in.png out.png --remove-bg --remove-shadow --pixel 8 --palette 16 --trim --size 64x64
```
Order: remove background (+ grey drop shadow) → snap to the pixel grid (`--pixel 8` matches
pixel-art-xl's ~8× output) → reduce colours → trim → fit to size → pad. Check by compositing on a
solid colour, enlarging 8× nearest-neighbour, and reading that preview. Lower `--tolerance` if
background removal eats into the sprite. `--key-magenta` for magenta-keyed (Kontext) output.

## 5. Promote and record
Move the cleaned file to `assets/<type>/<category>/<final_name>.png` (snake_case,
`category_name_variant`), add an `asset_manifest.json` entry (copy prompt/seed/workflow from the
sidecar; format in the root `CLAUDE.md`), and delete the unused `_incoming` files for it.

## Workflows
The user builds a workflow in the ComfyUI browser tab and uses **Workflow → Export (API)** to
save it into `SKILL_DIR/workflows/<name>.json`. Title the nodes `POSITIVE`, `NEGATIVE`,
`LATENT`, `SAMPLER`, `SAVE` (and `INPUT` for edit workflows) so `comfy_image.py` can fill them in.
Claude can edit these JSON files directly (LoRA, steps, cfg, sampler). New models go in
`C:\Users\ethan\ComfyUI\models\{checkpoints,loras}`.

Fallback when ComfyUI isn't available: `SKILL_DIR/tools/ollama_image.py` works the same way
(needs an Ollama image model, e.g. `ollama pull x/z-image-turbo`); set `"source": "ollama"`.

## Known model habits
- SDXL (2026-11-07): ~1 in 4 images is a whole sprite sheet or collage (discard); it adds a
  soft drop shadow (`--remove-shadow`). A batch of 4 takes ~50 s.
- FLUX Kontext (2026-11-11), ~1 min per image:
  - Generate on flat magenta (`#FF00FF`), not grey (grey eats grey fur); clean with
    `--key-magenta` (`--remove-bg` can't handle the noisy magenta vignette).
  - It ignores "facing right": generate facing left and mirror.
  - It ignores pose guides (stitched stick figures or posed examples); for pose control use an
    OpenPose ControlNet or a pose-aware edit model once one is installed.
  - It can't isolate body-attached parts of chunky bold-outline characters (dino-cartoon); cut
    those from the concept instead.
- Keep approved reference images in `assets/concept/`, never only in `_incoming/`.

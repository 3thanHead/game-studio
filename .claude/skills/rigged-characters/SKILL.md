---
name: rigged-characters
description: Make animated 2D game characters in modern, non-pixel art styles (storybook painterly, anime cel, ink & watercolor, flat vector, comic ink, dark fantasy, gouache, or a custom style) as Godot 4.7 cut-out rigs. ComfyUI generates one concept and then each body part separately; a tool builds a Skeleton2D/Bone2D scene with reusable keyframed animations (idle, walk, run, attack, hurt, death). Use whenever the user wants an animated character, a character rig, a skeleton, or body parts, or wants a character in a particular art style. Prefer this over sprite sheets.
---

# Rigged characters (ComfyUI parts → Godot Skeleton2D)

**Decision (2026-11-12):** animated characters are no longer made as AI sprite sheets. ComfyUI
draws the art **once** (a concept image, then each body part cut out of it). Godot does the
motion with a skeleton. That keeps the character identical in every frame, lets every
character with the same rig share the same animations, and new animations cost no GPU time.
The art style is free: pick a preset from `styles.json` or write your own.

House rules from `studio-assets` still apply (project layout, `_incoming/`, manifest, explicit
approval before promoting). ComfyUI setup and start-up are described there too:
`curl -s -m 3 http://127.0.0.1:8188/system_stats`, otherwise start
`../studio-assets/tools/start_comfyui.ps1` in the background.

`SKILL_DIR` = `.claude/skills/rigged-characters/`. All commands: `py SKILL_DIR/tools/rig.py ...`

## 1. Write the character spec
`<project>/rigs/<character>.json` (the project is found by walking up to `project.godot`):
```json
{
  "character": "fox_ranger",
  "rig": "biped_side",
  "style": "storybook",
  "description": "A cheerful anthropomorphic orange fox ranger with a green hooded cloak, ...",
  "seed": 4100,
  "height_px": 384,
  "proportions": { "head": 0.36, "torso": 0.30, "leg": 0.30, "arm": 0.28 },
  "omit": [],
  "anchors": {}, "rest": {}, "part_prompts": {}
}
```
- `style`: a key in `styles.json` (storybook, anime_cel, ink_watercolor, flat_vector, comic_ink,
  dark_fantasy, gouache, pixel_art) **or** an inline object `{"concept": "...", "keep": "...",
  "matte": "soft", "filter": "linear"}`. Same description and different style = the same
  character in another look.
- `description`: what the character looks like (outfit, colours, held item). Don't describe the pose.
- `omit`: drop optional parts, e.g. `["tail"]` for a human or `["weapon"]`.
- `proportions`: part sizes as a fraction of `height_px`. Chibi or animal characters have bigger heads.
- Don't copy existing franchises or characters.

## 2. Concept (FLUX text-to-image, ~30 s per image)
```
py rig.py concept rigs/<c>.json --count 3 [--seed N]
```
Read every candidate (paste them into one contact sheet to save tokens). Throw out any that aren't in
**strict side profile**: FLUX often draws three-quarter or front views. It ignores "facing
left", so a clean profile facing **right** is fine: approve it with `--flip`. Prefer arms hanging
free of the body and a held item that doesn't cross the torso. Show the best one to the user and
get approval, then:
```
py rig.py concept rigs/<c>.json --approve assets/_incoming/<file>.png [--flip]
```
This copies it to `assets/concept/<c>/<c>_concept.png`, which is the source for every part.

## 3. Parts (FLUX Kontext edits of the concept, ~1 min per image)
```
py rig.py parts rigs/<c>.json --count 2 [--part head arm] [--force] [--dry-run]
```
For each part of the rig (head, arm, leg, tail, weapon), Kontext removes everything except
that part and puts it on a flat key colour. One arm and one leg are generated and then
reused for the near and far side (the far side is tinted darker). Read every candidate and
regenerate bad ones with `--part X --force` (change `seed` or `part_prompts.X` if the problem
repeats). Common failures: an arm or leg that isn't vertical, the part still attached to the
body, a duplicated part, the wrong part.

- **Torso uses `method: crop`.** Kontext won't produce a body without a head: it returns the
  whole character. So the torso candidate is the whole character with the **arms raised** and
  props and tail removed. Look at it with a 10% grid overlay, then set
  `"crops": {"torso": [left, top, right, bottom]}` (0 to 1 of the image), running from the
  top of the scarf or collar down to the hem and inside the raised sleeves. The build rounds and
  feathers the crop corners. The head covers the neck seam, and the legs (behind) cover the hip seam.
- **Tail and weapon need character-specific words** in `part_prompts`, e.g. `"its long thin
  pink hairless tail, drawn as a long gentle wave lying horizontally, thick base at the left
  end, thin tip at the right end"`. The generic wording drifted into whales and crescents.
- **Background colour per part:** a part that is pink, red or purple gets a pale or pink
  background instead of magenta and can't be keyed. Set `"backgrounds": {"tail": "green"}`.

## 4. Build the rig
```
py rig.py build rigs/<c>.json [--pick head=2 arm=1 ...] [--relayout]
```
- Mattes each picked candidate: a soft key with despill for smooth styles, or a hard key for
  pixel art. Then it trims each part, scales it to its proportion, and splits arm and leg into
  upper and lower halves at the joint.
- Finds the joints from the art itself (anchors like `["c", 0.85]` mean "centre of the opaque
  pixels at 85% down"), places the bones, and puts the feet on y = 0.
- Writes:
  - `scenes/characters/<c>.tscn`: Node2D (`RigCharacter`) → Skeleton2D → Bone2D tree, a Sprite2D per bone, and an AnimationPlayer
  - `assets/characters/<c>/<c>_anims.tres`: AnimationLibrary (RESET + every animation, every bone keyed)
  - `assets/characters/<c>/parts/*.png`: sprites
  - `scripts/characters/rig_character.gd`: copied once
  - manifest entries with `status: pending_review`
  - `assets/characters/<c>/_<c>_preview.png`: contact sheet of the rest pose with the joints plus 6 frames of every animation
- **Read the preview.** Check that joints sit where limbs meet the body and that nothing
  floats or detaches. Fix in the spec, then rebuild with `--relayout` (no re-matting, takes seconds):
  - `"anchors": {"head.at": ["c", 0.04], "arm_front_upper.at": ["c", 0.25]}`: `<bone>.at` is
    the point on the parent's part, `<bone>.pivot` is the point on the bone's own part. Anchors
    are `[x, y]` from 0 to 1. A keyword is measured from the art: x `c`/`l`/`r`, y `c`/`t`/`b`/`split`.
  - `"rest": {"weapon": -70}`: the rest angle in degrees (positive = clockwise).
  - `proportions`: when a part is too big or small next to the others.
- Check it in Godot: `<godot_console.exe> --headless --path <project> --import`, then load
  the scene. For a moving check, render frames from the game with
  `<godot.exe> --path <project> --write-movie <abs dir>/f.png --fixed-fps 30 --quit-after 240`
  and Read a few of them.
- Get the user's approval of the preview, then set those manifest entries to `approved`.

## Using a rig in game code
```gdscript
@onready var body: RigCharacter = $FoxRanger
body.play(&"walk")         # crossfades (blend_time); idle/walk/run/attack/hurt/death
body.face(velocity.x)      # art faces left; this mirrors with scale.x
body.animation_finished.connect(_on_body_animation_finished)
```
Set the import filter Linear for painted styles (the rig root already sets `texture_filter`).

Foot sync: the build stores each walk/run cycle's `ground_speed` as animation metadata, so drive
the playback rate from the real speed to stop the feet sliding:
`body.speed_scale = speed / body.ground_speed(&"walk")`.

## Rigs and animations (reusable, character-agnostic)
`templates/rigs/<rig>/rig.json` holds the parts (prompt, size, split), the bones (parent,
sprite, anchors, rest, z, tint) and comments explaining the conventions.
`templates/rigs/<rig>/animations.json` holds key times plus per-bone rotation offsets in degrees
and hip position offsets as a fraction of height. Edit or add animations there. Every character
on that rig gets them at the next `build --relayout`. Bones a character doesn't have
(no tail) are skipped. Tweak timing by hand in Godot's animation editor if needed, but changes
made there are overwritten by the next build, so copy good values back into animations.json.

To add a rig (front view for top-down games, quadruped, etc.), copy `biped_side`, change
parts and bones, and write animations for it. Keep the bone names stable so the animations stay
shareable.

## Walk and run: generated gaits with ankle joints (2026-11-12)
The **foot is its own generated part** (`parts --part foot`): Kontext cuts one foot, side-on with a flat
sole, out of the concept. The leg image is cropped at the ankle (`keep: [0, 0.80]`), so each leg has
hip, knee and ankle joints with a real foot sprite on the ankle bone. The foot's ankle stump is
trimmed and domed (`keep`, `round_top`) so it tucks behind the shin when the foot tilts. If a
character's leg flares into the foot higher or lower than 80%, override it per character with `"part_overrides": {"leg": {"keep": [0, 0.78]}}`. `walk` and `run` in `animations.json` are not hand-keyed: they carry a `gait`
block and `tools/gait.py` generates their keys at every `build` (also `--relayout`) with two-bone
IK from the character's real leg lengths. The stance foot stays planted on the ground, the knee
bends forward, the foot rolls heel to toe, the hip bobs, the run has an airborne phase, and arms,
head, tail and sword follow the same phase. Tune with the gait parameters (stride, duty, lift,
extend, bob, lean, heel, toe, arm, elbow, weapon_tilt; see the `gait.py` docstring) instead of
editing rotation values. The build prints the ground speed each cycle matches (walk about 0.27
character-heights/s, run about 1.33): drive the character at that speed to avoid foot sliding.
The **walk uses key poses** taken from the classic walk-cycle reference (`templates/rigs/biped_side/walk_reference.png`): contact, low, passing, high, then the same for the other leg. Each pose gives the foot position along the stride, lift, foot angle and stance, plus hip height and lean per pose (the hip is lowest at *low* and highest at *high*), and IK fits them to the character. Adjust a pose in `walk.gait.poses` rather than adding rotation keys. The run is still procedural (duty/extend/bob).
Joint caps: split pieces have rounded (elliptical) overlap caps (`split.overlap` 0.12 of the part
height) so deeply bent knees and elbows don't show square corners. Old rigs without a foot bone
keep their hand-keyed walk/run. Measured on the 2026-11-12 test biped: walk stance-foot drift 0.3 px, lowest
pixel constant at the ground; run drift about 2 px.
Pitfall: `animations.json` is read as data, so edit it by loading the JSON (a text search for
a value silently fails if the file was reformatted).

## Known model habits (tested 2026-11-12 on a storybook-style biped)
- FLUX text-to-image draws good painterly or anime concepts, but most come out in
  three-quarter or front view. Ask for 3 or more and pick a profile.
- Kontext reliably isolates head, arm, leg and weapon (in painterly style and pixel art).
  It refuses to isolate a torso (use the crop method) and ignores "remove the arms". "Raise
  both arms" works. A thin drop shadow under feet is removed by the matte.
- About 1 in 2 candidates per part is usable, so generate `--count 2` and expect to redo 1 or 2 parts.
- Avoid purple or magenta clothing with the magenta key (use `backgrounds: green`, and avoid
  green clothing with the green key).
- Full run for one character: about 15 to 20 min of GPU time, plus about 10 s per build.
- Kontext failed to isolate any body-attached part of a chunky bold-outline cartoon quadruped
  (dino-cartoon, 2026-11-14). For characters like that, cut the parts from the concept and use
  the Rigby2D pipeline in `games/dino-cartoon/CLAUDE.md` instead.

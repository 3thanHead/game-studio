---
name: 2d
description: Development standards for 2D Godot 4.7 projects in this repo (labs or studio) - project settings, renderer and texture filtering, scene structure, CharacterBody2D movement, cameras and parallax backgrounds, generating 2D art (sprites, textures, icons, UI, concept art) with the local ComfyUI server, animated characters as Rigby2D cut-out rigs built through the Rigby2D MCP server (concept, parts, AutoRig, procedural walks), code-drawn art, and how to review motion. Use whenever building or changing anything 2D, or when the user asks for a sprite, image, animated character, rig or skeleton in 2D: a 2D game or lab, 2D art, a 2D animation, or a side-scrolling scene.
---

# 2D development standards

How we build 2D in Godot 4.7, distilled from our labs (most of all `labs/dino-cartoon`). These
are technical standards; combine them with `labs` (experiments) or `studio` (games meant to
ship), which decide how much rigour and asset tracking a project needs.

## Project settings

- Viewport 1280×720, `window/stretch/mode="canvas_items"`, `aspect="expand"`.
- Renderer: `GL Compatibility` by default. Use `Forward Plus` only when you need its features
  (dino-cartoon uses it with a GDExtension rig runtime; 2D lights with many shadows).
- Texture filtering follows the art:
  - Pixel art: project default `rendering/textures/canvas_textures/default_texture_filter = Nearest`,
    no mipmaps, integer scaling.
  - Painted / cartoon art: Linear, and **mipmaps on** for anything drawn scaled down
    (`[importer_defaults] texture={"mipmaps/generate": true}` in project.godot, and a
    mipmapped filter on the node). Without mipmaps thin outlines shimmer when a rig is scaled.
- Input actions: register them in `project.godot` (or in code with a small `_add_keys` helper
  for labs). Standard names: `move_left`, `move_right`, `jump`, `run`/`hurry`.

## Scene structure

- `scenes/main.tscn` (labs) or `scenes/<feature>/` (studio). One script per responsibility.
- Character: `CharacterBody2D` → `CollisionShape2D` + a visual child (`Rig`, `Sprite2D` or
  `AnimatedSprite2D`) + `Camera2D`. Keep the visual a separate node so it can be scaled and
  mirrored without touching physics.
- Ground: `StaticBody2D` with a `WorldBoundaryShape2D` for flat ground; feet on y = 0.
- Background: a procedural parallax `Node2D` that redraws against the camera (see dino-cartoon's
  `scripts/world/meadow.gd`: layers of `[parallax factor, height, bump amplitude, wavelength,
  colour]`), or `Parallax2D` layers for painted backgrounds. Match its style to the character's
  (same outline weight and palette).

## Movement and animation sync

- Hand-rolled `CharacterBody2D` movement: `move_toward` with separate `accel` and `decel`
  (heavy things don't stop dead), gravity in `_physics_process`, then `move_and_slide()`.
- **Feet never slide.** Every walk/run animation has a known ground speed (units/s at playback
  speed 1). Drive playback from the speed actually achieved:
  `playback_speed = abs(velocity.x) / walk_speed`, so the legs speed up, slow down and stop
  with the body. Store that ground speed as a named constant next to where it's measured.
- **Facing:** art is drawn facing one way (we draw facing left); mirror the visual node with
  `scale.x`, never the physics body. On reversal, flip instantly and zero `velocity.x` so the
  planted feet don't drift backwards.
- State changes (idle ↔ walk) crossfade; don't snap between animations.
- Give anything you'll want to review a scripted mode: `-- --autopilot` on the command line
  (`OS.get_cmdline_user_args()`) plays a fixed sequence of inputs.

## Choosing an art and animation pipeline

| Need | Pipeline | Where it's documented |
|---|---|---|
| fast, no assets (most labs) | art drawn in code with `_draw()` | "Code-drawn art" below |
| static sprites, tiles, icons, UI, concept art | ComfyUI SDXL/FLUX + `sprite_cleanup.py` | [image-generation.md](image-generation.md) |
| animated characters | ComfyUI concept → parts → rig and animation with the **Rigby2D MCP server** → `RigbySkeleton2D` | "Animated characters (Rigby2D MCP)" below + `labs/dino-cartoon/CLAUDE.md` |

Not sprite sheets: AI-generated frames drift off-model, and every new animation costs GPU time.
Draw a character once, then animate it with bones.

Every generated asset follows the asset rules in the root `CLAUDE.md`: raw output in
`assets/_incoming/`, review every image, explicit user approval, a manifest entry. The
project's `ART_STYLE.md` holds the style suffix appended to every prompt. The ComfyUI tools and
workflows live in this skill's `tools/` and `workflows/`.

### Code-drawn art

- Draw in `_draw()` with bold, readable shapes and a small palette; call `queue_redraw()` when
  something animates. Squash/stretch and particles are cheap juice.
- Build nodes and collision shapes in `_ready()` when speed matters more than editability (labs);
  use scenes when it grows.
- Put **tuning knobs at the top** of every script as named constants with a short comment
  (`const JUMP_POWER := 520.0  ## Bigger = higher jumps`), and keep scripts under ~150 lines.

### Animated characters (Rigby2D MCP)

Characters are cut-out rigs made in **Rigby2D** (v0.5.1) and played in Godot by the
`RigbySkeleton2D` GDExtension. The `rigby2d` MCP server (repo root as its root, so `.rigby`
paths are repo-relative, e.g. `labs/dino-cartoon/rigs/dinosaur.rigby`) does the rig work:
PSD import, AutoRig, edits, animation and `export_sprite_sheet` for review. Its tools only load
in a fresh Claude Code session; if they're missing, say so rather than working around it.
Repeatable steps go in a project build script that calls Rigby2D's own handlers, so the whole
rig can be rebuilt from the parts (dino-cartoon: `node tools/build_rig.mjs`).

1. **Concept** with FLUX (`--workflow concept_flux`, style words from `styles.json` or the
   project's `ART_STYLE.md`): strict side profile, every limb separated by gaps, the whole body
   in frame, plain white background. FLUX often draws three-quarter views, so ask for 3+.
   Approve one → `assets/concept/<c>/`.
2. **Parts**: try Kontext isolation first, but for chunky bold-outline characters it fails
   (returns the whole body or nonsense). Then cut parts from the concept with a Pillow script:
   hand-measured cut lines with overlap and feathered edges, flood-fill the near limbs, repaint
   the body behind them, far-side limbs = near limbs darkened. Keep every part on the full
   concept canvas so positions line up. Repaint seams (e.g. extend the neck under the head) so
   outlines never double.
3. **Layered PSD** named in Rigby2D AutoRig's vocabulary (`torso`, `neck`, `head`, `tail`,
   `arm l/r`, `leg l/r`, `foot`/`hand`; far side = `l`, behind the torso) → AutoRig with
   `meshes: 'all'` and IK on the legs.
4. **Fix-ups AutoRig can't do** by editing `project.json` in the `.rigby` zip: feet that keep
   their world angle (`inherit: noRotationOrReflection`), IK bend direction, mesh weights so
   long parts bend out of the body instead of hinging.
5. **Animation as code**: generate keys from a gait phase (planted feet move linearly at ground
   speed; body height from the planted legs; follow-through down neck and tail) with exact
   bezier curves, written straight into the `.rigby`. Report the ground speed and keep IK reach
   under 100 %. For bipeds, base the walk's key poses (contact, low, passing, high) on
   `references/walk_reference.png`.
6. **Export** to Spine-format JSON + atlas for Godot's `RigbySkeleton2D` (GDExtension in
   `addons/rigby2d`); re-export after every rig or animation change.

One build script should rebuild everything from the parts (dino-cartoon: `node tools/build_rig.mjs`).

## Reviewing motion (always look before calling it done)

- Contact sheet of exported frames on white with a ground line and distance ticks, to check
  planted feet and silhouettes (`tools/contact_sheet.py` in dino-cartoon).
- In-engine recording: `godot --path <project> --write-movie <dir>/f.png --fixed-fps 30
  --quit-after 300 -- --autopilot`, then Read a spread of frames.
- Measure, don't eyeball, foot sliding: a planted foot should stay put to within a pixel.
- The quality bar for walks is the 3D walk in `labs/dino-walk`: weight, planted feet, arcs,
  overlap and follow-through.

## Done checklist

- [ ] Runs from its launch config with no errors or new warnings
- [ ] Filtering matches the art (Nearest for pixel art; Linear + mipmaps for painted/scaled)
- [ ] Animation playback tied to real speed; no foot sliding in a recorded check
- [ ] Generated art reviewed, approved and in the manifest (asset rules in the root `CLAUDE.md`)

# Rigging and animating 2D characters (Rigby2D MCP)

Reference for the `2D` skill. Animated 2D characters are cut-out rigs made in **Rigby2D**
(v0.5.1) and played in Godot by the `RigbySkeleton2D` GDExtension. Worked example and decisions:
`labs/dino-cartoon/CLAUDE.md`. The 3D counterpart is `.claude/skills/3D/rigging.md`; keep the
shared principles below in step with it.

Draw a character once, then animate it with bones. No AI-generated frames or sprite sheets:
frames drift off-model and every new animation costs GPU time.

## The Rigby2D MCP server

The `rigby2d` MCP server (repo root as its root, so `.rigby` paths are repo-relative, e.g.
`labs/dino-cartoon/rigs/dinosaur.rigby`) does the rig work: PSD import, AutoRig, edits,
animation and `export_sprite_sheet` for review. Its tools only load in a fresh Claude Code
session; if they're missing, say so rather than working around it. Repeatable steps go in a
project build script that calls Rigby2D's own handlers, so the whole rig can be rebuilt from the
parts (dino-cartoon: `node tools/build_rig.mjs`).

## Pipeline

1. **Concept** with FLUX (`--workflow concept_flux`, see [image-generation.md](image-generation.md);
   style words from `styles.json` or the project's `ART_STYLE.md`): strict side profile, every
   limb separated by gaps, the whole body in frame, plain white background. FLUX often draws
   three-quarter views, so ask for 3+. Approve one → `assets/concept/<c>/`.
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
   long parts (necks, tails) bend out of the body instead of hinging at one joint.
5. **Animation as code** (below), written straight into the `.rigby` with exact bezier curves.
6. **Export** to Spine-format JSON + atlas for Godot's `RigbySkeleton2D` (GDExtension in
   `addons/rigby2d`); re-export after every rig or animation change.

## Animation as code

- **Generate keys from a gait phase** instead of hand-placing them: planted feet move linearly
  backwards at the ground speed, swing feet arc forward, body height follows the planted legs,
  and neck, head and tail lag behind the body (follow-through, overlap).
- **Every cycle has a known ground speed** in pixels/s at playback speed 1. Report it and store
  it as a named constant where the controller reads it (see "Movement and animation sync" in
  `SKILL.md`).
- **In-place loops:** the root doesn't travel; the last key matches the first.
- **IK reach under 100 %** through the whole cycle so knees never snap straight.
- **Key poses for bipeds** (contact, low, passing, high) come from
  [references/walk_reference.png](references/walk_reference.png). Quadrupeds follow the same
  phase logic with diagonal leg pairs.

## In Godot

- The rig is the visual child of the `CharacterBody2D` (`Rig` node), so it can be scaled and
  mirrored with `scale.x` without touching physics.
- Painted rigs drawn scaled down need Linear filtering **with mipmaps**, or thin outlines shimmer.

## Reviewing motion

- **Measure, don't eyeball, foot sliding:** a planted foot stays put to within a pixel.
- **Contact sheet** of exported frames on white with a ground line and distance ticks, to check
  planted feet and silhouettes (`tools/contact_sheet.py` in dino-cartoon).
- **In-engine recording:** `godot --path <project> --write-movie <dir>/f.png --fixed-fps 30
  --quit-after 300 -- --autopilot`, then Read a spread of frames.
- **The quality bar** is the 3D walk in `labs/dino-walk`: weight, planted feet, arcs, overlap and
  follow-through. A 2D walk should hold up next to it.

## Done checklist

- [ ] Rig and animations rebuild from the build script
- [ ] Ground speed of every cycle reported and used by the controller; IK reach under 100 %
- [ ] No foot sliding, measured in a recorded check
- [ ] Manifest entry with `rig` and `animations`, `pending_review` until the user approves

# Rigging and animating 3D characters (Blender MCP)

Reference for the `3D` skill. Animated 3D characters are modelled, rigged and animated in Blender
through the Blender MCP server and exported to glTF; Godot only plays them back. Worked example:
`labs/dino-walk`, the walk quality bar. The 2D counterpart is `.claude/skills/2D/rigging.md`;
keep the shared principles below in step with it.

General model rules (Blender MCP basics, baked textures, `.glb` export, `assets/source/`) are in
"Models (Blender MCP)" in `SKILL.md`.

## Pipeline

1. **Body:** a clean low/mid-poly mesh (dino-walk used a skin-modifier body) with procedural
   materials **baked** to image textures (2048 px colour + normal), because procedural Blender
   shaders don't export. Use `look` often while building.
2. **Armature** with clear bone names and Blender's side suffixes: `root`, `body`, `neck1..n`,
   `head`, `tail1..n`, `thigh/shin/foot.L/R`, `upperarm/forearm/hand.L/R`. Parent the mesh with
   automatic weights, then fix weights so necks and tails bend smoothly through several bones
   instead of hinging at one joint. IK on the legs.
3. **Animation as code** (below), generated with `execute_blender_code`. Save the bpy script
   (e.g. next to the `.blend` in `assets/source/`) so the rig and its cycles can be rebuilt.
4. **Export** with the model rules: `.glb` to `assets/models/<name>/`, real-world scale, facing
   −Z, `.blend` + baked textures in `assets/source/`. The manifest entry adds `rig` (armature
   name or bone list) and `animations` (names + ground speeds).

## Animation as code

- **Generate keys from a gait phase** instead of hand-placing them: planted feet move linearly
  backwards at the ground speed, swing feet arc forward, body height follows the planted legs,
  and neck, head and tail lag behind the body (follow-through, overlap).
- **Every cycle has a known ground speed** in m/s at playback speed 1. Report it and store it as
  a named constant where the controller reads it (see "Characters and control" in `SKILL.md`).
- **In-place loops:** the root doesn't travel; keyed from frame 0 (slide the action to t = 0),
  the last key matches the first, 24 fps, smooth F-curves rather than dense baked keys.
- Name actions `<Character>_<Action>` (`Dino_Walk`).
- **IK reach under 100 %** through the whole cycle so knees never snap straight.
- **Key poses for bipeds** (contact, low, passing, high) come from the 2D skill's
  [walk reference](../2D/references/walk_reference.png). Quadrupeds follow the same phase logic
  with diagonal leg pairs.

## In Godot

- Instance the `.glb` inside a character scene (`scenes/<name>/<name>.tscn`); don't edit the
  imported scene.
- Find the `AnimationPlayer` in the instance, set the loop mode in code, and play the walk at
  `speed_scale = actual_ground_speed / walk_speed`.

## Reviewing motion

- **Measure, don't eyeball, foot sliding:** a planted foot stays put to within a centimetre.
- **Recording:** `godot --path <project> --write-movie <dir>/f.png --fixed-fps 30
  --quit-after 300`, then Read a spread of frames. Check from the side for planted feet and from
  behind for weight shift.
- **The quality bar** is `labs/dino-walk`: weight, planted feet, arcs, overlap and follow-through.

## Done checklist

- [ ] Rig and cycles rebuild from the saved script / `.blend`
- [ ] Ground speed of every cycle reported and used by the controller; IK reach under 100 %
- [ ] No foot sliding, measured in a recorded check
- [ ] Manifest entry with `rig` and `animations`, `pending_review` until the user approves

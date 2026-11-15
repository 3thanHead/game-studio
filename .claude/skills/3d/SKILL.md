---
name: 3d
description: Development standards for 3D Godot 4.7 projects in this repo (labs or studio) - project and renderer settings, lighting and environment, models and animated characters made, rigged and animated in Blender through the Blender MCP server and exported to glTF, character controllers with animation synced to ground speed, AI "brains" and navigation, cameras, and performant scenery (MultiMesh grass, shaders). Use whenever building or changing anything 3D: a 3D game or lab, a 3D model or character, a rig or skeleton in 3D, a 3D animation, a 3D level or environment, or 3D shaders.
---

# 3D development standards

How we build 3D in Godot 4.7, distilled from our labs (most of all `labs/dino-walk`, the walk
quality bar). These are technical standards; combine them with `labs` (experiments) or `studio`
(games meant to ship), which decide how much rigour and asset tracking a project needs.

## Project settings

- Viewport 1280×720, `aspect="expand"`, vsync on.
- Renderer: `Forward Plus` when lighting, shadows or shaders are the point (anything that should
  look good); `GL Compatibility` for quick labs with primitive meshes.
- Physics: `3d/physics_engine="Jolt Physics"`.
- Forward+ quality defaults: `msaa_3d=2`, directional shadow size 8192, soft shadow filter
  quality 3.
- Units are metres; +Y up; characters face **−Z** (Godot's forward).
- Input actions in `project.godot`: `move_forward/back/left/right`, `run`, plus gamepad
  bindings next to the keys.

## Lighting and environment (the dino-walk look)

- `WorldEnvironment` with a `ProceduralSkyMaterial` sky, sky ambient and reflections,
  ACES tonemapping, SSAO, a little glow, and fog with aerial perspective for depth
  (`fog_density` ~0.006, `fog_aerial_perspective` ~0.6). Slight saturation boost is fine.
- One `DirectionalLight3D` sun with shadows.
- Write the look down in the project's `ART_STYLE.md` (palette, lighting mood) so new props match.

## Quick 3D without assets

For labs, primitive meshes (`BoxMesh`, `CapsuleMesh`, `SphereMesh`...) with
`StandardMaterial3D` colours, built in `_ready()`, are the fast default. Put **tuning knobs at the
top** of every script as named constants with a short comment, and keep scripts under ~150 lines.
Move to real models (below) when the look or the animation is part of the question.

## Models and animated characters (Blender MCP)

Every 3D model and character is made in Blender through the Blender MCP server (`execute_blender_code`
runs bpy in the user's live Blender, `look` shows the result), rigged and animated there, and
exported to glTF. Godot only plays it back.

1. Start with `get_addon_status` and `get_scene_info`, and use `look` to see the work often.
   Prefer existing libraries (`search_assets` → `import_asset`) for props; build characters
   with `execute_blender_code`, or `generate_3d` for a one-off object (costs credits; one
   object, never a whole scene).
2. **Characters:** a clean low/mid-poly body (dino-walk used a skin-modifier body), an armature
   with clear bone names (`root`, `body`, `neck1..n`, `head`, `tail1..n`, `thigh/shin/foot.L/R`,
   `upperarm/forearm/hand.L/R`), procedural materials **baked** to image textures (2048 px
   colour + normal) because procedural Blender shaders don't export.
3. **Animations:** in-place loops (root doesn't travel), keyed from frame 0 (slide the action
   to t = 0), named `<Character>_<Action>` (e.g. `Dino_Walk`), 24 fps. Note the ground speed the
   cycle was made for (m/s at playback speed 1).
4. **Export:** glTF binary (`.glb`) to `assets/models/<name>/`, scaled to real-world size and
   rotated so the character faces −Z. Keep the `.blend` and baked textures in `assets/source/`
   (it has a `.gdignore`, so Godot doesn't import it) for re-export.
5. Manifest entry (`source: "hand-made"`, `tool`, `source_file`, `rig`, `animations`,
   `export` notes) with `status: pending_review` until the user approves the model.
6. Don't wrap models in Godot by editing the imported scene: instance the `.glb` inside a
   character scene (`scenes/<name>/<name>.tscn`) and add collision, scripts and agents there.

## Characters and control

- `CharacterBody3D` → instanced model + `CollisionShape3D` (a simple box/capsule) +
  `NavigationAgent3D` if it moves on its own + "brain" nodes. Set `floor_snap_length` so it
  hugs slopes.
- **Body vs brains:** the body script only knows how to move toward a `desired_direction`
  (length = throttle) with a `speed_multiplier`. Separate brain nodes set those:
  `PlayerBrain` (input relative to the camera's flattened basis) and an AI brain
  (`WanderBrain`: random destinations on the navmesh via `NavigationAgent3D`). Touching the
  controls takes over from the AI; a key (Tab) toggles autopilot.
- **Big-animal movement:** turn at a limited rate (`turn_speed` rad/s), slow down for sharp
  turns so it swings round instead of pivoting, accelerate with `move_toward`.
- **Feet never slide:** play the walk at `speed_scale = actual_ground_speed / walk_speed`,
  where actual ground speed is measured from `velocity` after `move_and_slide()`, so the legs
  stop when the body is blocked. Set the loop mode on the animation in code.

## Camera

- Third-person orbit rig: a `Node3D` that follows the target with smoothing
  (`follow_sharpness`), mouse-drag orbit with clamped pitch, scroll zoom with min/max distance.
- Put the `Camera3D` on a `SpringArm3D` with a small sphere shape so it pulls in front of trees
  and rocks, and exclude the target's own collider from the arm.

## Levels and scenery

- Props as their own scenes in `scenes/props/` (`tree_conifer.tscn`, `rock.tscn`, ...),
  instanced into the level.
- Walkable space: put ground and obstacles under a `NavigationRegion3D` and bake at runtime
  (`bake_navigation_mesh(true)` in the level script); AI waits for `bake_finished`.
- Dense vegetation: one `MultiMeshInstance3D` (single draw call) filled by a script with a
  **seeded** RNG so the scene looks the same every run, with keep-out circles (ponds, paths).
- Shaders in `shaders/`, one per material idea, with a comment saying what it does: grass
  (root-to-tip gradient, travelling wind, `cull_disabled`), ground (noise-mixed colours),
  water (scrolling normal ripples, fresnel). Expose colours as `source_color` uniforms.
- An on-screen HUD label with the controls and current mode.

## Performance

- Check frame time with dense scenery before adding more (dino-walk renders 45k grass clumps;
  recording a movie of it runs well below real time, so measure normal play separately).
- Prefer MultiMesh, LOD and simple collision shapes over many individual nodes and mesh
  colliders.

## Reviewing

- Record frames: `godot --path <project> --write-movie <dir>/f.png --fixed-fps 30
  --quit-after 300`, then Read a spread of them.
- Check walks from the side for planted feet and from behind for weight shift; compare with
  `labs/dino-walk` as the quality bar.

## Done checklist

- [ ] Runs from its launch config with no errors or new warnings
- [ ] Model faces −Z at real-world scale; `.blend` + textures in `assets/source/`; manifest entry
- [ ] Animation playback tied to real ground speed; no foot sliding in a recorded check
- [ ] Frame time checked with the full scenery

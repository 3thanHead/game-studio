---
name: family-demo
description: Build or extend a short, kid-friendly Godot 4.7 demo game (2D or 3D) for a parent and child to make together. Each demo is a quick sequence of "beats", and each beat shows off one gameplay mechanic or physics idea (jumping, swinging ropes, bouncing, gravity, momentum). Use for Pip's Platformer, Pip's 3D Adventure, Plunger Chicken, or any new "let's make a fun demo" request.
---

# Family Demo Games

This is for fun projects my son and I build together. The goal is a demo you can play in
**2–5 minutes**: a short run of beats, each teaching or showing off one idea, and a
happy ending. A demo that's playful and easy to tinker with beats one that's polished.

Existing examples to copy from: `games/pips-platformer/` (2D platformer), `games/pips-3d-adventure/`, `games/plunger-chicken/`,
`games/plunger-chicken-3d/`.

## How we work

1. **Pick the idea together.** Start by asking: 2D or 3D? Who's the hero? What's the one
   silly or cool mechanic? Offer 2–3 fun suggestions if we're stuck.
2. **Plan the beats.** Write a short list (3–6 beats) before coding, e.g.
   1. Walk & jump (learn controls)
   2. Bouncy mushrooms (restitution / bounce)
   3. Rope swing (pendulum / joints)
   4. Rolling boulder (rigid body momentum)
   5. Goal + celebration
3. **Build one beat at a time** and make sure it runs before starting the next. Each beat
   should be playable by itself.
4. **Explain as you go**, in words a kid can follow: what the physics idea is ("gravity pulls
   you down a little more every frame") and which number to change to see it work differently.

## Project setup

- Scaffold it: `py tools/new_project.py <demo-name> --title "<Demo Name>" --kind family-2d`
  (or `family-3d`). This creates the files below and the launch config.
- New folder under `games/`: `games/<demo-name>/`
- `project.godot`: Godot 4.7, `run/main_scene="res://scenes/main.tscn"`
  - 2D: `GL Compatibility` renderer
  - 3D: `GL Compatibility` by default, `Forward Plus` only when lighting/shadows are the point
- Layout:
  ```
  <demo-name>/
    project.godot
    icon.svg
    scenes/main.tscn      # small; main.gd builds most of the level in code
    scripts/*.gd          # one script per thing: player.gd, goal.gd, coin.gd ...
  ```
- Add a `"Run <Demo Name>"` config to `.vscode/launch.json` (copy an existing entry).

## Code style (kid-tweakable)

- **Tuning knobs at the top** of every script as named constants with a friendly comment:
  ```gdscript
  const JUMP_POWER := 520.0   ## Bigger = higher jumps. Try 900!
  const GRAVITY := 1400.0     ## Smaller = floaty moon jumps
  ```
- **Art made in code** (`_draw()` in 2D, primitive meshes + `StandardMaterial3D` in 3D),
  so there are no asset files to manage. Bright, cheerful colors.
- Build nodes and collision shapes in `_ready()`, the way the existing projects do.
- Keep scripts short (under about 150 lines). Split them up when they get longer.
- Use physics engine features when the beat is *about* physics (`RigidBody2D/3D`,
  `PinJoint`, `PhysicsMaterial.bounce`); use a hand-rolled `CharacterBody` for the player.
- Juice is cheap and fun: squash/stretch, particles, screen shake, a little sound from `sfx.gd`.

## Physics ideas menu

Gravity & jumping · bounce/restitution · friction & ice · momentum & pushing boxes ·
pendulum/rope swing · springs & launchers · buoyancy/water · wind zones · conveyor belts ·
moving platforms · low-gravity zone · magnets/attraction · chain reactions (dominoes) ·
grappling/plunger hook.

## Done checklist

- [ ] Runs from VS Code launch config with no errors
- [ ] Every beat is reachable and finishable; fall = respawn at checkpoint (never stuck)
- [ ] Clear goal + celebration at the end
- [ ] Controls shown on screen at the start
- [ ] Tell us 2–3 constants to try changing together

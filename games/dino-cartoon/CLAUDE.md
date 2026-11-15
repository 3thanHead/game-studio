# Dino Cartoon — 2D rigged dinosaur (Rigby2D pipeline)

Goal: a user-controlled side-view cartoon sauropod in Godot 4.7 whose walk flows like traditional
animation (weight, planted feet, arcs, overlap/follow-through). The quality bar is the 3D dinosaur's
walk in `../dino-walk`.

## Decisions (2026-11-14)
- Art: ComfyUI concept → FLUX Kontext part cut-outs (same flow as the `rigged-characters` skill), style
  in `ART_STYLE.md`: **thick bold black outlines, flat cartoon colours**. No Blender renders for 2D.
- Rig + animation: **Rigby2D** (v0.5.1, Apache-2.0/MIT). MCP server registered as `rigby2d`
  (`node C:\Users\ethan\tools\rigby2d\src\mcp\server.js --root <repo root>`).
  Its tools load only in a fresh Claude Code session.
- Godot runtime: `addons/rigby2d` (GDExtension, SHA-256 verified against the v0.5.1 release),
  node `RigbySkeleton2D` (`skeleton_file` .skel/.json + `atlas_file` .atlas). Confirmed loading in 4.7.2.

## Pipeline
1. Concept: candidates in `assets/_incoming/dinosaur_concept_*.png`. Approved one →
   `assets/concept/dinosaur/dinosaur_concept.png` (needs the user's OK).
2. Parts (Kontext, magenta key; `rigkit.soft_matte` from the rigged-characters skill for matting):
   `head`, `neck`, `torso` (body only), `tail`, `front_leg`, `hind_leg` (one of each leg; reuse for near and far, far tinted darker).
   Approved parts → `assets/characters/dinosaur/parts/`.
   **Done 2026-11-14 — parts are CUT FROM THE CONCEPT, not generated.** Kontext failed on this
   concept for everything but the head (returned the whole dino, a ball, boot shapes; also with
   leg crops as input and with "remove the legs"). `tools/cut_parts.py` (Pillow only, ~1 s) cuts
   head/neck/torso/tail along hand-measured cut lines with overlaps + feathered edges, flood-fills
   the near legs, repaints the body behind them (belly band model) and closes the belly outline;
   far legs = near legs darkened and shifted back. All parts are full 1024² canvases in concept
   coordinates. Re-run it if the geometry constants change, then re-run the PSD step.
3. **Done:** `node tools/make_psd.mjs` → `rigs/dinosaur.psd` (verified through Rigby2D's own
   `importPsd`: 8 slots, pixels identical). Layered PSD for AutoRig (`tools/` node script using Rigby2D's bundled `ag-psd`), layers placed
   as in the concept and named in AutoRig's vocabulary: `torso`, `neck`, `head`, `tail`,
   `arm l` / `arm r` (front legs), `leg l` / `leg r` (hind legs). Far-side = `l` (behind the torso).
4. **Done 2026-11-14.** `node tools/build_rig.mjs` rebuilds everything from the parts in one go:
   `make_psd.mjs` (feet split into their own `foot`/`hand` layers: feathered top over the column,
   leg layer runs ~30 px under the foot) -> AutoRig (via Rigby2D's own MCP handler; 23 bones, IK on
   all four legs) -> `fix_rig.mjs` -> `make_anims.mjs`. `fix_rig.mjs` does what the MCP/script API
   can't (it edits `project.json` inside the .rigby zip): foot/hand bones `inherit:
   noRotationOrReflection` (toe pads stay level; rotation rebased to world) and IK `bendPositive`
   so every knee/wrist points forward (elephant-style).
5. **Done.** `tools/make_anims.mjs` writes `walk` (1.4 s) and `idle` (3.2 s) straight into the
   .rigby: every channel is a function of gait phase, keyed at breakpoints with **exact Hermite→bezier
   curves** (per-component `beziers`). Lateral sequence (hind L 0, fore L .25, hind R .5, fore R .75),
   duty 0.64, half-stride 70. Planted ankles move linearly at ground speed (no sliding, verified in
   Godot: a planted ankle stays put to 0.01 px). **Body height is derived from the planted legs**
   (inverted pendulum at `ext` = 97.8 % leg length) + a contact dip; chest pitch from the front legs;
   neck partially cancels chest pitch and lags it; head counter-rotates; tail drags hip velocity
   down the chain. Reach report must stay < 100 %. Setup geometry is read from the rig.
   Ground speed **156.25 units/s** at speed 1 (`WALK_UNITS_PER_SEC` in `scripts/dino/dino.gd`).
6. Review: `export_sprite_sheet` (json, grid, trim false) into `rigs/_review/` then
   `py tools/contact_sheet.py rigs/_review/walk 156.25 0.3 4` (white bg, ground line + ticks).
   In-engine: `godot --path . --write-movie rigs/_review/movie/f.png --fixed-fps 30 --quit-after 480 -- --autopilot`.
7. **Done.** `node tools/export_godot.mjs` → `assets/characters/dinosaur/rig/` (`dinosaur.json` 4.3,
   `dinosaur.atlas` with one page per part, part PNGs). Re-run after any rig/anim change.
8. **Done.** `scenes/main.tscn`: `Dino` CharacterBody2D (`scripts/dino/dino.gd`: A/D or arrows, Shift
   hurry ×1.7, accel/decel, playback speed = real speed / walk speed, idle↔walk crossfades,
   squash-through turn; `-- --autopilot` scripted demo) + `scripts/world/meadow.gd` procedural parallax
   meadow (flat fills, bold outlines). Rig scale 0.34.

9. **Done 2026-11-14 — turn.** Reversing plays `turn` (0.5 s, symmetric): root x-scale follows
   |cos| of the turn angle down to 0.22, neck straightens and slides over the body centre (pose
   centred on x = 0 at T/2), head swaps side -> `head_threequarter` -> `head_front` (alternate
   attachments of the `head` slot; Kontext edits of the side head, cleaned by
   `tools/clean_head_views.py`, manifest `pending_review`), neck/head counter-scaled, small hop.
   **Not used in-game (user preference, 2026-11-14): `scripts/dino/dino.gd` faces the other way
   instantly on reversal (rig mirrored, velocity reset so the feet never slide backwards).**
   Preview: `py tools/turn_sheet.py rigs/_review/turn` (second half mirrored like Godot).
   Full-body turn drawings failed: Kontext keeps the side view, FLUX t2i goes off-model.
10. Neck under the head is repainted (`extend_neck` in cut_parts.py) so the chin line never doubles;
   rig textures use mipmaps (atlas `MipMapLinearLinear`, `importer_defaults` in project.godot) to
   stop thin-line shimmer when scaled down.

Fixed 2026-11-14 (cut_parts.py): eye white was keyed out with the white background (now only
border-connected white is background); head fades into the neck over 36 px (smoothstep) instead of
14; chest notch above the near front leg refilled from surrounding colours + mode filter.
AutoRig now runs with `meshes: 'all'`; fix_rig.mjs re-weights the neck mesh (base 100 % chest, fading
to 100 % neck at 200 units) so the neck bends out of the body instead of hinging with a visible step.
Known nits: faint tone seams in the repainted belly yellow; far legs (darkened copies) read as dark
wedges when their foot tilts behind a near leg.

House rules from `studio-assets` apply: `_incoming/` is never referenced by scenes, manifest entries
for approved assets, explicit user approval before promoting art.

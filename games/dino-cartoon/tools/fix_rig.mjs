// Post-AutoRig fix-ups for rigs/dinosaur.rigby that the MCP tools can't make (bone inherit modes,
// IK bend direction). Run after every `autorig`:  node tools/fix_rig.mjs
//  - foot_*/hand_* ignore the shin's rotation, so toe pads stay level while the leg swings
//    (toe-off / heel-strike tilts are keyed in the animation instead).
//  - IK bend: the joint of every leg points forward (-x, the dino faces left), elephant-style.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const RIGBY = 'C:/Users/ethan/tools/rigby2d';
const { unzipSync, zipSync, strFromU8, strToU8 } = await import(pathToFileURL(`${RIGBY}/node_modules/fflate/esm/index.mjs`).href);

const PROJ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const file = path.join(PROJ, process.argv[2] || 'rigs/dinosaur.rigby');

const LEVEL_BONES = ['foot_l', 'foot_r', 'hand_l', 'hand_r'];
const BEND_POSITIVE = { ik_hand_l: true, ik_hand_r: true, ik_foot_l: true, ik_foot_r: true };

const files = unzipSync(new Uint8Array(fs.readFileSync(file)));
const proj = JSON.parse(strFromU8(files['project.json']));
// Without parent rotation, a bone's local rotation becomes its world rotation: rebase it to the
// chain's world angle so the setup pose is unchanged. (Idempotent: skips bones already fixed.)
const worldRot = (i) => (i == null ? 0 : proj.bones[i].rotation + worldRot(proj.bones[i].parent));
for (const b of proj.bones) {
  if (!LEVEL_BONES.includes(b.name) || b.inherit === 'noRotationOrReflection') continue;
  b.rotation = worldRot(b.parent) + b.rotation;
  b.inherit = 'noRotationOrReflection';
}
for (const c of proj.ik) if (c.name in BEND_POSITIVE) c.bendPositive = BEND_POSITIVE[c.name];

// Neck: AutoRig (meshes: 'all') makes it a mesh bound only to the neck bone, so it hinges rigidly
// on the chest and its outline steps against the body's at the join. Bind its base to the chest
// instead, fading to the neck bone further up: the base moves exactly with the body and the neck
// bends smoothly out of it. Weighted vertices are stored once per bone, in that bone's space.
const world = (i) => {                      // setup world transform (rotation + translation, no scale)
  const b = proj.bones[i];
  const r = (b.rotation * Math.PI) / 180;
  if (b.parent == null) return { x: b.x, y: b.y, r };
  const p = world(b.parent);
  return { x: p.x + b.x * Math.cos(p.r) - b.y * Math.sin(p.r), y: p.y + b.x * Math.sin(p.r) + b.y * Math.cos(p.r), r: p.r + r };
};
const toWorld = (w, x, y) => [w.x + x * Math.cos(w.r) - y * Math.sin(w.r), w.y + x * Math.sin(w.r) + y * Math.cos(w.r)];
const toLocal = (w, X, Y) => { const dx = X - w.x, dy = Y - w.y; return [dx * Math.cos(w.r) + dy * Math.sin(w.r), -dx * Math.sin(w.r) + dy * Math.cos(w.r)]; };
const NECK_PIN = [20, 200];                 // along the neck (units): fully chest below, fully neck above
const neckSlot = proj.slots.find((s) => s.name === 'neck');
const neckAtt = neckSlot?.attachments.find((a) => a.name === 'neck');
if (neckAtt?.vertices) {
  const iNeck = proj.bones.findIndex((b) => b.name === 'neck'), iChest = proj.bones.findIndex((b) => b.name === 'chest');
  const wn = world(iNeck), wc = world(iChest);
  neckAtt.weights = [];
  for (let i = 0; i < neckAtt.vertices.length; i += 2) {
    const [vx, vy] = [neckAtt.vertices[i], neckAtt.vertices[i + 1]];
    const u = Math.min(1, Math.max(0, (vx - NECK_PIN[0]) / (NECK_PIN[1] - NECK_PIN[0])));
    const toNeck = u * u * (3 - 2 * u);
    const [X, Y] = toWorld(wn, vx, vy);
    const [cx, cy] = toLocal(wc, X, Y);
    const infl = [];
    if (toNeck < 1) infl.push({ bone: iChest, x: cx, y: cy, weight: 1 - toNeck });
    if (toNeck > 0) infl.push({ bone: iNeck, x: vx, y: vy, weight: toNeck });
    neckAtt.weights.push(infl);
  }
  delete neckAtt.vertices;
}

// Turn heads: AutoRig gives each head layer its own slot; fold them into the `head` slot as
// alternate attachments (the `turn` animation switches between them). Run before any animation
// exists, since it removes slots.
const headSlot = proj.slots.find((s) => s.name === 'head');
for (const alt of ['head_threequarter', 'head_front']) {
  const i = proj.slots.findIndex((s) => s.name === alt);
  if (i < 0) continue;
  headSlot.attachments.push(...proj.slots[i].attachments);
  proj.slots.splice(i, 1);
}
files['project.json'] = strToU8(JSON.stringify(proj, null, 2));
fs.writeFileSync(file, zipSync(files));
console.log('fixed', file);

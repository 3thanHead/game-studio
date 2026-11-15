// Build the layered PSD for Rigby2D AutoRig from the approved dinosaur parts.
// Each part PNG is a full concept-sized canvas; layers are cropped to their opaque bounds and
// placed at the same position, named in AutoRig's vocabulary. Bottom-most layer first.
// Usage: node tools/make_psd.mjs   ->  rigs/dinosaur.psd
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const RIGBY = 'C:/Users/ethan/tools/rigby2d';
const { writePsd } = await import(pathToFileURL(`${RIGBY}/node_modules/ag-psd/dist/index.js`).href);
const { decodePng } = await import(pathToFileURL(`${RIGBY}/src/mcp/png.js`).href);

const PROJ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const PARTS = path.join(PROJ, 'assets/characters/dinosaur/parts');
// [file, layer name]; far side = l (behind the torso), near side = r.
const ORDER = [
  ['leg_l', 'leg l'], ['arm_l', 'arm l'], ['tail', 'tail'], ['neck', 'neck'],
  ['torso', 'torso'], ['head', 'head'], ['head_threequarter', 'head_threequarter'], ['head_front', 'head_front'],
  ['leg_r', 'leg r'], ['arm_r', 'arm r'],
];

// Feet get their own layer (AutoRig -> foot/hand bone) so the toe pad can stay level while the
// shin swings. Foot layer = rows from `top` down, alpha feathered over FEATHER rows so it blends
// into the column; the leg layer keeps rows above `legEnd` and runs on underneath the foot.
// Rows measured on the near legs (far legs are x-shifted copies, same rows).
const FEET = {
  arm_l: { foot: 'hand l', top: 890, legEnd: 922 }, arm_r: { foot: 'hand r', top: 890, legEnd: 922 },
  leg_l: { foot: 'foot l', top: 895, legEnd: 926 }, leg_r: { foot: 'foot r', top: 895, legEnd: 926 },
};
const FEATHER = 12;

function rowsCut(img, keep) {           // keep(y) -> alpha multiplier 0..1
  const out = { width: img.width, height: img.height, data: new Uint8ClampedArray(img.data) };
  for (let y = 0; y < img.height; y++) {
    const k = keep(y);
    if (k >= 1) continue;
    for (let x = 0; x < img.width; x++) { const i = (y * img.width + x) * 4 + 3; out.data[i] = Math.round(out.data[i] * k); }
  }
  return out;
}

const layers = [];
for (const [file, name] of ORDER) {
  const img = decodePng(fs.readFileSync(path.join(PARTS, `${file}.png`)));
  const f = FEET[file];
  if (!f) { layers.push([name, img]); continue; }
  layers.push([name, rowsCut(img, (y) => (y < f.legEnd ? 1 : 0))]);
  layers.push([f.foot, rowsCut(img, (y) => Math.max(0, Math.min(1, (y - f.top) / FEATHER)))]);
}

let W = 0, H = 0;
const children = [];
for (const [name, img] of layers) {
  W = img.width; H = img.height;
  let x0 = W, y0 = H, x1 = -1, y1 = -1;
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    if (img.data[(y * W + x) * 4 + 3]) { x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x); y1 = Math.max(y1, y); }
  }
  const w = x1 - x0 + 1, h = y1 - y0 + 1;
  const data = new Uint8ClampedArray(w * h * 4);
  for (let y = 0; y < h; y++) {
    const src = ((y + y0) * W + x0) * 4;
    data.set(img.data.subarray(src, src + w * 4), y * w * 4);
  }
  children.push({ name, left: x0, top: y0, right: x1 + 1, bottom: y1 + 1, imageData: { width: w, height: h, data } });
  console.log(`${name.padEnd(6)} ${x0},${y0} ${w}x${h}`);
}

const out = path.join(PROJ, 'rigs/dinosaur.psd');
fs.writeFileSync(out, Buffer.from(writePsd({ width: W, height: H, children }, { generateThumbnail: false, noBackground: true })));
console.log('wrote', out);

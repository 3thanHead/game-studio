// Export the rig for Godot's RigbySkeleton2D:  node tools/export_godot.mjs
//   rigs/dinosaur.rigby -> assets/characters/dinosaur/rig/{dinosaur.json, dinosaur.atlas, <part>.png}
// The MCP export writes skeleton data only, so the atlas is written here: one page per part image
// (12 small pages; trivial for Godot), each region named like its attachment.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const RIGBY = 'C:/Users/ethan/tools/rigby2d';
const { unzipSync, strFromU8 } = await import(pathToFileURL(`${RIGBY}/node_modules/fflate/esm/index.mjs`).href);
const { decodePng } = await import(pathToFileURL(`${RIGBY}/src/mcp/png.js`).href);
const { Workspace, createTools } = await import(pathToFileURL(`${RIGBY}/src/mcp/tools.js`).href);

const PROJ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const SRC = 'rigs/dinosaur.rigby';
const OUT = 'assets/characters/dinosaur/rig';
fs.mkdirSync(path.join(PROJ, OUT), { recursive: true });

const files = unzipSync(new Uint8Array(fs.readFileSync(path.join(PROJ, SRC))));
const lines = [];
for (const [name, bytes] of Object.entries(files)) {
  if (!name.startsWith('images/') || !name.endsWith('.png')) continue;
  const region = name.slice('images/'.length, -4);            // attachment name, e.g. "leg l"
  const page = `${region.replace(/\s+/g, '_')}.png`;
  fs.writeFileSync(path.join(PROJ, OUT, page), bytes);
  const { width, height } = decodePng(Buffer.from(bytes));
  lines.push(page, `\tsize: ${width},${height}`, '\tfilter: MipMapLinearLinear,Linear', region, `\tbounds: 0,0,${width},${height}`, '');
}
fs.writeFileSync(path.join(PROJ, OUT, 'dinosaur.atlas'), lines.join('\n'));

const ws = await Workspace.open([PROJ]);
const convert = createTools(ws).find((t) => t.name === 'convert_project');
const r = await convert.handler({ input: SRC, output: `${OUT}/dinosaur.json`, overwrite: true });
const proj = JSON.parse(strFromU8(files['project.json']));
console.log(`atlas: ${lines.filter((l) => l.endsWith('.png')).length} pages; skeleton ${r.bytes ?? ''} bytes; animations: ${proj.animations.map((a) => a.name).join(', ')}`);

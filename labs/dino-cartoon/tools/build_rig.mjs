// One-command rig rebuild:  node tools/build_rig.mjs
//   parts PNGs -> rigs/dinosaur.psd (make_psd) -> AutoRig -> rigs/dinosaur.rigby
//   -> fix_rig (level feet, knee bend) -> make_anims (walk, idle) -> export_godot (json + atlas)
// AutoRig is called through Rigby2D's own MCP tool handler, same as the `autorig` MCP tool.
import { execFileSync } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const RIGBY = 'C:/Users/ethan/tools/rigby2d';
const PROJ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const node = (script) => execFileSync(process.execPath, [path.join(PROJ, 'tools', script)], { stdio: 'inherit' });

node('make_psd.mjs');
const { Workspace } = await import(pathToFileURL(`${RIGBY}/src/mcp/tools.js`).href);
const { createRiggingTools } = await import(pathToFileURL(`${RIGBY}/src/mcp/rigging.js`).href);
const ws = await Workspace.open([PROJ]);
const autorig = createRiggingTools(ws).find((t) => t.name === 'autorig');
const report = await autorig.handler({ psd_file: 'rigs/dinosaur.psd', output: 'rigs/dinosaur.rigby', overwrite: true, meshes: 'all', ik: true });
console.log('autorig:', report.bones.length, 'bones, IK', report.ik.join(' '), report.warnings.length ? `warnings: ${report.warnings}` : '');
node('fix_rig.mjs');
node('make_anims.mjs');
node('export_godot.mjs');

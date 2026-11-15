// Writes the dinosaur's `walk` and `idle` animations into rigs/dinosaur.rigby (replacing any with
// those names; other animations are kept). Run after fix_rig.mjs:  node tools/make_anims.mjs
//
// Every channel is a smooth function of time. It is keyed at its breakpoints (contact, lift-off,
// extremes), and each segment gets a bezier curve built from the function's own tangents
// (cubic Hermite -> bezier). The curves are smooth, with few keys and exact contacts. Planted
// feet move in an exactly straight line at ground speed, so there is no foot sliding.
//
// Body height is not hand-keyed: the hip rides as high as the planted hind legs allow and the
// shoulders as high as the planted front legs allow (inverted pendulum), so stance legs stay
// column-straight like a sauropod's. A cartoon weight-dip after each contact is added on top.
//
// Conventions: the dino faces LEFT (-x is forward), Y is up, values are offsets from the setup
// pose (rotate: degrees added; translate: units added). Ground speed in skeleton units/s is
// printed; Godot syncs playback speed to it.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const RIGBY = 'C:/Users/ethan/tools/rigby2d';
const { unzipSync, zipSync, strFromU8, strToU8 } = await import(pathToFileURL(`${RIGBY}/node_modules/fflate/esm/index.mjs`).href);
const PROJ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const FILE = path.join(PROJ, 'rigs/dinosaur.rigby');

// ---------------------------------------------------------------- walk parameters
const W = {
  T: 1.4,            // cycle length (s)
  duty: 0.64,        // fraction of the cycle each foot is planted
  halfStride: 70,    // planted foot travels from -halfStride to +halfStride around its centre
  ext: 0.978,        // planted legs at this fraction of full length (1 = locked straight)
  contactDip: 4,     // extra body dip just after each contact (weight landing)
  roll: 12,          // toe-off: heel lifts (deg) at the end of stance
  rollStart: 0.10,   // ...starting this fraction of the cycle before lift-off
  toeLift: 14,       // peak toe-pad tilt in early swing (deg)
  reach: -8,         // toes up before heel strike (deg)
  toeLen: 84,        // ankle -> toe contact (units): ankle rises as the heel rolls up
  neckLag: 0.07, neckGain: 0.9, neckHold: 0.6, headSteady: 0.8, neckSway: 1.5,   // neckHold: share of the chest pitch the neck cancels
  tail: [[3, 0.05], [4, 0.10], [5.5, 0.16]],   // [amplitude deg, lag in cycles] per tail bone
  tailSway: 2,
};
// Each foot: phase of contact (lateral sequence hind L, fore L, hind R, fore R), centre of the
// planted path relative to straight below the hip/shoulder (- = forward), swing height.
const FEET = {
  ik_foot_l: { bone: 'foot_l', phase: 0.00, centre: -8, lift: 40 },
  ik_hand_l: { bone: 'hand_l', phase: 0.25, centre: -4, lift: 36 },
  ik_foot_r: { bone: 'foot_r', phase: 0.50, centre: -8, lift: 40 },
  ik_hand_r: { bone: 'hand_r', phase: 0.75, centre: -4, lift: 36 },
};
// Setup-pose world positions read from the rig: limb top joint, ankle (IK target), limb length.
const files = unzipSync(new Uint8Array(fs.readFileSync(FILE)));
const proj = JSON.parse(strFromU8(files['project.json']));
const index = Object.fromEntries(proj.bones.map((b, i) => [b.name, i]));
const worldOf = (i) => {                    // rotation + translation chain (the rig has no setup scale)
  const b = proj.bones[i];
  if (b.parent == null) return { x: b.x, y: b.y, r: b.rotation };
  const p = worldOf(b.parent), a = (p.r * Math.PI) / 180;
  return { x: p.x + b.x * Math.cos(a) - b.y * Math.sin(a), y: p.y + b.x * Math.sin(a) + b.y * Math.cos(a), r: p.r + b.rotation };
};
const pos = (name) => { const w = worldOf(index[name]); return [w.x, w.y]; };
const limb = (top, mid, ik) => ({ top: pos(top), ankle: pos(ik), len: proj.bones[index[top]].length + proj.bones[index[mid]].length });
const SETUP = {
  ik_foot_l: limb('thigh_l', 'shin_l', 'ik_foot_l'), ik_foot_r: limb('thigh_r', 'shin_r', 'ik_foot_r'),
  ik_hand_l: limb('upperarm_l', 'forearm_l', 'ik_hand_l'), ik_hand_r: limb('upperarm_r', 'forearm_r', 'ik_hand_r'),
  // shoulder x minus chest-bone origin x: chest rotation r moves the shoulders by ~shoulderVx*r in y
  shoulderVx: pos('upperarm_r')[0] - pos('chest')[0],
};
// Centre each planted-foot path under its hip/shoulder (+ a small forward bias in FEET.centre).
for (const [ik, F] of Object.entries(FEET)) F.centre += SETUP[ik].top[0] - SETUP[ik].ankle[0];
const SPEED = (2 * W.halfStride) / (W.duty * W.T);

// ---------------------------------------------------------------- helpers
const TAU = Math.PI * 2;
const DEG = 180 / Math.PI;
const mod1 = (x) => ((x % 1) + 1) % 1;
const smooth = (u) => u * u * (3 - 2 * u);
const lerp = (a, b, u) => a + (b - a) * u;
// Hermite on [0,1] with values a,b and slopes sa,sb (per unit u).
const herm = (a, b, sa, sb, u) => {
  const u2 = u * u, u3 = u2 * u;
  return (2 * u3 - 3 * u2 + 1) * a + (u3 - 2 * u2 + u) * sa + (-2 * u3 + 3 * u2) * b + (u3 - u2) * sb;
};
const wave = (t, T, cyclesPerT, phase) => Math.cos(TAU * (cyclesPerT * t / T - phase));
const grid = (T, n) => Array.from({ length: n }, (_, i) => (i * T) / n);

/** Keys one channel. comps: functions of t; breaks: times in [0, T] to key (0 and T added). */
function channel(comps, breaks, T) {
  const times = [...new Set([0, T, ...breaks.map((b) => +mod1(b / T).toFixed(6) * T)])].sort((a, b) => a - b)
    .filter((t, i, a) => i === 0 || t - a[i - 1] > 1e-4);
  const h = 1e-5;
  const val = (t) => comps.map((f) => f(t));
  const keys = [];
  const segment = (t0, t1, depth) => {
    const dt = t1 - t0, v0 = val(t0), v1 = val(t1);
    const s0 = comps.map((f) => (f(t0 + h) - f(t0)) / h), s1 = comps.map((f) => (f(t1) - f(t1 - h)) / h);
    const beziers = [];
    let split = false;
    for (let c = 0; c < comps.length; c++) {
      const dv = v1[c] - v0[c], a = (s0[c] * dt) / 3, b = (s1[c] * dt) / 3;
      if (Math.abs(dv) < 1e-4) {
        if (Math.abs(a) < 1e-3 && Math.abs(b) < 1e-3) { beziers.push([1 / 3, 1 / 3, 2 / 3, 2 / 3]); continue; }
        split = true; break;                                  // equal ends but curved inside
      }
      // Very small changes with big tangents give huge control points: split those too.
      if ((Math.abs(a / dv) > 6 || Math.abs(b / dv) > 6) && depth < 6) { split = true; break; }
      beziers.push([1 / 3, a / dv, 2 / 3, 1 - b / dv].map((x) => +x.toFixed(5)));
    }
    if (split && depth < 6) { const m = (t0 + t1) / 2; segment(t0, m, depth + 1); segment(m, t1, depth + 1); return; }
    keys.push({ time: +t0.toFixed(5), value: v0, curve: split ? 'linear' : { beziers } });
  };
  for (let i = 0; i + 1 < times.length; i++) segment(times[i], times[i + 1], 0);
  keys.push({ time: T, value: val(T) });
  const round = (v) => +v.toFixed(3);
  return keys.map((k) => ({ ...k, value: comps.length === 1 ? round(k.value[0]) : k.value.map(round) }));
}

// ---------------------------------------------------------------- walk
function walk() {
  const { T, duty: D } = W;
  const sw = 1 - D, A = W.halfStride;
  const out = {};
  const add = (bone, ch, keys) => ((out[bone] ??= {})[ch] = keys);
  const footX = {}, footY = {};

  // ---- feet
  for (const [ik, F] of Object.entries(FEET)) {
    const p = (t) => mod1(t / T - F.phase);
    // Toe-pad tilt (+ = heel up): flat, heel rolls up before lift-off, toe flick in early swing,
    // toes up to reach, flat at contact.
    const rot = (t) => {
      const q = p(t), r0 = D - W.rollStart;
      if (q < r0) return 0;
      if (q < D) return W.roll * smooth((q - r0) / W.rollStart);
      const u = (q - D) / sw;
      if (u < 0.25) return lerp(W.roll, W.toeLift, Math.sin((u / 0.25) * Math.PI / 2));
      if (u < 0.8) return lerp(W.toeLift, W.reach, smooth((u - 0.25) / 0.55));
      return lerp(W.reach, 0, smooth((u - 0.8) / 0.2));
    };
    const roll = (t) => Math.max(0, W.toeLen * Math.sin(rot(t) / DEG));
    const x = (t) => {
      const q = p(t);
      if (q < D) return F.centre - A + (2 * A * q) / D;                                       // planted: exactly ground speed
      const u = (q - D) / sw, vs = (2 * A * sw) / D;                                          // ground speed per unit u
      return herm(F.centre + A, F.centre - A, 0.15 * vs, 0.3 * vs, u);                         // reach forward, settle onto the ground
    };
    const y = (t) => {
      const q = p(t);
      if (q < D) return roll(t);
      const u = (q - D) / sw;
      const arc = F.lift * Math.sin(Math.PI * u ** 0.75);                                     // quick lift, longer set-down
      return arc + roll(t) * (1 - smooth(Math.min(1, u / 0.3)));
    };
    footX[ik] = x; footY[ik] = y;
    const at = (qs) => qs.map((q) => mod1(F.phase + q) * T);
    const b = [0, D - W.rollStart, D, D + sw * 0.25, D + sw * 0.5, D + sw * 0.8];
    add(ik, 'translate', channel([x, y], at([...b, D + sw * 0.1, D + sw * 0.65]), T));
    add(F.bone, 'rotate', channel([rot], at(b), T));
  }

  // ---- body: height from the planted legs
  const planted = (F, t) => mod1(t / T - F.phase) < W.duty;
  const heightFrom = (legs, t) => {
    let h = Infinity;
    for (const [ik, F] of legs) if (planted(F, t)) {
      const S = SETUP[ik], dx = S.ankle[0] + footX[ik](t) - S.top[0];
      h = Math.min(h, S.ankle[1] + footY[ik](t) + Math.sqrt((W.ext * S.len) ** 2 - dx * dx) - S.top[1]);
    }
    return h;
  };
  const avg = (f, w) => (t) => { let s = 0; for (let i = -4; i <= 4; i++) s += f(t + (i / 4) * w); return s / 9; };
  const dip = (phases) => (t) => phases.reduce((s, ph) => {
    const d = mod1(t / T - ph - 0.06 + 0.5) - 0.5;                                             // wrapped distance
    return s - W.contactDip * Math.exp(-((d / 0.07) ** 2));
  }, 0);
  const hind = Object.entries(FEET).filter(([k]) => k.startsWith('ik_foot'));
  const fore = Object.entries(FEET).filter(([k]) => k.startsWith('ik_hand'));
  const hipY = (t) => avg((u) => heightFrom(hind, u), 0.05 * T)(t) + dip(hind.map(([, F]) => F.phase))(t);
  const shoulderY = (t) => avg((u) => heightFrom(fore, u), 0.05 * T)(t) + dip(fore.map(([, F]) => F.phase))(t);
  const chest = (t) => ((shoulderY(t) - hipY(t)) / SETUP.shoulderVx) * DEG;                 // +rot = shoulders down
  add('hip', 'translate', channel([() => 0, hipY], grid(T, 16), T));
  add('chest', 'rotate', channel([chest], grid(T, 16), T));

  // ---- neck lags the chest (overlap) + slow sway; head cancels most of it (level eye line)
  const neckRel = (t) => -W.neckHold * chest(t) + W.neckGain * (chest(t - W.neckLag * T) - chest(t)) + W.neckSway * wave(t, T, 1, 0.4);
  add('neck', 'rotate', channel([neckRel], grid(T, 16), T));
  const neckWorld = (t) => chest(t) + neckRel(t);
  add('head', 'rotate', channel([(t) => -W.headSteady * neckWorld(t - 0.03 * T)], grid(T, 16), T));

  // ---- tail: each bone drags behind the hip's vertical motion (+rot lifts the tip), later down the chain
  const hipVel = (t) => (hipY(t + 0.005) - hipY(t - 0.005)) / 0.01;
  let vmax = 0; for (let i = 0; i < 64; i++) vmax = Math.max(vmax, Math.abs(hipVel((i * T) / 64)));
  W.tail.forEach(([amp, lag], i) => {
    const f = (t) => (-amp * hipVel(t - lag * T)) / vmax + (W.tailSway / 3) * wave(t, T, 1, 0.6 + lag);
    add(`tail${i + 1}`, 'rotate', channel([f], grid(T, 16), T));
  });

  // ---- report: limb reach over the cycle (IK can't reach past 1.0)
  for (const [ik] of Object.entries(FEET)) {
    let worst = 0;
    for (let i = 0; i < 200; i++) {
      const t = (i * T) / 200, S = SETUP[ik];
      const ty = S.top[1] + hipY(t) + (ik.startsWith('ik_hand') ? SETUP.shoulderVx * Math.sin(chest(t) / DEG) : 0);
      const d = Math.hypot(S.ankle[0] + footX[ik](t) - S.top[0], S.ankle[1] + footY[ik](t) - ty);
      worst = Math.max(worst, d / S.len);
    }
    console.log(`  ${ik} max reach ${(worst * 100).toFixed(1)}%`);
  }
  return { T, bones: out };
}

// ---------------------------------------------------------------- idle (feet planted at setup)
function idle() {
  const T = 3.2, out = {};
  const add = (bone, ch, keys) => ((out[bone] ??= {})[ch] = keys);
  const breath = (t) => wave(t, T, 1, 0);                    // 1 at t=0
  const drop = 5;                                            // softens the locked-straight setup legs
  add('hip', 'translate', channel([() => 0, (t) => -drop - 1.5 * (breath(t) + 1) / 2], grid(T, 8), T));
  add('chest', 'rotate', channel([(t) => 0.6 * breath(t - 0.1 * T)], grid(T, 8), T));
  const look = (t) => 2.5 * Math.sin(TAU * (t / T)) ** 3;   // slow look up, settle, look down a touch
  add('neck', 'rotate', channel([(t) => look(t - 0.08 * T) - 0.6 * breath(t - 0.2 * T)], grid(T, 12), T));
  add('head', 'rotate', channel([(t) => -0.5 * look(t - 0.14 * T) + 1.5 * wave(t, T, 1, 0.3)], grid(T, 12), T));
  [[2, 0.05], [3, 0.12], [4.5, 0.2]].forEach(([amp, lag], i) =>
    add(`tail${i + 1}`, 'rotate', channel([(t) => amp * wave(t, T, 1, 0.5 + lag)], grid(T, 8), T)));
  return { T, bones: out };
}

// ---------------------------------------------------------------- turn
// Side -> three-quarter -> front -> (Godot mirrors the rig at exactly T/2) -> three-quarter -> side.
// Symmetric in time, so the second half is the first played back; at T/2 the pose is symmetric
// about x = 0 (front head centred on the mirror line), so the mirror is invisible.
const TURN = {
  T: 0.5,
  minWidth: 0.22,          // root x-scale at the front-facing midpoint (foreshortening)
  hop: 14,                 // little cartoon hop at the midpoint (units)
  stretch: 0.05,           // vertical stretch while turning
  neckWidth: 0.55,         // 0 = squashed with the body, 1 = full width restored
  tailDown: -38,           // tail swings down behind the legs (deg): shorter jump at the mirror
  views: [[0.35, 'head_threequarter'], [0.75, 'head_front']],   // u thresholds -> head drawing
};
function turn() {
  const { T } = TURN, out = {};
  const add = (bone, ch, keys) => ((out[bone] ??= {})[ch] = keys);
  const u = (t) => 1 - Math.abs((2 * t) / T - 1);                  // 0 at the ends, 1 at the midpoint
  const e = (t) => smooth(Math.min(1, Math.max(0, u(t))));
  // Visible width of a turning body ~ |cos(angle)|: eases out of the side view, but passes through
  // the front view without holding there (no flat spot at the mirror).
  const ang = (t) => { const v = Math.min(1, Math.max(0, u(t))); return (Math.PI / 2) * v * v * (2 - v); };
  const sx = (t) => TURN.minWidth + (1 - TURN.minWidth) * Math.cos(ang(t));
  const neckFix = 90 - worldOf(index.neck).r;                        // straighten the neck to vertical
  // Front view: the neck rises from the middle of the body. Slide its base over the centre of the
  // four feet (in chest space), so at T/2 the whole pose is centred on the mirror line x = 0.
  const centre = ['ik_foot_l', 'ik_foot_r', 'ik_hand_l', 'ik_hand_r'].reduce((s, b) => s + pos(b)[0], 0) / 4;
  const dx = centre - pos('neck')[0], cr = (worldOf(index.chest).r * Math.PI) / 180;
  const neckShift = [dx * Math.cos(cr), -dx * Math.sin(cr)];         // world (dx, 0) in chest space
  const br = [0, T / 4, T / 2, (3 * T) / 4];
  add('root', 'scale', channel([sx, (t) => 1 + TURN.stretch * e(t)], br, T));
  add('root', 'translate', channel([() => 0, (t) => TURN.hop * e(t)], br, T));
  add('neck', 'translate', channel([(t) => neckShift[0] * e(t), (t) => neckShift[1] * e(t)], br, T));
  add('neck', 'rotate', channel([(t) => neckFix * e(t)], br, T));
  // Partly restore the neck's width (fully would expose the neck's base, normally under the torso).
  add('neck', 'scale', channel([() => 1, (t) => sx(t) ** -TURN.neckWidth], br, T));
  add('head', 'rotate', channel([(t) => -neckFix * e(t)], br, T));
  // Head and neck point up, so their horizontal axis is local y. The head inherits the neck's
  // partial counter-scale; it gets the rest so the head drawings show at full width.
  add('head', 'scale', channel([() => 1, (t) => sx(t) ** -(1 - TURN.neckWidth)], br, T));
  add('tail1', 'rotate', channel([(t) => TURN.tailDown * e(t)], br, T));
  // Head drawing per phase (attachment keys are always stepped).
  const at = [{ time: 0, value: 'head' }];
  for (const [th, name] of TURN.views) at.push({ time: +((th * T) / 2).toFixed(4), value: name });
  for (const [th, name] of [...TURN.views].reverse()) {
    const prev = TURN.views[TURN.views.findIndex((v) => v[1] === name) - 1];
    at.push({ time: +(T - (th * T) / 2).toFixed(4), value: prev ? prev[1] : 'head' });
  }
  return { T, bones: out, slots: [{ slot: proj.slots.findIndex((s) => s.name === 'head'), attachment: at }] };
}

// ---------------------------------------------------------------- write
const toAnim = (name, { T, bones, slots }) => ({
  name, duration: T,
  bones: Object.entries(bones).map(([bone, chans]) => {
    if (!(bone in index)) throw new Error(`no bone ${bone}`);
    return { bone: index[bone], ...chans };
  }),
  ...(slots ? { slots } : {}),
});
const made = [toAnim('walk', walk()), toAnim('idle', idle()), toAnim('turn', turn())];
proj.animations = [...made, ...proj.animations.filter((a) => !made.some((m) => m.name === a.name) && a.name !== '_test')];
files['project.json'] = strToU8(JSON.stringify(proj, null, 1));
fs.writeFileSync(FILE, zipSync(files));
const keyCount = (a) => a.bones.reduce((n, b) => n + Object.values(b).filter(Array.isArray).reduce((m, k) => m + k.length, 0), 0);
for (const a of made) console.log(`${a.name}: ${a.duration}s, ${a.bones.length} bones, ${keyCount(a)} keys`);
console.log(`walk ground speed: ${SPEED.toFixed(2)} units/s (stride ${(SPEED * W.T).toFixed(1)} per cycle)`);

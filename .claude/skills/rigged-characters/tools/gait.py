"""Procedural walk / run cycles with foot-planting IK, generated at build time.

Why: hand-keyed leg rotations make the feet slide on the ground and the knees barely bend.
Here the foot path is designed (stance: foot fixed on the ground, moving backwards under the
body at constant speed; swing: foot lifts and travels forward) and a two-bone IK solve turns it
into hip/knee/ankle rotations using THIS character's real segment lengths. The hip height is
derived so the stance leg can always reach the ground. Arms, head, tail and weapon follow the
same phase. Any animation in animations.json that has a "gait" block is generated; its "rot"/"pos"
and "keys" are overwritten at every build, other animations stay hand-keyed.

gait parameters (lengths are fractions of the full leg length L = thigh + shin, angles in degrees):
  samples  keys per cycle                 stride  foot travel per stance (relative to the hip)
  duty     fraction of the cycle a foot is on the ground (walk ~0.6, run ~0.35: < 0.5 = airborne)
  lift     peak foot height in swing      extend  knee extension at mid-stance (1 = straight leg)
  bob      hip bounce (walk: hip highest at mid-stance, run: lowest, springing into the air)
  lean     torso lean (negative = forward)      heel / toe: foot angle at heel-strike / toe-off
  arm      arm swing        elbow = [base, extra] bend       tail   tail sway     weapon_tilt  degrees, + tips the blade back
Key-pose mode: instead of duty/extend/bob, give "poses" (one leg, equally spaced in time; the other
leg plays the same poses half a cycle later): fx = foot position along the stride (-0.5 back .. 0.5
front), lift (fraction of L), foot (angle, + = toe up), stance (on the ground). "hip" (one value per
pose, fraction of L) is the hip height relative to the contact pose and "lean" one angle per pose.
The biped walk uses the classic contact / low / passing / high cycle this way.
max_extend (both modes): how far a leg may straighten (0.995 = locked knee, ~0.96 = soft knee).
overlap (optional): secondary motion that lags the body's bob, in degrees at full bob and lags in
  cycles: head_bob/head_lag, arm_bob/arm_lag (arm swing phase too), hand_bob/hand_lag,
  weapon_bob/weapon_lag, tail_bob/tail_lag.
Prints the ground speed the cycle matches, so game movement can be tuned to avoid foot sliding.
"""
from __future__ import annotations

import math

import rigkit as rk


def _ang(x: float, y: float) -> float:
    return math.degrees(math.atan2(y, x))


def _rot(x: float, y: float, deg: float) -> tuple[float, float]:
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return c * x - s * y, s * x + c * y


def _interp(s: float, pts: list[tuple[float, float]]) -> float:
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        if s <= x1:
            return y0 + (y1 - y0) * (s - x0) / (x1 - x0) if x1 > x0 else y1
    return pts[-1][1]


class Leg:
    def __init__(self, bones: dict, side: str):
        self.up, self.lo, self.ft = (bones[f"leg_{side}_{n}"] for n in ("upper", "lower", "foot"))
        self.name = side
        self.L1 = math.hypot(*self.lo.pos)
        self.a1 = _ang(*self.lo.pos)
        self.L2 = math.hypot(*self.ft.pos)
        self.a2 = _ang(*self.ft.pos)
        # bottom outline of the foot sprite (lowest opaque pixel per column), relative to the ankle
        a = self.ft.image.getchannel("A")
        w, h = a.size
        px = a.load()
        self.sole_pts = []
        for u in range(0, w, 2):
            v = max((v for v in range(h) if px[u, v] > 40), default=None)
            if v is not None:
                self.sole_pts.append((self.ft.offset[0] + u, self.ft.offset[1] + v))

    def sole(self, toe_up_deg: float) -> float:
        """Distance from the ankle down to the lowest point of the foot when rotated toe-up by this angle."""
        return max(_rot(x, y, toe_up_deg)[1] for x, y in self.sole_pts)


def solve(leg: Leg, hip_rot: float, upper: tuple, target: tuple) -> tuple[float, float, float]:
    """Two-bone IK. Returns (rot_upper, rot_lower, reach_error_px); rotations exclude the bone rests."""
    dx, dy = target[0] - upper[0], target[1] - upper[1]
    dist = math.hypot(dx, dy)
    reach = (leg.L1 + leg.L2) * 0.999
    err = max(0.0, dist - reach)
    dist = min(max(dist, abs(leg.L1 - leg.L2) + 1e-3), reach)
    cosg = (leg.L1 ** 2 + dist ** 2 - leg.L2 ** 2) / (2 * leg.L1 * dist)
    k1 = _ang(dx, dy) + math.degrees(math.acos(max(-1.0, min(1.0, cosg))))  # knee bends forward (towards -x)
    ux, uy = dx / math.hypot(dx, dy) * dist, dy / math.hypot(dx, dy) * dist
    kx, ky = math.cos(math.radians(k1)) * leg.L1, math.sin(math.radians(k1)) * leg.L1
    k2 = _ang(ux - kx, uy - ky)
    r1 = k1 - leg.a1 - hip_rot
    r2 = k2 - leg.a2 - hip_rot - r1
    return r1 - leg.up.rest, r2 - leg.lo.rest, err


def foot_state(p: float, g: dict, stride: float, lift: float) -> tuple[float, float, float, bool]:
    """(forward offset of the foot from the hip, lift above ground, foot angle toe-up+, in stance)."""
    duty, hs, to = g["duty"], g.get("heel", 12), g.get("toe", 28)
    if p < duty:
        s = p / duty
        d = _interp(s, [(0, hs), (0.15, 0), (0.6, 0), (1, -to)])
        return stride / 2 - stride * s, 0.0, d, True
    s = (p - duty) / (1 - duty)
    e = s * s * (3 - 2 * s)
    d = _interp(s, [(0, -to), (0.35, -to * 0.3), (0.75, hs * 0.4), (1, hs)])
    return -stride / 2 + stride * e, lift * math.sin(math.pi * s), d, False


def _cr(vals: list, i: int, u: float) -> float:
    """Periodic Catmull-Rom between vals[i] and vals[i+1]."""
    n = len(vals)
    p0, p1, p2, p3 = vals[(i - 1) % n], vals[i % n], vals[(i + 1) % n], vals[(i + 2) % n]
    return 0.5 * (2 * p1 + (-p0 + p2) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u * u
                  + (-p0 + 3 * p1 - 3 * p2 + p3) * u ** 3)


def keyed_state(p: float, poses: list, stride: float, L: float) -> tuple[float, float, float, bool]:
    """Foot state from key poses (one leg; the other leg uses p + 0.5). Stance-to-stance segments are
    linear in fx so the planted foot moves at constant speed under the body (no sliding)."""
    n = len(poses)
    x = (p % 1.0) * n
    i, u = int(x) % n, x - int(x)
    a, b = poses[i], poses[(i + 1) % n]
    col = lambda k: [q.get(k, 0.0) for q in poses]
    if a.get("stance") and b.get("stance"):
        fx, lf = a["fx"] + (b["fx"] - a["fx"]) * u, 0.0
    else:
        fx, lf = _cr(col("fx"), i, u), max(0.0, _cr(col("lift"), i, u))
    stance = bool(a.get("stance")) and (bool(b.get("stance")) or u < 1e-6)
    return fx * stride, lf * L, _cr(col("foot"), i, u), stance


def generate(spec: dict, bones_list: list, name: str, anim: dict) -> dict:
    g = anim["gait"]
    bones = {b.name: b for b in bones_list}
    need = [f"leg_{s}_{n}" for s in ("front", "back") for n in ("upper", "lower", "foot")]
    if any(n not in bones for n in need):
        print(f"[gait] {name}: rig has no ankle bones, keeping hand-keyed values")
        return anim
    H, T, N = spec["height_px"], anim["length"], g.get("samples", 16)
    hip = bones["hip"]
    legs = {"front": Leg(bones, "front"), "back": Leg(bones, "back")}
    rest = rk.world_mats(bones_list, {})
    S = -rest["leg_front_foot"][5]                  # ankle -> sole, so the foot is flat when its angle is rest
    Lmax = legs["front"].L1 + legs["front"].L2
    stride, lift = g["stride"] * Lmax, g.get("lift", 0.1) * Lmax
    flat = hip.rest + sum(legs["front"].__dict__[k].rest for k in ("up", "lo", "ft"))
    ground0 = -bones_list[0].pos[1]                 # hip origin height above ground at rest
    sgn = -1 if g.get("duty", 0.5) >= 0.5 else 1    # procedural walk: hip peaks at mid-stance; run: dips
    rot = {n: [] for n in need + ["hip", "head", "tail", "weapon", "arm_front_upper", "arm_front_lower",
                                  "arm_back_upper", "arm_back_lower"]}
    poses = g.get("poses")                          # key-pose mode (contact / low / passing / high ...)
    if poses:
        duty = sum(1 for k in range(len(poses)) if poses[k].get("stance") and poses[(k + 1) % len(poses)].get("stance")) / len(poses)
    else:
        duty = g["duty"]

    def pose_at(p0: float):
        """-> (hip lean, foot states per leg, target hip height or None)"""
        if poses:
            n = len(poses)
            x = p0 * n
            k, u = int(x) % n, x - int(x)
            hr = _cr(g.get("lean", [0] * n), k, u)
            st = {"front": keyed_state(p0, poses, stride, Lmax), "back": keyed_state(p0 + 0.5, poses, stride, Lmax)}
            return hr, st, _cr(g.get("hip", [0] * n), k, u) * Lmax
        phi = 4 * math.pi * (p0 - duty / 2)
        hr = g.get("lean", 0) + g.get("pitch", 1.5) * math.cos(phi)
        st = {"front": foot_state(p0, g, stride, lift), "back": foot_state((p0 + 0.5) % 1, g, stride, lift)}
        return hr, st, None

    def reach_limit(hr: float, states: dict) -> float:
        """Highest hip (above ground) from which every foot can still reach its target."""
        ux, uy = _rot(*legs["front"].up.pos, hip.rest + hr)
        lim = math.inf
        for side, st in states.items():
            h = (g.get("max_extend", 0.995) * Lmax) ** 2 - (-st[0] - ux) ** 2
            lim = min(lim, uy + legs[side].sole(st[2]) + st[1] + math.sqrt(max(h, 1.0)))
        return lim

    if poses:  # hip offsets are relative to the contact pose with both legs (nearly) straight
        hr0, st0, _ = pose_at(0.0)
        contact_G = reach_limit(hr0, st0)
    posy, worst, planted, hrs, Gs = [], 0.0, [], [], []
    for i in range(N + 1):
        p0 = (i % N) / N
        phi = 4 * math.pi * p0
        hr, states, hip_off = pose_at(p0)
        hip_rot = hip.rest + hr
        ux, uy = _rot(*legs["front"].up.pos, hip_rot)
        if poses:
            G = contact_G + hip_off
        else:
            G = uy + S + g["extend"] * Lmax + sgn * g["bob"] * Lmax * (1 - math.cos(phi - 2 * math.pi * duty)) / 2
        G = min(G, reach_limit(hr, states))  # each foot (planted or landing) must be reachable from the hip
        posy.append((ground0 - G) / H)
        for side, (fx, lf, df, stance) in states.items():
            leg = legs[side]
            ankle = (-fx, G - leg.sole(df) - lf)   # the lowest sole point rests on the ground in stance
            r1, r2, err = solve(leg, hip_rot, (ux, uy), ankle)
            worst = max(worst, err)
            r3 = flat + df - hip_rot - (r1 + leg.up.rest) - (r2 + leg.lo.rest) - leg.ft.rest
            rot[f"leg_{side}_upper"].append(r1)
            rot[f"leg_{side}_lower"].append(r2)
            rot[f"leg_{side}_foot"].append(r3)
        hrs.append(hr)
        Gs.append(G)
    # upper body: follow-through / overlap. Every secondary part reacts to the body's up-down motion a
    # little LATER than the hips (head ~lag, hands more, weapon and tail most), so the parts never hit
    # their extremes on the same frame - the main cue that separates a fluid walk from a robotic one.
    Gm = sum(Gs[:N]) / N
    amp = max(abs(v - Gm) for v in Gs[:N]) or 1.0
    bob = lambda p, lag: (Gs[int(round((p - lag) * N)) % N] - Gm) / amp     # +1 = body high, -1 = low
    ov = g.get("overlap", {})
    e0, e1 = g.get("elbow", [10, 20])
    for i in range(N + 1):
        p0, hr = (i % N) / N, hrs[i]
        phi = 4 * math.pi * p0
        sw = math.cos(2 * math.pi * (p0 - ov.get("arm_lag", 0.0)))
        for side, sign in (("front", -1), ("back", 1)):
            scale = g.get("weapon_arm", 0.5) if side == "front" else 1.0
            swing = sign * g["arm"] * scale * sw
            fwd = (sign * sw + 1) / 2
            rot[f"arm_{side}_upper"].append(swing - hr * 0.5 + ov.get("arm_bob", 0) * bob(p0, ov.get("arm_lag", 0)))
            rot[f"arm_{side}_lower"].append(e0 + e1 * fwd - ov.get("hand_bob", 0) * bob(p0, ov.get("hand_lag", 0)))
        rot["weapon"].append(-0.6 * (rot["arm_front_upper"][-1] + rot["arm_front_lower"][-1] - e0) + g.get("weapon_tilt", 0)
                             + ov.get("weapon_bob", 0) * bob(p0, ov.get("weapon_lag", 0)))
        rot["hip"].append(hr)
        if "head_bob" in ov:   # head dips forward after the body drops, lifts after it rises
            rot["head"].append(-hr * 0.7 + ov["head_bob"] * bob(p0, ov.get("head_lag", 0)))
        else:
            rot["head"].append(-hr * 0.7 + 1.5 * math.cos(phi + 0.8))
        rot["tail"].append(-hr * 0.5 + g.get("tail", 8) * math.cos(2 * math.pi * (p0 - 0.12))
                           + ov.get("tail_bob", 0) * bob(p0, ov.get("tail_lag", 0)))
    anim = dict(anim)
    anim["keys"] = [round(T * i / N, 5) for i in range(N + 1)]
    anim["rot"] = {**anim.get("rot", {}), **{k: [round(v, 3) for v in vs] for k, vs in rot.items()}}
    anim["pos"] = {**anim.get("pos", {}), "hip": [[0, round(y, 5)] for y in posy]}
    speed = stride / (duty * T)
    anim["_speed_px_s"] = round(speed, 1)
    print(f"[gait] {name}: stride {stride:.0f}px, matches ground speed {speed:.0f} px/s "
          f"({speed / H:.2f} heights/s), max unreachable {worst:.1f}px")
    return anim


def apply(spec: dict, bones_list: list) -> None:
    for name, anim in list(spec["_anims"].items()):
        if not name.startswith("_") and "gait" in anim:
            spec["_anims"][name] = generate(spec, bones_list, name, anim)

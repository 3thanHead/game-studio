"""Cut the approved dinosaur concept into rig parts (no generation, pure Pillow).

Kontext could not isolate body-attached parts from this concept, so the parts are cut from the
concept itself. Every layer is written on the full concept canvas (1024x1024, same coordinates),
so they can be stacked straight into a PSD "in place".

Layers (draw order, back to front):
  leg_l (far hind), arm_l (far front)  : copies of the near legs, darkened, shifted back
  tail, neck                           : behind the torso; extend under it (opaque, hidden)
  torso                                : feathered edges where it overlaps neck and tail
  head                                 : feathered edge over the neck
  leg_r (near hind), arm_r (near front): feathered tops over the torso

The body behind the near legs is repainted and the belly outline is closed under them.

Usage: py tools/cut_parts.py [out_dir]   (default assets/_incoming/cut)
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageChops

PROJ = Path(__file__).resolve().parent.parent
CONCEPT = PROJ / "assets/concept/dinosaur/dinosaur_concept.png"
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else PROJ / "assets/_incoming/cut"

LINE_W = 9          # concept outline thickness in px
FEATHER = 14        # soft edge width where an upper layer overlaps a lower one
HEAD_FEATHER = 36   # the head blends into the neck over this width (no visible edge while it moves)
UNDER = 30          # how far a lower layer reaches under the layer above it

# ---- hand-measured geometry (concept pixels) -------------------------------------------------
# Leg flood-fill seeds and the barrier that closes the leg's open top where it meets the body.
LEGS = {
    "arm_r": {"seed": (450, 820), "barrier": [(404, 605), (519, 605), (519, 628)], "top": 605},
    "leg_r": {"seed": (640, 860), "barrier": [(652, 634), (724, 634), (724, 670)], "top": 634},
}
# Far legs are copies of the near ones, shifted back (toe x positions measured in the concept).
FAR = {"arm_l": ("arm_r", -46), "leg_l": ("leg_r", -52)}
# Belly contour: body pixels below it are removed (legs). Points left to right.
BELLY = [(322, 649), (370, 700), (415, 727), (455, 739), (495, 745), (545, 752), (594, 755),
         (647, 761), (700, 757), (722, 766)]
# New outline segments drawn where the near legs used to cover the belly.
NEW_BELLY_LINES = [[(413, 726), (455, 739), (497, 746)], [(592, 755), (647, 761), (702, 757)]]
# Cut lines between body parts: (p1, p2); the "child" side is the right-hand normal side.
CUT_A = ((240, 268), (370, 236))   # head | neck  (neck below)
CUT_B = ((275, 585), (445, 435))   # neck | torso (torso lower-right)
CUT_C = ((705, 765), (740, 530))   # torso | tail (tail right)


def signed(p, line):
    (x1, y1), (x2, y2) = line
    dx, dy = x2 - x1, y2 - y1
    n = math.hypot(dx, dy)
    return (-(p[0] - x1) * dy + (p[1] - y1) * dx) / n  # + on the child side (left of p1->p2 on screen)


def belly_y(x):
    pts = BELLY
    if x < pts[0][0] or x > pts[-1][0]:
        return None
    for (x1, y1), (x2, y2) in zip(pts, pts[1:]):
        if x1 <= x <= x2:
            return y1 + (y2 - y1) * (x - x1) / (x2 - x1)


def matte(img):
    """RGBA from the white-background concept: soft alpha on outline edges, ground shadow removed."""
    w, h = img.size
    src = img.load()
    out = Image.new("RGBA", img.size)
    dst = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b = src[x, y]
            mx, mn = max(r, g, b), min(r, g, b)
            if mx - mn < 22:                       # grey: white bg, shadow, outline or its AA
                if y > 890 and mn > 140:           # ground shadow
                    continue
                a = max(0, min(255, int((246 - mn) * 255 / (246 - 60))))
                if a:
                    dst[x, y] = (0, 0, 0, a) if a < 255 else (r, g, b, 255)
            else:
                dst[x, y] = (r, g, b, 255)
    # Only light pixels connected to the image border are background: whites enclosed by outlines
    # (the eye white and its highlight) are part of the character and stay opaque.
    from collections import deque
    seen = bytearray(w * h)
    q = deque([(x, y) for x in range(w) for y in (0, h - 1)] + [(x, y) for y in range(h) for x in (0, w - 1)])
    while q:
        x, y = q.popleft()
        i = y * w + x
        if seen[i] or dst[x, y][3] >= 250:
            continue
        seen[i] = 1
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h and not seen[ny * w + nx]:
                q.append((nx, ny))
    for y in range(h):
        for x in range(w):
            if not seen[y * w + x] and dst[x, y][3] < 255:
                dst[x, y] = src[x, y] + (255,)
    return out


def is_line(px):
    r, g, b, a = px
    return a > 0 and max(r, g, b) < 110


def leg_region(rgba, spec):
    w, h = rgba.size
    src = rgba.load()
    wall = Image.new("L", (w, h), 0)
    wp = wall.load()
    for y in range(h):
        for x in range(w):
            px = src[x, y]
            if px[3] > 200 and not is_line(px):
                wp[x, y] = 255
    ImageDraw.Draw(wall).line(spec["barrier"], fill=0, width=3)
    ImageDraw.floodfill(wall, spec["seed"], 128)
    fill = wall.point(lambda v: 255 if v == 128 else 0)
    # grow over the surrounding outline (but only onto outline pixels), below the barrier
    grown = fill.filter(ImageFilter.MaxFilter(2 * LINE_W - 1))
    gp, fp = grown.load(), fill.load()
    mask = Image.new("L", (w, h), 0)
    mp = mask.load()
    for y in range(spec["top"], h):
        for x in range(w):
            if fp[x, y] or (gp[x, y] and src[x, y][3] > 0 and is_line(src[x, y])):
                mp[x, y] = 255
    return mask


def apply_alpha(rgba, mask):
    out = rgba.copy()
    a = ImageChops.multiply(rgba.getchannel("A"), mask)
    out.putalpha(a)
    return out


def feather_top(mask, top):
    mp = mask.load()
    w, h = mask.size
    for y in range(top, min(h, top + FEATHER)):
        k = (y - top + 1) / (FEATHER + 1)
        for x in range(w):
            if mp[x, y]:
                mp[x, y] = int(mp[x, y] * k)
    return mask


def repaint_behind(body, leg_mask, top):
    """Paint the body where a near leg covered it: each row filled from its left/right neighbours."""
    w, h = body.size
    bp, lp = body.load(), leg_mask.load()
    spans = {}
    for y in range(top, h):
        xs = [x for x in range(w) if lp[x, y]]
        if xs:
            spans[y] = (xs[0], xs[-1])
    first = spans[min(spans)]
    for y in range(top - 35, top):                 # leg outline stubs that run up into the body
        spans[y] = first

    # The belly is three flat bands above the belly outline: tan shadow, pale yellow, then green.
    # Measure the band edges in clean columns on both sides of the leg and interpolate between them.
    def kind(px):
        r, g, b, a = px
        if a < 255 or max(r, g, b) < 110:
            return "line"
        if g > r + 25:
            return "green"
        return "yellow" if r > 222 else "tan"

    def bands(x):
        by = int(belly_y(x))
        y = by - LINE_W // 2 - 1
        while kind(bp[x, y]) == "line":
            y -= 1
        cols, edges, runs = {}, {}, {}
        while y > by - 200:
            k = kind(bp[x, y])
            if k != "line":
                runs.setdefault(k, []).append(y)
                ys = runs[k]
                cols[k] = bp[x, ys[len(ys) // 2]]   # middle of the band, not its blended edge
                if k == "yellow" and "tan" not in edges:
                    edges["tan"] = by - y
                if k == "green":
                    edges.setdefault("tan", by - y)
                    edges["yellow"] = by - y
                    cols["green"] = bp[x, y - 10]
                    break
            y -= 1
        return edges, cols

    xl0 = min(s[0] for s in spans.values()) - 10
    xr0 = min(max(s[1] for s in spans.values()) + 10, BELLY[-1][0])
    (eL, cL), (eR, cR) = bands(xl0), bands(xr0)
    col = {k: cL.get(k) or cR.get(k) for k in ("green", "yellow", "tan")}
    col["tan"] = col["tan"] or col["yellow"]

    painted = set()
    for y, (xl, xr) in spans.items():
        for x in range(xl - 6, xr + 7):
            by = belly_y(x)
            if bp[x, y][3] == 0 or (by is not None and y > by - LINE_W / 2):
                continue
            t = (x - xl0) / (xr0 - xl0)
            lerp = lambda k: eL.get(k, 0) * (1 - t) + eR.get(k, 0) * t
            d = (by - y) if by is not None else 999
            k = "tan" if d < lerp("tan") else "yellow" if d < lerp("yellow") else "green"
            bp[x, y] = col[k]
            painted.add((x, y))
    # The row-wise band fill leaves stair-steps where the throat band runs diagonally (chest).
    # Refill the region from its surroundings instead: every painted pixel takes the colour of the
    # nearest unpainted body pixel (multi-source BFS), so band edges join up across the gap; then a
    # mode filter (majority colour) rounds the joins into clean curves and keeps the colours flat.
    from collections import deque
    # Only the rows above the leg's top (the outline stubs at the chest) need it; the band model is
    # right for the belly below. Sources must be body above the belly line, never leg pixels.
    region = {(x, y) for (x, y) in painted if y < top + 6}
    src_col, q = {}, deque()
    for (x, y) in region:
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if (nx, ny) not in region and (nx, ny) not in src_col and 0 <= nx < w and 0 <= ny < h:
                px = bp[nx, ny]
                nby = belly_y(nx)
                if (nx, ny) in painted and ny >= top + 6:
                    pass                                   # band-model pixels below are fine sources
                elif lp[nx, ny] or (nby is not None and ny > nby - LINE_W):
                    continue
                if px[3] == 255 and kind(px) != "line":
                    src_col[(nx, ny)] = px
                    q.append((nx, ny))
    fill = dict(src_col)
    while q:
        x, y = q.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if (nx, ny) in region and (nx, ny) not in fill:
                fill[(nx, ny)] = fill[(x, y)]
                q.append((nx, ny))
    for xy in region:
        if xy in fill:
            bp[xy] = fill[xy]
    smooth_img = body.convert("RGB").filter(ImageFilter.ModeFilter(13))
    sp = smooth_img.load()
    for (x, y) in painted:
        by = belly_y(x)
        if by is not None and y > by - LINE_W:
            continue                                   # leave the belly outline alone
        r, g, b = sp[x, y]
        if max(r, g, b) >= 110:                        # never paint outline colour into the fill
            bp[x, y] = (r, g, b, 255)


def cut_below_belly(body):
    bp = body.load()
    w, h = body.size
    for x in range(w):
        by = belly_y(x)
        if by is None:
            continue
        for y in range(int(by + LINE_W / 2) + 1, h):
            bp[x, y] = (0, 0, 0, 0)
    d = ImageDraw.Draw(body)
    for seg in NEW_BELLY_LINES:
        d.line(seg, fill=(0, 0, 0, 255), width=LINE_W, joint="curve")
        for p in (seg[0], seg[-1]):
            r = LINE_W // 2
            d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], fill=(0, 0, 0, 255))


NECK_UNDER_HEAD = 70   # how far the repainted neck reaches up under the head
NECK_SAMPLE = HEAD_FEATHER + 3   # clean neck row (below the head's feather) that is extended upward


def extend_neck(body):
    """Neck art for under the head: everything above a clean row just below the head|neck cut is
    replaced by that row, extended straight up along the cut normal. Outlines and the throat
    band continue upward, and the head's details (chin crease, jaw shadow, eye) are not copied, so
    nothing doubles up or pokes out when the head turns. Returns (image, mask of the extension)."""
    (x1, y1), (x2, y2) = CUT_A
    n = math.hypot(x2 - x1, y2 - y1)
    nx, ny = -(y2 - y1) / n, (x2 - x1) / n                    # unit normal toward the neck side
    out = body.copy()
    op, bp = out.load(), body.load()
    w, h = body.size
    ext = Image.new("L", body.size, 0)
    ep = ext.load()
    for y in range(0, 360):
        for x in range(0, 500):
            d = signed((x, y), CUT_A)
            if not (-NECK_UNDER_HEAD < d < NECK_SAMPLE):
                continue
            k = NECK_SAMPLE - d
            sx, sy = int(round(x + nx * k)), int(round(y + ny * k))
            if 0 <= sx < w and 0 <= sy < h and bp[sx, sy][3]:
                op[x, y] = bp[sx, sy]
                ep[x, y] = 255
            else:
                op[x, y] = (0, 0, 0, 0)
    return out, ext


def split_body(body):
    """head / neck / torso / tail masks from the cut lines, with overlaps and feathering."""
    w, h = body.size
    masks = {k: Image.new("L", (w, h), 0) for k in ("head", "neck", "torso", "tail")}
    mp = {k: m.load() for k, m in masks.items()}
    ap = body.getchannel("A").load()

    def ramp(d):            # 1 inside (d<=0), fades to 0 at d=FEATHER
        return max(0.0, min(1.0, 1 - d / FEATHER))

    for y in range(h):
        for x in range(w):
            if not ap[x, y]:
                continue
            p = (x, y)
            dA, dB, dC = signed(p, CUT_A), signed(p, CUT_B), signed(p, CUT_C)
            if y < 360:  # head (soft, wide fade over the neck; smoothstep so the fade has no visible start)
                u = max(0.0, min(1.0, dA / HEAD_FEATHER))
                mp["head"][x, y] = int(255 * (1 - u * u * (3 - 2 * u)))
            if dA > -UNDER and dB < UNDER and x < 480 and y < 650:  # neck reaches under head and torso
                mp["neck"][x, y] = 255
            if dB > -FEATHER and dC < FEATHER:                     # torso, feathered at both ends
                mp["torso"][x, y] = int(255 * min(ramp(-dB), ramp(dC)))
            if dC > -UNDER:                                        # tail reaches under the torso
                mp["tail"][x, y] = 255
    return masks


def darken(img, k=0.68):
    r, g, b, a = img.split()
    f = lambda v: int(v * k)
    return Image.merge("RGBA", (r.point(f), g.point(f), b.point(f), a))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    rgba = matte(Image.open(CONCEPT).convert("RGB"))
    layers = {}
    leg_masks = {}
    for name, spec in LEGS.items():
        m = leg_region(rgba, spec)
        leg_masks[name] = m
        layers[name] = apply_alpha(rgba, feather_top(m.copy(), spec["top"]))
    body = rgba.copy()
    for name, spec in LEGS.items():
        repaint_behind(body, leg_masks[name], spec["top"])
    cut_below_belly(body)
    for name, m in split_body(body).items():
        layers[name] = apply_alpha(body, m)
    neck_art, neck_ext = extend_neck(body)
    neck_mask = split_body(body)["neck"]
    # Below the sample row keep the cut neck; above it use the repainted extension only.
    keep = Image.new("L", body.size, 0)
    kp, mp, xp = keep.load(), neck_mask.load(), neck_ext.load()
    for y in range(body.size[1]):
        for x in range(body.size[0]):
            if signed((x, y), CUT_A) >= NECK_SAMPLE:
                kp[x, y] = mp[x, y]
            elif y < 360 and x < 500:
                kp[x, y] = xp[x, y]
    layers["neck"] = apply_alpha(neck_art, keep)
    for far, (near, dx) in FAR.items():
        layers[far] = darken(ImageChops.offset(layers[near], dx, 0))
    order = ["leg_l", "arm_l", "tail", "neck", "torso", "head", "leg_r", "arm_r"]
    for name in order:
        layers[name].save(OUT / f"{name}.png")
    # previews: recomposed, and an exploded view
    comp = Image.new("RGBA", rgba.size, (255, 255, 255, 255))
    for name in order:
        comp.alpha_composite(layers[name])
    comp.save(OUT / "_recomposed.png")
    body.save(OUT / "_body_repainted.png")
    print("wrote", OUT)


if __name__ == "__main__":
    main()

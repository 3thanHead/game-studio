"""Shared logic for rigged-characters: spec loading, matting, anchors, layout, preview, Godot export.

Coordinates: pixels, y down (Godot 2D). Angles: degrees, positive = clockwise on screen.
"""
from __future__ import annotations

import json
import math
import sys
from collections import deque
from dataclasses import dataclass, field
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

SKILL_DIR = Path(__file__).resolve().parent.parent
STUDIO_TOOLS = SKILL_DIR.parent / "studio-assets" / "tools"
BACK_TINT = (0.70, 0.70, 0.78)


# --------------------------------------------------------------------------- spec
def find_project(start: Path) -> Path:
    for p in [start, *start.parents]:
        if (p / "project.godot").exists():
            return p
    raise SystemExit(f"no project.godot above {start}")


def load_spec(path: Path) -> dict:
    """Character spec + its rig template + its style preset, merged into one dict."""
    path = Path(path).resolve()
    spec = json.loads(path.read_text())
    spec["_path"] = path
    spec["_project"] = find_project(path.parent)
    rig_dir = SKILL_DIR / "templates" / "rigs" / spec.get("rig", "biped_side")
    rig = json.loads((rig_dir / "rig.json").read_text())
    spec["_anims"] = json.loads((rig_dir / "animations.json").read_text())
    styles = json.loads((SKILL_DIR / "styles.json").read_text())
    style = spec.get("style", "storybook")
    spec["_style"] = styles[style] if isinstance(style, str) else style
    omit = set(spec.get("omit", []))
    parts = {}
    for name, p in rig["parts"].items():
        if name in omit:
            continue
        p = dict(p)
        p["height"] = spec.get("proportions", {}).get(name, p["height"])
        p["prompt"] = spec.get("part_prompts", {}).get(name, p["prompt"])
        p["bg"] = spec.get("backgrounds", {}).get(name, p.get("bg", "magenta"))
        p["crop"] = spec.get("crops", {}).get(name)
        p.update(spec.get("part_overrides", {}).get(name, {}))  # e.g. {"leg": {"keep": [0, 0.78]}}
        parts[name] = p
    spec["_parts"] = parts
    bones = []
    for b in rig["bones"]:
        b = dict(b)
        for key in ("at", "pivot"):
            o = spec.get("anchors", {}).get(f"{b['name']}.{key}")
            if o is not None:
                b[key] = o
        b["rest"] = spec.get("rest", {}).get(b["name"], b.get("rest", 0))
        bones.append(b)
    spec["_bones"] = bones
    spec.setdefault("height_px", 384)
    spec.setdefault("seed", 4000)
    return spec


def char_dirs(spec: dict) -> dict[str, Path]:
    proj, c = spec["_project"], spec["character"]
    return {
        "incoming": proj / "assets" / "_incoming",
        "concept": proj / spec.get("concept", f"assets/concept/{c}/{c}_concept.png"),
        "parts": proj / "assets" / "characters" / c / "parts",
        "char": proj / "assets" / "characters" / c,
        "scene": proj / "scenes" / "characters" / f"{c}.tscn",
        "script": proj / "scripts" / "characters" / "rig_character.gd",
    }


def piece_map(spec: dict) -> dict[str, tuple[str, str]]:
    """piece name -> (part name, 'whole' | index within the split)."""
    out = {}
    for name, p in spec["_parts"].items():
        if "split" in p:  # 2 names (upper/lower) or 3 (upper/lower/foot); piece kind = index
            for i, piece in enumerate(p["split"]["names"]):
                out[piece] = (name, i)
        else:
            out[name] = (name, "whole")
    return out


# --------------------------------------------------------------------------- matting
KEY_WORDS = {"magenta": "pure magenta (#FF00FF)", "green": "pure bright green (#00FF00)"}


def _keyness(img: Image.Image, key: str) -> Image.Image:
    """How strongly each pixel is the key colour: magenta = min(R,B) - G, green = G - max(R,B)."""
    r, g, b = img.convert("RGB").split()
    if key == "green":
        return ImageChops.subtract(g, ImageChops.lighter(r, b))
    return ImageChops.subtract(ImageChops.darker(r, b), g)


def soft_matte(img: Image.Image, key: str = "magenta") -> Image.Image:
    """Remove a flat key-colour background with anti-aliased edges and colour despill."""
    img = img.convert("RGB")
    w, h = img.size
    m = _keyness(img, key)
    strong = m.point(lambda v: 255 if v > 60 else 0)
    # background = strong magenta connected to the border, plus very pure magenta anywhere (holes)
    fill = strong.copy()
    for x, y in [(x, 0) for x in range(0, w, 8)] + [(x, h - 1) for x in range(0, w, 8)] + \
                [(0, y) for y in range(0, h, 8)] + [(w - 1, y) for y in range(0, h, 8)]:
        if fill.getpixel((x, y)) == 255:
            ImageDraw.floodfill(fill, (x, y), 128)
    bg = ImageChops.lighter(fill.point(lambda v: 255 if v == 128 else 0), m.point(lambda v: 255 if v > 170 else 0))
    band = ImageChops.subtract(bg.filter(ImageFilter.MaxFilter(5)), bg)
    mv = sorted(m.point(lambda v: v).getdata())[-max(1, w * h // 4):]  # brightest quarter ~ background
    m_bg = max(80, mv[len(mv) // 2])
    rgb, mm, bgd, bd = list(img.getdata()), list(m.getdata()), list(bg.getdata()), list(band.getdata())
    out = []
    for (r, g, b), mag, isbg, isband in zip(rgb, mm, bgd, bd):
        if isbg:
            out.append((0, 0, 0, 0))
            continue
        a = 255
        if isband:
            a = max(0, min(255, int(255 * (1 - (mag - 15) / (m_bg - 15))))) if mag > 15 else 255
            if key == "green":
                g = min(g, max(r, b))  # despill: pull the green cast out of edge pixels
            elif r > g and b > g:  # despill: pull the magenta cast out of edge pixels
                s = min(r, b) - g
                r, b = r - s, b - s
        out.append((r, g, b, a))
    res = Image.new("RGBA", (w, h))
    res.putdata(out)
    return keep_main_components(res)


def hard_matte(img: Image.Image) -> Image.Image:
    sys.path.insert(0, str(STUDIO_TOOLS))
    from sprite_cleanup import key_magenta  # pixel-art keyer from studio-assets
    return keep_main_components(key_magenta(img))


def keep_main_components(img: Image.Image, frac: float = 0.03) -> Image.Image:
    """Drop stray specks: keep opaque islands at least `frac` of the largest one."""
    w, h = img.size
    alpha = img.getchannel("A").point(lambda v: 1 if v > 40 else 0)
    a = bytearray(alpha.tobytes())
    label = [0] * (w * h)
    sizes = [0]
    for start in range(w * h):
        if not a[start] or label[start]:
            continue
        lid = len(sizes)
        sizes.append(0)
        q = deque([start])
        label[start] = lid
        while q:
            i = q.popleft()
            sizes[lid] += 1
            x, y = i % w, i // w
            for j, ok in ((i - 1, x > 0), (i + 1, x < w - 1), (i - w, y > 0), (i + w, y < h - 1)):
                if ok and a[j] and not label[j]:
                    label[j] = lid
                    q.append(j)
    if len(sizes) <= 2:
        return img
    keep = {i for i, s in enumerate(sizes) if s >= frac * max(sizes)}
    px = list(img.getdata())
    for i, l in enumerate(label):
        if l and l not in keep:
            px[i] = (0, 0, 0, 0)
    img.putdata(px)
    return img


def trim(img: Image.Image, pad: int = 2) -> Image.Image:
    box = img.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()
    if not box:
        raise ValueError("part is empty after matting")
    x0, y0, x1, y1 = box
    return img.crop((max(0, x0 - pad), max(0, y0 - pad), min(img.width, x1 + pad), min(img.height, y1 + pad)))


def round_corners(img: Image.Image, radius: float = 0.28, feather: int = 3) -> Image.Image:
    """Soften the straight edges a crop box leaves: rounded-rectangle alpha mask, feathered."""
    w, h = img.size
    mask = Image.new("L", (w, h), 0)
    r = int(radius * min(w, h))
    ImageDraw.Draw(mask).rounded_rectangle((feather, feather, w - 1 - feather, h - 1 - feather), r, fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(feather))
    img = img.copy()
    img.putalpha(ImageChops.multiply(img.getchannel("A"), mask))
    return img


def clean_part(src: Path, spec: dict, part: dict) -> Image.Image:
    style = spec["_style"]
    raw = Image.open(src).convert("RGB")
    if part.get("method") == "crop":
        if not part.get("crop"):
            raise SystemExit(f"part needs a crop box: set \"crops\": {{\"<part>\": [left, top, right, bottom]}} "
                             f"(0..1 of the image) in the spec after looking at {src}")
        l, t, r, b = part["crop"]
        raw = raw.crop((round(l * raw.width), round(t * raw.height), round(r * raw.width), round(b * raw.height)))
    img = hard_matte(raw) if style.get("matte") == "hard" else soft_matte(raw, part.get("bg", "magenta"))
    if part.get("method") == "crop":
        img = round_corners(img)
    img = trim(img)
    H = spec["height_px"]
    target = part["height"] * H
    scale = target / (img.width if part.get("size_by") == "width" else img.height)
    size = (max(1, round(img.width * scale)), max(1, round(img.height * scale)))
    return img.resize(size, Image.NEAREST if style.get("filter") == "nearest" else Image.LANCZOS)


# --------------------------------------------------------------------------- anchors / layout
def _opaque_cols(img: Image.Image, y0: int, y1: int) -> list[int]:
    a = img.getchannel("A").crop((0, max(0, y0), img.width, min(img.height, y1 + 1)))
    box = a.point(lambda v: 255 if v > 64 else 0)
    w = box.width
    data = box.tobytes()
    return [x for x in range(w) if any(data[r * w + x] for r in range(box.height))]


def _opaque_rows(img: Image.Image, x0: int, x1: int) -> list[int]:
    a = img.getchannel("A").crop((max(0, x0), 0, min(img.width, x1 + 1), img.height))
    box = a.point(lambda v: 255 if v > 64 else 0)
    w = box.width
    data = box.tobytes()
    return [y for y in range(box.height) if any(data[y * w: (y + 1) * w])]


def _pick(vals: list[int], kw: str, fallback: float) -> float:
    if not vals:
        return fallback
    lo, hi = min(vals), max(vals)
    inset = 0.08 * (hi - lo)
    return {"c": (lo + hi) / 2, "l": lo + inset, "t": lo + inset, "r": hi - inset, "b": hi - inset}[kw]


def resolve_anchor(img: Image.Image, anchor: list, split_y) -> tuple[float, float]:
    W, H = img.size
    ax, ay = anchor
    band_w, band_h = max(2, int(0.04 * W)), max(2, int(0.04 * H))
    if ay in ("split", "split2"):  # first / second cut line of a split part
        cuts = split_y if isinstance(split_y, list) else ([split_y] if split_y is not None else [])
        idx = 1 if ay == "split2" else 0
        y = cuts[idx] if idx < len(cuts) else H / 2
    elif isinstance(ay, str):
        if isinstance(ax, str):
            raise ValueError(f"anchor {anchor}: x and y cannot both be measured")
        x = ax * W
        return x, _pick(_opaque_rows(img, int(x - band_w), int(x + band_w)), ay, H / 2)
    else:
        y = ay * H
    if isinstance(ax, str):
        return _pick(_opaque_cols(img, int(y - band_h), int(y + band_h)), ax, W / 2), y
    return ax * W, y


def round_caps(piece: Image.Image, kind: int, cuts: list, top: float, ov: float, cap_end: bool = False) -> Image.Image:
    """Round the overlap strips at a split's cut lines (elliptical caps) so bent joints look like ball
    joints instead of showing the square corners of the overlap."""
    piece = piece.copy()
    w, h = piece.size
    px = piece.load()

    def cap(cut_local: float, above: bool) -> None:
        row = min(max(int(round(cut_local)), 0), h - 1)
        xs = [x for x in range(w) if px[x, row][3] > 40]
        if not xs or ov < 1:
            return
        cx, a = (xs[0] + xs[-1]) / 2, (xs[-1] - xs[0]) / 2 + 1.5
        lo, hi = (row - ov, row) if above else (row, row + ov)
        for y in range(max(0, int(lo)), min(h, int(hi) + 1)):
            lim = a * math.sqrt(max(0.0, 1 - ((y - row) / ov) ** 2))
            for x in range(w):
                if abs(x - cx) > lim:
                    r, g, b, _ = px[x, y]
                    px[x, y] = (r, g, b, 0)

    if kind > 0:
        cap(cuts[kind - 1] - top, above=True)
    if kind < len(cuts):
        cap(cuts[kind] - top, above=False)
    elif cap_end:  # cropped end (e.g. the ankle when the foot is its own part)
        cap(h - 1 - ov, above=False)
    return piece


@dataclass
class Bone:
    name: str
    parent: str | None
    piece: str
    image: Image.Image          # cropped sprite texture
    offset: tuple[float, float]  # sprite top-left relative to the bone origin
    pos: tuple[float, float]     # rest position in the parent's space
    rest: float                  # rest rotation, degrees
    z: int
    tint: tuple | None
    length: float = 0.0
    angle: float = 90.0
    children: list = field(default_factory=list)


def build_layout(spec: dict, wholes: dict[str, Image.Image]) -> list[Bone]:
    wholes = dict(wholes)
    for name, prt in spec["_parts"].items():  # 'keep': [top, bottom] band of the image (e.g. leg without its foot)
        if prt.get("keep") and name in wholes:
            im = wholes[name]
            t, b = prt["keep"]
            wholes[name] = im.crop((0, round(t * im.height), im.width, round(b * im.height)))
        if prt.get("round_top") and name in wholes:  # dome the top above a joint (foot stump behind the shin)
            im = wholes[name]
            row = prt["round_top"] * im.height
            wholes[name] = round_caps(im, 1, [row], 0, row)
    pieces = piece_map(spec)
    split_px, crops, caps = {}, {}, {}
    for name, (part, kind) in pieces.items():
        img = wholes[part]
        sp = spec["_parts"][part].get("split")
        if sp:
            ats = sp["at"] if isinstance(sp["at"], list) else [sp["at"]]
            cuts, ov = [a * img.height for a in ats], sp["overlap"] * img.height
            split_px[part] = cuts
            top = 0 if kind == 0 else round(cuts[kind - 1] - ov)
            bottom = img.height if kind == len(cuts) else round(cuts[kind] + ov)
            box = (0, top, img.width, bottom)
            keep = spec["_parts"][part].get("keep")
            caps[name] = (kind, cuts, top, ov, bool(keep and keep[1] < 1))
        else:
            box = (0, 0, img.width, img.height)
        crops[name] = box
    bones: dict[str, Bone] = {}
    pivots: dict[str, tuple[float, float]] = {}
    for b in spec["_bones"]:
        if b["sprite"] not in pieces or (b.get("parent") and b["parent"] not in bones):
            continue
        part = pieces[b["sprite"]][0]
        img = wholes[part]
        piv = resolve_anchor(img, b["pivot"], split_px.get(part))
        pivots[b["name"]] = piv
        if b.get("parent"):
            par = bones[b["parent"]]
            ppart = pieces[par.piece][0]
            at = resolve_anchor(wholes[ppart], b["at"], split_px.get(ppart))
            pp = pivots[par.name]
            pos = (at[0] - pp[0], at[1] - pp[1])
            par.children.append(b["name"])
        else:
            pos = (0.0, 0.0)
        box = crops[b["sprite"]]
        bones[b["name"]] = Bone(
            name=b["name"], parent=b.get("parent"), piece=b["sprite"],
            image=round_caps(img.crop(box), *caps[b["sprite"]]) if b["sprite"] in caps else img.crop(box),
            offset=(box[0] - piv[0], box[1] - piv[1]), pos=pos, rest=float(b["rest"]), z=int(b.get("z", 0)),
            tint=BACK_TINT if b.get("tint") == "back" else None)
    for bone in bones.values():  # bone gizmo: towards first child, else down the sprite
        if bone.children:
            cx, cy = bones[bone.children[0]].pos
            bone.length, bone.angle = math.hypot(cx, cy), math.degrees(math.atan2(cy, cx))
        else:
            bone.length, bone.angle = 0.6 * bone.image.height, 90.0
    # ground: lowest opaque corner of the rest pose at y = 0
    order = list(bones.values())
    root = order[0]
    _, max_y = _bounds(order, {})
    root.pos = (0.0, -max_y)
    return order


# --------------------------------------------------------------------------- posing / preview
def _mat(tx: float, ty: float, deg: float) -> tuple:
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return (c, -s, tx, s, c, ty)


def _mul(a: tuple, b: tuple) -> tuple:
    return (a[0] * b[0] + a[1] * b[3], a[0] * b[1] + a[1] * b[4], a[0] * b[2] + a[1] * b[5] + a[2],
            a[3] * b[0] + a[4] * b[3], a[3] * b[1] + a[4] * b[4], a[3] * b[2] + a[4] * b[5] + a[5])


def world_mats(bones: list[Bone], pose: dict) -> dict[str, tuple]:
    """pose: bone -> (rot_offset_deg, (dx, dy)). Returns bone -> 2x3 world matrix."""
    mats: dict[str, tuple] = {}
    for b in bones:
        r, (dx, dy) = pose.get(b.name, (0.0, (0.0, 0.0)))
        local = _mat(b.pos[0] + dx, b.pos[1] + dy, b.rest + r)
        mats[b.name] = _mul(mats[b.parent], local) if b.parent else local
    return mats


def _bounds(bones: list[Bone], pose: dict) -> tuple[tuple, float]:
    mats = world_mats(bones, pose)
    xs, ys = [], []
    for b in bones:
        m = mats[b.name]
        for u, v in ((0, 0), (b.image.width, 0), (0, b.image.height), (b.image.width, b.image.height)):
            px, py = b.offset[0] + u, b.offset[1] + v
            xs.append(m[0] * px + m[1] * py + m[2])
            ys.append(m[3] * px + m[4] * py + m[5])
    return (min(xs), max(xs), min(ys)), max(ys)


def render(bones: list[Bone], pose: dict, size: tuple[int, int], origin: tuple[float, float],
           joints: bool = False, smooth: bool = True) -> Image.Image:
    canvas = Image.new("RGBA", size, (0, 0, 0, 0))
    mats = world_mats(bones, pose)
    order = sorted(range(len(bones)), key=lambda i: (bones[i].z, i))
    for i in order:
        b = bones[i]
        m = mats[b.name]
        # sprite pixel (u, v) -> canvas: M * (offset + (u, v)) + origin; PIL needs the inverse
        a, bb, c, d, e, f = m
        tx = a * b.offset[0] + bb * b.offset[1] + c + origin[0]
        ty = d * b.offset[0] + e * b.offset[1] + f + origin[1]
        det = a * e - bb * d
        inv = (e / det, -bb / det, (bb * ty - e * tx) / det, -d / det, a / det, (d * tx - a * ty) / det)
        img = b.image
        if b.tint:
            r, g, bl, al = img.split()
            r, g, bl = (ch.point(lambda v, k=k: int(v * k)) for ch, k in zip((r, g, bl), b.tint))
            img = Image.merge("RGBA", (r, g, bl, al))
        layer = img.transform(size, Image.AFFINE, inv, resample=Image.BICUBIC if smooth else Image.NEAREST)
        canvas = Image.alpha_composite(canvas, layer)
    if joints:
        dr = ImageDraw.Draw(canvas)
        for b in bones:
            x, y = mats[b.name][2] + origin[0], mats[b.name][5] + origin[1]
            dr.ellipse((x - 4, y - 4, x + 4, y + 4), fill=(0, 200, 255, 255), outline=(0, 0, 0, 255))
    return canvas


def sample(anim: dict, t: float, bone_names: set, H: float) -> dict:
    keys = anim["keys"]
    def interp(vals):
        if t <= keys[0]:
            return vals[0]
        for i in range(1, len(keys)):
            if t <= keys[i]:
                k = (t - keys[i - 1]) / (keys[i] - keys[i - 1])
                a, b = vals[i - 1], vals[i]
                return [x + (y - x) * k for x, y in zip(a, b)] if isinstance(a, list) else a + (b - a) * k
        return vals[-1]
    pose = {}
    for name in bone_names:
        r = interp(anim.get("rot", {})[name]) if name in anim.get("rot", {}) else 0.0
        p = interp(anim.get("pos", {})[name]) if name in anim.get("pos", {}) else [0, 0]
        pose[name] = (r, (p[0] * H, p[1] * H))
    return pose


def contact_sheet(spec: dict, bones: list[Bone], frames: int = 6) -> Image.Image:
    H = spec["height_px"]
    cell = (int(H * 1.5), int(H * 1.35))
    origin = (cell[0] / 2, cell[1] - H * 0.12)
    anims = {k: v for k, v in spec["_anims"].items() if not k.startswith("_")}
    names = {b.name for b in bones}
    smooth = spec["_style"].get("filter") != "nearest"
    sheet = Image.new("RGBA", (cell[0] * (frames + 1), cell[1] * len(anims)), (236, 236, 230, 255))
    dr = ImageDraw.Draw(sheet)
    rest = render(bones, {}, cell, origin, joints=True, smooth=smooth)
    sheet.alpha_composite(rest, (0, 0))
    dr.text((6, 4), "rest + joints", fill=(0, 0, 0, 255))
    for row, (name, anim) in enumerate(anims.items()):
        for f in range(frames):
            t = anim["length"] * f / (frames if anim.get("loop") else frames - 1)
            img = render(bones, sample(anim, t, names, H), cell, origin, smooth=smooth)
            sheet.alpha_composite(img, (cell[0] * (f + 1), cell[1] * row))
        dr.text((cell[0] + 6, cell[1] * row + 4), name, fill=(0, 0, 0, 255))
        dr.line((0, cell[1] * row + origin[1], sheet.width, cell[1] * row + origin[1]), fill=(170, 170, 160, 255))
    return sheet


# --------------------------------------------------------------------------- Godot export
def _f(v: float) -> str:
    s = f"{v:.4f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def bone_paths(bones: list[Bone]) -> dict[str, str]:
    paths: dict[str, str] = {}
    for b in bones:
        paths[b.name] = f"{paths[b.parent]}/{b.name}" if b.parent else f"Skeleton2D/{b.name}"
    return paths


def write_anim_library(spec: dict, bones: list[Bone], path: Path) -> None:
    H = spec["height_px"]
    paths = bone_paths(bones)
    by = {b.name: b for b in bones}
    anims = {k: v for k, v in spec["_anims"].items() if not k.startswith("_")}
    anims = {"RESET": {"length": 0.001, "loop": False, "keys": [0]}, **anims}
    out = ['[gd_resource type="AnimationLibrary" format=3]', ""]
    for name, a in anims.items():
        out += [f'[sub_resource type="Animation" id="Animation_{name}"]', f'resource_name = "{name}"',
                f"length = {_f(a['length'])}", f"loop_mode = {1 if a.get('loop') else 0}", "step = 0.025"]
        if a.get("_speed_px_s"):  # ground speed at which the feet stay planted (see gait.py)
            out.append(f"metadata/ground_speed = {a['_speed_px_s']}")
        n = 0
        times = "PackedFloat32Array(" + ", ".join(_f(t) for t in a["keys"]) + ")"
        trans = "PackedFloat32Array(" + ", ".join("1" for _ in a["keys"]) + ")"
        interp = 2 if a.get("loop") else 1
        for b in bones:  # key every bone so switching animations never leaves a stale pose
            vals = a.get("rot", {}).get(b.name, [0] * len(a["keys"]))
            values = ", ".join(_f(math.radians(b.rest + v)) for v in vals)
            out += _track(n, f"{paths[b.name]}:rotation", interp, times, trans, values)
            n += 1
        root = bones[0]
        pv = a.get("pos", {}).get(root.name, [[0, 0]] * len(a["keys"]))
        values = ", ".join(f"Vector2({_f(root.pos[0] + dx * H)}, {_f(root.pos[1] + dy * H)})" for dx, dy in pv)
        out += _track(n, f"{paths[root.name]}:position", interp, times, trans, values)
        out.append("")
    out.append("[resource]")
    out.append("_data = {")
    out.append(",\n".join(f'&"{n}": SubResource("Animation_{n}")' for n in anims))
    out.append("}")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(out) + "\n")


def _track(n: int, node_path: str, interp: int, times: str, trans: str, values: str) -> list[str]:
    p = f"tracks/{n}/"
    return [f'{p}type = "value"', f"{p}imported = false", f"{p}enabled = true",
            f'{p}path = NodePath("{node_path}")', f"{p}interp = {interp}", f"{p}loop_wrap = true",
            f"{p}keys = {{", f'"times": {times},', f'"transitions": {trans},', '"update": 0,',
            f'"values": [{values}]', "}"]


def write_scene(spec: dict, bones: list[Bone], scene: Path, lib_res: str, part_res: dict[str, str],
                script_res: str) -> None:
    ext = [f'[ext_resource type="Script" path="{script_res}" id="script"]',
           f'[ext_resource type="AnimationLibrary" path="{lib_res}" id="anims"]']
    for piece, res in part_res.items():
        ext.append(f'[ext_resource type="Texture2D" path="{res}" id="tex_{piece}"]')
    root_name = "".join(w.capitalize() for w in spec["character"].split("_"))
    filt = 1 if spec["_style"].get("filter") == "nearest" else 2
    out = ["[gd_scene format=3]", "", *ext, "",
           f'[node name="{root_name}" type="Node2D"]', f"texture_filter = {filt}", 'script = ExtResource("script")', "",
           '[node name="Skeleton2D" type="Skeleton2D" parent="."]', ""]
    paths = bone_paths(bones)
    for b in bones:
        parent = paths[b.parent] if b.parent else "Skeleton2D"
        r = math.radians(b.rest)
        c, s = math.cos(r), math.sin(r)
        out += [f'[node name="{b.name}" type="Bone2D" parent="{parent}"]',
                f"position = Vector2({_f(b.pos[0])}, {_f(b.pos[1])})"]
        if b.rest:
            out.append(f"rotation = {_f(r)}")
        out += [f"rest = Transform2D({_f(c)}, {_f(s)}, {_f(-s)}, {_f(c)}, {_f(b.pos[0])}, {_f(b.pos[1])})",
                "auto_calculate_length_and_angle = false", f"length = {_f(max(1.0, b.length))}",
                f"bone_angle = {_f(b.angle)}", "",
                f'[node name="Sprite" type="Sprite2D" parent="{paths[b.name]}"]']
        if b.z:
            out.append(f"z_index = {b.z}")
        if b.tint:
            out.append(f"modulate = Color({_f(b.tint[0])}, {_f(b.tint[1])}, {_f(b.tint[2])}, 1)")
        out += [f'texture = ExtResource("tex_{b.piece}")', "centered = false",
                f"offset = Vector2({_f(b.offset[0])}, {_f(b.offset[1])})", ""]
    out += ['[node name="AnimationPlayer" type="AnimationPlayer" parent="."]',
            'libraries = {', '&"": ExtResource("anims")', '}', 'autoplay = &"idle"', ""]
    scene.parent.mkdir(parents=True, exist_ok=True)
    scene.write_text("\n".join(out))

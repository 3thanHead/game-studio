"""Turn a raw generated image into a game-ready sprite. Requires Pillow (py -m pip install pillow).

Usage:
  py sprite_cleanup.py <in.png> <out.png> [--remove-bg | --key-magenta] [--tolerance 40]
                       [--pixel 8] [--palette 16] [--trim] [--size 64x64] [--pad 0]

Steps run in this order:
  --remove-bg   flood-fill the background from the four corners to transparent
                (works best with prompts that ask for a plain/white background)
  --remove-shadow  also clear gray drop shadows connected to the background
  --pixel N     snap to a true pixel grid: shrink by N with nearest-neighbor
                (pixel-art-xl output is roughly 8x upscaled, so 8 is a good start)
  --palette K   reduce to K colors (alpha is kept)
  --trim        crop away transparent edges
  --size WxH    fit inside WxH (nearest-neighbor if --pixel was used), centered on a transparent canvas
  --pad P       transparent padding around the result, in pixels
"""
import argparse
from collections import deque

from PIL import Image


def is_shadow(r: int, g: int, b: int) -> bool:
    """Light-to-mid gray with almost no color, the typical generated drop shadow."""
    return max(r, g, b) - min(r, g, b) < 18 and 90 < (r + g + b) / 3 < 235


def remove_bg(img: Image.Image, tol: int, shadow: bool = False) -> Image.Image:
    img = img.convert("RGBA")
    px = img.load()
    w, h = img.size
    seen = bytearray(w * h)
    q = deque()
    for x, y in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
        q.append((x, y, px[x, y][:3]))
    while q:
        x, y, ref = q.popleft()
        if x < 0 or y < 0 or x >= w or y >= h or seen[y * w + x]:
            continue
        r, g, b, _ = px[x, y]
        if abs(r - ref[0]) + abs(g - ref[1]) + abs(b - ref[2]) > tol and not (shadow and is_shadow(r, g, b)):
            continue
        seen[y * w + x] = 1
        px[x, y] = (r, g, b, 0)
        q.extend(((x + 1, y, ref), (x - 1, y, ref), (x, y + 1, ref), (x, y - 1, ref)))
    return img


def is_magenta(r: int, g: int, b: int, strict: bool = True) -> bool:
    """Magenta/purple chroma-key background, including its dark shadow and noisy gradient."""
    gap = 70 if strict else 35
    return r > 70 and b > 70 and r - g > gap and b - g > gap and abs(r - b) < 110


def key_magenta(img: Image.Image) -> Image.Image:
    """Clear magenta background connected to the image border, then erode the blended fringe."""
    img = img.convert("RGBA")
    px = img.load()
    w, h = img.size
    seen = bytearray(w * h)
    q = deque((x, y) for x in range(w) for y in (0, h - 1))
    q.extend((x, y) for y in range(h) for x in (0, w - 1))
    while q:
        x, y = q.popleft()
        if x < 0 or y < 0 or x >= w or y >= h or seen[y * w + x]:
            continue
        r, g, b, _ = px[x, y]
        if not is_magenta(r, g, b):
            continue
        seen[y * w + x] = 1
        px[x, y] = (r, g, b, 0)
        q.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    for _ in range(2):  # fringe: edge pixels still tinted by the background
        clear = []
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                if a and is_magenta(r, g, b, strict=False) and any(
                        0 <= x + dx < w and 0 <= y + dy < h and px[x + dx, y + dy][3] == 0
                        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    clear.append((x, y))
        for x, y in clear:
            r, g, b, _ = px[x, y]
            px[x, y] = (r, g, b, 0)
    return img


def quantize(img: Image.Image, k: int) -> Image.Image:
    img = img.convert("RGBA")
    alpha = img.getchannel("A").point(lambda a: 255 if a >= 128 else 0)
    # Build the palette from visible pixels only, so the removed background doesn't eat colors.
    flat = getattr(Image.Image, "get_flattened_data", Image.Image.getdata)  # Pillow 14 renames getdata
    opaque = [p[:3] for p, a in zip(flat(img), flat(alpha)) if a]
    if not opaque:
        return img
    sample = Image.new("RGB", (len(opaque), 1))
    sample.putdata(opaque)
    palette = sample.quantize(colors=k, method=Image.Quantize.MEDIANCUT)
    rgb = img.convert("RGB").quantize(palette=palette, dither=Image.Dither.NONE).convert("RGB")
    rgb.putalpha(alpha)
    return rgb


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("src")
    p.add_argument("dst")
    p.add_argument("--remove-bg", action="store_true")
    p.add_argument("--key-magenta", action="store_true", help="chroma-key a magenta background (generate on '#FF00FF')")
    p.add_argument("--tolerance", type=int, default=40)
    p.add_argument("--remove-shadow", action="store_true", help="with --remove-bg, also clear gray drop shadows touching the background")
    p.add_argument("--pixel", type=int, default=0)
    p.add_argument("--palette", type=int, default=0)
    p.add_argument("--trim", action="store_true")
    p.add_argument("--size", default=None)
    p.add_argument("--pad", type=int, default=0)
    a = p.parse_args()

    img = Image.open(a.src).convert("RGBA")
    if a.key_magenta:
        img = key_magenta(img)
    if a.remove_bg:
        img = remove_bg(img, a.tolerance, a.remove_shadow)
    if a.pixel > 1:
        img = img.resize((img.width // a.pixel, img.height // a.pixel), Image.Resampling.NEAREST)
    if a.palette:
        img = quantize(img, a.palette)
    if a.trim and (box := img.getbbox()):
        img = img.crop(box)
    if a.size:
        tw, th = (int(v) for v in a.size.lower().split("x"))
        scale = min(tw / img.width, th / img.height)
        resample = Image.Resampling.NEAREST if a.pixel > 1 else Image.Resampling.LANCZOS
        img = img.resize((max(1, round(img.width * scale)), max(1, round(img.height * scale))), resample)
        canvas = Image.new("RGBA", (tw, th), (0, 0, 0, 0))
        canvas.paste(img, ((tw - img.width) // 2, (th - img.height) // 2))
        img = canvas
    if a.pad:
        canvas = Image.new("RGBA", (img.width + 2 * a.pad, img.height + 2 * a.pad), (0, 0, 0, 0))
        canvas.paste(img, (a.pad, a.pad))
        img = canvas
    img.save(a.dst)
    print(f"{a.dst} {img.width}x{img.height}")


if __name__ == "__main__":
    main()

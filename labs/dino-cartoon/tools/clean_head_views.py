"""Clean the Kontext head views (front, three-quarter) for the turn and place them as rig parts.

Magenta key with unmixing: each pixel is treated as fg*(1-a) + magenta*a, with
a = (min(r, b) - g) / 255. Magenta connected to the image border is background (alpha = 1 - a,
colour unmixed). Magenta enclosed by outlines (Kontext paints the eye whites magenta) is turned
into white instead. The view is then scaled and placed on the concept canvas so the bottom-centre
of the head sits on the head|neck joint, ready for make_psd.mjs.

Usage: py tools/clean_head_views.py
"""
from collections import deque
from pathlib import Path

from PIL import Image

PROJ = Path(__file__).resolve().parent.parent
INC = PROJ / "assets/_incoming"
PARTS = PROJ / "assets/characters/dinosaur/parts"
VIEWS = {
    # name: (source, head width on the concept canvas, x offset of the face centre from the joint)
    "head_front": ("dinosaur_head_front_20261114_215425_03.png", 205, 0),
    "head_threequarter": ("dinosaur_head_front_20261114_215425_04.png", 235, -28),
}
JOINT = (305, 262)        # head|neck joint on the concept canvas (head bone origin)
SINK = 26                 # the head's lower edge overlaps the neck by this much


def key(img):
    w, h = img.size
    px = img.load()
    amt = [[0.0] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y][:3]
            amt[y][x] = max(0.0, min(1.0, (min(r, b) - g) / 255.0))
    # background = magenta-ish pixels reachable from the border
    bg = [[False] * w for _ in range(h)]
    q = deque((x, y) for x in range(w) for y in (0, h - 1)) + deque((x, y) for y in range(h) for x in (0, w - 1))
    while q:
        x, y = q.popleft()
        if bg[y][x] or amt[y][x] < 0.25:
            continue
        bg[y][x] = True
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h and not bg[ny][nx]:
                q.append((nx, ny))
    # a pixel touching the background region counts as an edge pixel of the background too
    out = Image.new("RGBA", img.size)
    op = out.load()
    for y in range(h):
        for x in range(w):
            r, g, b = px[x, y][:3]
            a = amt[y][x]
            near_bg = bg[y][x] or any(
                0 <= x + dx < w and 0 <= y + dy < h and bg[y + dy][x + dx] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if near_bg:
                # The generated magenta is noisy (a ~0.8..1), so remap: a >= 0.82 is fully clear.
                alpha = max(0.0, min(1.0, (0.82 - a) / 0.72))
                if alpha < 0.02:
                    continue
                fg = [(c - a * m) / max(0.05, 1.0 - a) for c, m in zip((r, g, b), (255, 0, 255))]
                op[x, y] = tuple(int(max(0, min(255, v))) for v in fg) + (int(alpha * 255),)
            else:                              # enclosed magenta -> white (eye whites)
                op[x, y] = (int(r), int(min(255, g + a * 255)), int(b), 255)
    return out


def main():
    for name, (src, width, dx) in VIEWS.items():
        im = key(Image.open(INC / src).convert("RGB"))
        bb = im.getchannel("A").point(lambda v: 255 if v > 200 else 0).getbbox()
        im = im.crop(bb)
        s = width / im.width
        im = im.resize((round(im.width * s), round(im.height * s)), Image.LANCZOS)
        canvas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
        x = JOINT[0] + dx - im.width // 2
        y = JOINT[1] + SINK - im.height
        canvas.alpha_composite(im, (x, y))
        canvas.save(PARTS / f"{name}.png")
        print(f"{name}: {im.size} at {x},{y}")


if __name__ == "__main__":
    main()

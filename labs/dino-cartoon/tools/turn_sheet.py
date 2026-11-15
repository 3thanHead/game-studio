"""Preview of the `turn` export with the second half mirrored about the skeleton origin, as
Godot does (it flips the rig's scale.x at T/2). Usage: py tools/turn_sheet.py rigs/_review/turn"""
import json
import sys

from PIL import Image, ImageDraw, ImageOps

base = sys.argv[1]
m = json.load(open(base + ".json"))
sh = Image.open(base + ".png")
fr = sorted(m["frames"].items())
n = len(fr)
W, H = fr[0][1]["sourceSize"]["w"], fr[0][1]["sourceSize"]["h"]
cols = 7
out = Image.new("RGB", (cols * W, ((n + cols - 1) // cols) * (H + 16)), "white")
d = ImageDraw.Draw(out)
for k, (name, f) in enumerate(fr):
    r = f["frame"]
    im = sh.crop((r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"]))
    px = f["pivot"]["x"] * r["w"]
    mirrored = k > n // 2
    if mirrored:
        im, px = ImageOps.mirror(im), r["w"] - px
    cell = Image.new("RGBA", (W, H), (255, 255, 255, 255))
    cell.alpha_composite(im, (int(W / 2 - px), 0))
    x, y = (k % cols) * W, (k // cols) * (H + 16)
    out.paste(cell.convert("RGB"), (x, y))
    d.line([(x + W // 2, y), (x + W // 2, y + H)], fill=(230, 200, 200))
    d.text((x + 4, y + H + 2), f"{k}" + (" mirrored" if mirrored else ""), fill=(0, 0, 0))
out.save(base + "_sheet.png")
print("wrote", base + "_sheet.png")

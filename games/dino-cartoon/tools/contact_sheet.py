"""Review sheet for an exported animation (export_sprite_sheet format json, layout grid, trim false).

Puts every frame on white with a ground line and ground ticks that scroll at the walk speed, so a
planted foot should stay still relative to the ticks. Frame index and time are labelled.
Usage: py tools/contact_sheet.py rigs/_review/walk [speed_units_per_s] [scale] [cols]
"""
import json
import sys

from PIL import Image, ImageDraw

base = sys.argv[1]
speed = float(sys.argv[2]) if len(sys.argv) > 2 else 0.0
scale = float(sys.argv[3]) if len(sys.argv) > 3 else 0.3
cols = int(sys.argv[4]) if len(sys.argv) > 4 else 4

sheet = Image.open(base + ".png").convert("RGBA")
meta = json.load(open(base + ".json"))
frames = sorted(meta["frames"].items(), key=lambda kv: int("".join(c for c in kv[0].split("_")[-1] if c.isdigit()) or 0))
fw, fh = frames[0][1]["sourceSize"]["w"], frames[0][1]["sourceSize"]["h"]
pivot = frames[0][1].get("pivot", {"x": 0.5, "y": 1})
ground_y = int(round(pivot["y"] * fh))                 # skeleton origin y = ground (setup feet sit ~58 units above)
rows = (len(frames) + cols - 1) // cols
out = Image.new("RGBA", (cols * fw, rows * (fh + 18)), (255, 255, 255, 255))
d = ImageDraw.Draw(out)
t = 0.0
for i, (name, f) in enumerate(frames):
    r = f["frame"]
    img = sheet.crop((r["x"], r["y"], r["x"] + r["w"], r["y"] + r["h"]))
    ox, oy = (i % cols) * fw, (i // cols) * (fh + 18)
    gy = oy + ground_y - int(58 * scale)
    d.line([(ox, gy), (ox + fw, gy)], fill=(150, 120, 90), width=2)
    shift = (speed * t * scale) % 40
    x = -40 + shift
    while x < fw:
        if x >= 0:
            d.line([(ox + x, gy), (ox + x, gy + 8)], fill=(150, 120, 90), width=2)
        x += 40
    out.alpha_composite(img, (ox + f["spriteSourceSize"]["x"], oy + f["spriteSourceSize"]["y"]))
    d.text((ox + 4, oy + fh + 2), f"{i}  t={t:.2f}s", fill=(0, 0, 0))
    d.rectangle([ox, oy, ox + fw - 1, oy + fh + 17], outline=(220, 220, 220))
    t += f.get("duration", 100) / 1000.0
out.convert("RGB").save(base + "_sheet.png")
print("wrote", base + "_sheet.png", len(frames), "frames")

"""Fügt mehrere Vorschaubilder (build/preview/<Id>.png) zu einem Bogen zusammen.
    python tools/modelgen/tests/contact_sheet.py out.png Id1 Id2 Id3 Id4 [--cols 2]"""
import os
import sys
from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
args = sys.argv[1:]
cols = 2
if "--cols" in args:
    i = args.index("--cols")
    cols = int(args[i + 1])
    del args[i:i + 2]
out, ids = args[0], args[1:]
imgs = [Image.open(os.path.join(ROOT, "build", "preview", f"{i}.png")).convert("RGB") for i in ids]
w, h = imgs[0].size
rows = (len(imgs) + cols - 1) // cols
sheet = Image.new("RGB", (w * cols, h * rows), "white")
dr = ImageDraw.Draw(sheet)
for k, (im, name) in enumerate(zip(imgs, ids)):
    x, y = (k % cols) * w, (k // cols) * h
    sheet.paste(im, (x, y))
    dr.rectangle([x, y, x + w - 1, y + h - 1], outline="black")
    dr.text((x + w // 2 - 30, y + 5), name, fill="red")
sheet.save(out)
print(out, sheet.size)

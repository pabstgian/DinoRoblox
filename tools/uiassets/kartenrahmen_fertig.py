# Nachbearbeitung der Blender-Rahmen: kräftigere Farben, dunkle Kante, Schein. Aufruf: python kartenrahmen_fertig.py
import os
import numpy as np
from PIL import Image, ImageFilter, ImageEnhance, ImageChops
D = os.path.join(os.path.dirname(__file__), "..", "..", "docs", "rahmen", "einfach")
GLOW = {"Limited": (255, 150, 40), "Season": (150, 80, 255), "Skelett": (120, 255, 40)}
EDGE = {"Limited": (40, 6, 4), "Season": (14, 4, 44), "Skelett": (22, 12, 4)}
for s in GLOW:
    for f in ("hoch", "breit"):
        im = Image.open(f"{D}/roh-{s}-{f}.png").convert("RGBA")
        k = im.width / ((124 if f == "hoch" else 240) + 16)  # Bildpunkte je Karten-Pixel
        a = im.getchannel("A")
        rgb = ImageEnhance.Contrast(ImageEnhance.Color(im.convert("RGB")).enhance(1.12)).enhance(1.05)
        rgb.putalpha(a)
        edge = a.filter(ImageFilter.MaxFilter(int(k * 0.9) * 2 + 1)).filter(ImageFilter.GaussianBlur(k * 0.25))
        glow = a.filter(ImageFilter.MaxFilter(int(k) * 2 + 1)).filter(ImageFilter.GaussianBlur(k * 1.8)).point(lambda v: int(v * 0.38))
        out = Image.new("RGBA", im.size, GLOW[s] + (0,))
        g = Image.new("RGBA", im.size, GLOW[s] + (255,)); g.putalpha(glow)
        e = Image.new("RGBA", im.size, EDGE[s] + (255,)); e.putalpha(edge)
        out = Image.alpha_composite(Image.alpha_composite(Image.alpha_composite(out, g), e), rgb)
        out.save(f"{D}/{s}-{f}.png", optimize=True)
        print(s, f, out.size, os.path.getsize(f"{D}/{s}-{f}.png") // 1024, "KB")

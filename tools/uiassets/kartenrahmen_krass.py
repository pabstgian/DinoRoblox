# Rendert die Prunk-Rahmen und bearbeitet sie nach (Farbe, dunkle Kante, Schein) + Vorschau.
# Aufruf: python kartenrahmen_krass.py [Samples] [Stil ...]
import glob, os, subprocess, sys
from PIL import Image, ImageFilter, ImageEnhance, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(HERE, "..", "..", "docs", "rahmen", "krass")
B = glob.glob("C:/Program Files/Blender Foundation/*/blender.exe")[-1]
GLOW = {"Limited": (255, 160, 40), "Season": (160, 90, 255), "Skelett": (120, 255, 50), "Christmas": (255, 70, 80)}
EDGE = {"Limited": (52, 12, 2), "Season": (20, 6, 60), "Skelett": (32, 18, 6), "Christmas": (60, 4, 12)}
FILL = {"Limited": ((255, 206, 92), (214, 120, 30)), "Season": ((190, 130, 255), (110, 50, 220)), "Skelett": ((150, 220, 150), (50, 130, 80)), "Christmas": ((130, 205, 255), (50, 120, 210))}
os.makedirs(D + "/roh", exist_ok=True)
samples = sys.argv[1] if len(sys.argv) > 1 else "48"
for s in sys.argv[2:] or GLOW:
    for f in ("hoch", "breit"):
        raw = os.path.abspath(f"{D}/roh/{s}-{f}.png")
        r = subprocess.run([B, "--background", "--factory-startup", "--python", HERE + "/kartenrahmen.py", "--", s + "Krass", f, raw, "100", samples], capture_output=True, text=True)
        if "FERTIG" not in r.stdout:
            print(s, f, r.stdout[-300:], r.stderr[-900:]); sys.exit(1)
        im = Image.open(raw).convert("RGBA")
        k = im.width / ((124 if f == "hoch" else 240) + 48)
        a = im.getchannel("A")
        rgb = ImageEnhance.Contrast(ImageEnhance.Color(im.convert("RGB")).enhance(1.15)).enhance(1.06)
        rgb.putalpha(a)
        edge = a.filter(ImageFilter.MaxFilter(int(k * 0.9) * 2 + 1)).filter(ImageFilter.GaussianBlur(k * 0.25))
        glow = a.filter(ImageFilter.MaxFilter(int(k) * 2 + 1)).filter(ImageFilter.GaussianBlur(k * 2.4)).point(lambda v: int(v * 0.5))
        out = Image.new("RGBA", im.size, GLOW[s] + (0,))
        for c, m in ((GLOW[s], glow), (EDGE[s], edge)):
            lay = Image.new("RGBA", im.size, c + (255,)); lay.putalpha(m); out = Image.alpha_composite(out, lay)
        Image.alpha_composite(out, rgb).save(f"{D}/{s}-{f}.png", optimize=True)
        print(s, f, im.size, os.path.getsize(f"{D}/{s}-{f}.png") // 1024, "KB", flush=True)


def card(s, f, z):
    w, h = (124, 152) if f == "hoch" else (240, 110)
    im = Image.new("RGBA", (int((w + 48) * z), int((h + 48) * z)), (0, 0, 0, 0))
    g = Image.new("RGB", (1, 64)); t, b = FILL[s]
    for y in range(64): g.putpixel((0, y), tuple(int(t[i] + (b[i] - t[i]) * y / 63) for i in range(3)))
    m = Image.new("L", im.size, 0); ImageDraw.Draw(m).rounded_rectangle([24 * z, 24 * z, (24 + w) * z, (24 + h) * z], 10 * z, fill=255)
    im.paste(g.resize(im.size), (0, 0), m)
    d = ImageDraw.Draw(im); font = ImageFont.truetype("C:/Windows/Fonts/ariblk.ttf", int(12 * z))
    d.text(((24 + w / 2) * z, (24 + h * .8) * z), {"Skelett": "Skeleton"}.get(s, s), font=font, anchor="mm", fill="white", stroke_width=max(1, int(1.2 * z)), stroke_fill=(20, 20, 30))
    return Image.alpha_composite(im, Image.open(f"{D}/{s}-{f}.png").resize(im.size, Image.LANCZOS))


if all(os.path.exists(f"{D}/{s}-{f}.png") for s in GLOW for f in ("hoch", "breit")):
    v = Image.new("RGBA", (1800, 830), (38, 46, 68, 255))
    for i, s in enumerate(GLOW):
        for f, z, x, y in (("hoch", 2.5, 10, 10), ("hoch", 1, 0, 560), ("breit", 0.95, 165, 590)):
            c = card(s, f, z); v.alpha_composite(c, (i * 450 + x, y))
    v.convert("RGB").save(D + "/Vorschau.png")

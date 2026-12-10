# Inventar-Icon aus "Stylized Game Essentials" (02_inventory_menu.png, blauer Rucksack):
# freistellen, auf 512 px bringen und per Farbton-Drehung umfaerben (Schatten/Glanz bleiben).
# Aufruf: python bag.py <quelle.png> <ausgabe.png> <variante>
import sys, colorsys
from PIL import Image, ImageFilter

VARIANTS = {             # Zielfarbton (Grad), Saettigungs- und Helligkeitsfaktor[, Farbton-Streuung, Konturen abdunkeln]
    # 'index' = gleiches Blau wie das Index-Buch (Blue Book 1st: 33A8FF / 3386FF / 2461EA, Saettigung ~0.8)
    'index':   (216, 0.80, 1.00, 0.70, False),
    'rot':     (356, 0.95, 1.00),
    'orange':  (30, 1.00, 1.08),
    'gruen':   (104, 0.82, 0.88),
    'pink':    (320, 0.82, 1.00),
}
SRC_HUE = 212            # Farbton des Originals

def recolor(im, hue, sf, vf, spread=0.25, dark_lines=True):
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0: continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            if s < 0.22: continue                      # Reissverschluss, Weisspunkte bleiben
            # Farbton-Streuung des Originals stark zusammenziehen, damit nichts in Nachbarfarben kippt
            h = (hue / 360.0 + (h - SRC_HUE / 360.0) * spread) % 1.0
            s = min(1.0, s * sf); v = min(1.0, v * vf)
            if dark_lines and v < 0.55: v *= 0.72                     # Konturen dunkler, sonst wirken sie bei Warmtoenen braun
            r2, g2, b2 = colorsys.hsv_to_rgb(h, s, v)
            px[x, y] = (round(r2 * 255), round(g2 * 255), round(b2 * 255), a)
    return im

def square(im, size=512):
    im = im.crop(im.getbbox())
    side = max(im.size); pad = int(side * 0.04)
    c = Image.new('RGBA', (side + 2 * pad, side + 2 * pad), (0, 0, 0, 0))
    c.alpha_composite(im, ((c.width - im.width) // 2, (c.height - im.height) // 2))
    out = c.convert('RGBa').resize((size, size), Image.LANCZOS).convert('RGBA')
    rgb = out.convert('RGB').filter(ImageFilter.UnsharpMask(1.2, 50, 2)); rgb.putalpha(out.getchannel('A'))
    return rgb

if __name__ == '__main__':
    src, dst, name = sys.argv[1:4]
    im = Image.open(src).convert('RGBA')
    if name != 'blau': im = recolor(im, *VARIANTS[name])
    square(im).save(dst)

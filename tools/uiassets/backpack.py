# Inventar-Icon: Rucksack nach der Spieler-Referenz (kleines "Backpack"-Bild, 10.12.2026) als saubere Vektorformen
# neu gezeichnet, mit staerkerem Farbkontrast. Aufruf: python backpack.py <ausgabe.png>
import sys, math
from PIL import Image, ImageDraw, ImageFilter, ImageChops
OUT = sys.argv[1]
N = 2048                     # intern, Ausgabe 512
K = N / 600                  # Entwurf in 600er-Koordinaten
OX, OY = 10, 10
OUTLINE = (43, 24, 16, 255)
OW = int(5.2 * K)            # Randbreite

def P(pts): return [((x + OX) * K, (y + OY) * K) for x, y in pts]

def catmull(pts, closed=True, steps=24):
    out = []
    n = len(pts)
    rng = range(n) if closed else range(n - 1)
    for i in rng:
        p0 = pts[(i - 1) % n] if closed or i > 0 else pts[0]
        p1 = pts[i]; p2 = pts[(i + 1) % n]
        p3 = pts[(i + 2) % n] if closed or i + 2 < n else pts[-1]
        for s in range(steps):
            t = s / steps; t2 = t * t; t3 = t2 * t
            out.append(tuple(0.5 * ((2 * p1[j]) + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t2
                                    + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t3) for j in (0, 1)))
    if not closed: out.append(pts[-1])
    return out

def mask_poly(pts):
    m = Image.new('L', (N, N), 0); ImageDraw.Draw(m).polygon(catmull(P(pts)), fill=255); return m
def mask_rrect(x0, y0, x1, y1, r):
    m = Image.new('L', (N, N), 0)
    (a, b), (c, d) = P([(x0, y0), (x1, y1)])
    ImageDraw.Draw(m).rounded_rectangle([a, b, c, d], r * K, fill=255); return m
def mask_stroke(pts, w):
    m = Image.new('L', (N, N), 0); d = ImageDraw.Draw(m)
    line = catmull(P(pts), closed=False)
    r = w * K / 2
    for x, y in line: d.ellipse([x - r, y - r, x + r, y + r], fill=255)
    return m
def dilate(m, px):
    # schnelle runde Ausdehnung: Weichzeichnen, dann knapp ueber 0 schneiden, Kante leicht weich lassen
    g = m.filter(ImageFilter.GaussianBlur(px * 0.5))
    return g.point(lambda v: 0 if v < 6 else (255 if v > 30 else int((v - 6) * 255 / 24)))

img = Image.new('RGBA', (N, N), (0, 0, 0, 0))
def fill(m, color):
    img.paste(Image.new('RGBA', (N, N), color), (0, 0), m)
def part(m, base, shade=None, light=None, outline=True):
    if outline: fill(dilate(m, OW), OUTLINE)
    fill(m, base)
    if shade is not None: fill(ImageChops.multiply(m, shade[1]), shade[0])
    if light is not None: fill(ImageChops.multiply(m, light[1]), light[0])

def H(h): h = h.lstrip('#'); return tuple(int(h[i:i+2], 16) for i in (0, 2, 4)) + (255,)
# Farben (Kontrast verstaerkt gegenueber der Referenz)
FLAP, FLAP_S, FLAP_L = H('FFD69A'), H('F0AE62'), H('FFF0CF')
GUSSET, GUSSET_S = H('D97A2E'), H('A9521B')
BODY, BODY_S, BODY_L = H('D9672A'), H('A8461A'), H('F08C47')
STRAP_F = H('C97A3C')        # Riemen auf der Klappe
STRAP_B = H('7E3412')        # Riemen am Unterteil (dunkles Leder)
BUCKLE, BUCKLE_S = H('FFE9B8'), H('E3B66A')
HANDLE, HANDLE_S = H('E58C3E'), H('B5601F')

# 1) Tragegriff (hinten) und Seitenriemen
handle = mask_stroke([(282, 128), (286, 58), (330, 30), (378, 50), (390, 118)], 24)
part(handle, HANDLE, shade=(HANDLE_S, mask_stroke([(352, 36), (380, 58), (390, 118)], 12)))
side = mask_stroke([(385, 160), (428, 236), (458, 336), (476, 436), (474, 506), (436, 530)], 26)
part(side, HANDLE, shade=(HANDLE_S, mask_stroke([(438, 250), (466, 340), (482, 440), (478, 506)], 11)))

# 2) Unterteil
body = mask_poly([(80, 300), (58, 380), (66, 470), (118, 526), (250, 538), (362, 526), (414, 474), (414, 334), (392, 292)])
body_shade = mask_poly([(330, 280), (430, 300), (436, 480), (380, 540), (318, 548), (344, 430)])
body_light = mask_poly([(62, 330), (118, 330), (124, 420), (110, 500), (62, 480)])
part(body, BODY, shade=(BODY_S, body_shade), light=(BODY_L, body_light))

# 3) Seitenfalte der Klappe
gusset = mask_poly([(318, 116), (372, 126), (404, 178), (410, 282), (392, 334), (326, 326)])
part(gusset, GUSSET, shade=(GUSSET_S, mask_poly([(372, 140), (420, 170), (420, 320), (380, 345), (384, 240)])))

# 4) Klappe
flap = mask_poly([(84, 142), (112, 104), (200, 94), (318, 100), (344, 140), (344, 304), (304, 322), (252, 306),
                  (200, 322), (140, 306), (82, 322), (68, 250), (70, 172)])
flap_shade = mask_poly([(60, 262), (360, 262), (360, 340), (60, 340)])
flap_light = mask_poly([(70, 90), (330, 90), (330, 150), (210, 160), (70, 175)])
part(flap, FLAP, shade=(FLAP_S, flap_shade), light=(FLAP_L, flap_light))
# Naht entlang der Klappenkante
d = ImageDraw.Draw(img)
seam = catmull(P([(92, 290), (140, 288), (200, 302), (252, 288), (304, 302), (332, 286)]), closed=False)
for i in range(0, len(seam) - 6, 14):
    d.line([seam[i], seam[i + 6]], fill=H('C98A4A'), width=int(3.2 * K))

# 5) Riemen und Schnallen
for x in (98, 218):
    part(mask_rrect(x, 214, x + 44, 312, 16), STRAP_F)
    part(mask_rrect(x - 2, 322, x + 46, 474, 10), STRAP_B)
    part(mask_rrect(x - 12, 386, x + 56, 424, 8), BUCKLE, shade=(BUCKLE_S, mask_rrect(x - 12, 410, x + 56, 424, 6)))
    fill(mask_rrect(x + 6, 398, x + 38, 412, 4), OUTLINE)

# 6) Glanzpunkte
fill(ImageChops.multiply(flap, mask_poly([(112, 112), (160, 110), (160, 134), (112, 136)])), H('FFFFFF'))
fill(ImageChops.multiply(body, mask_poly([(78, 348), (94, 346), (96, 384), (80, 386)])), H('FFC08A'))

out = img.resize((512, 512), Image.LANCZOS)
bb = out.getbbox(); out = out.crop(bb)
side_len = max(out.size); pad = int(side_len * 0.04)
c = Image.new('RGBA', (side_len + 2 * pad, side_len + 2 * pad), (0, 0, 0, 0))
c.alpha_composite(out, ((c.width - out.width) // 2, (c.height - out.height) // 2))
c.resize((512, 512), Image.LANCZOS).save(OUT)
print('ok')

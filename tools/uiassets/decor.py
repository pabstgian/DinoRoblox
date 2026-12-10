# Blaetter- und Wurzel-Ecken fuer Fenster (Urwald & Bernstein).
# Blaetter: Leaf/Golden Leaf aus dem Free Icon Pack (UiPictures). Ranken und Wurzeln: gezeichnet im gleichen Stil
# (dunkler Rand #0D0E12 wie die UI, zweifarbig mit Glanzkante). Aufruf: python decor.py <UiPictures-Entpackt> <Ausgabe>
import sys, os, math, random
from PIL import Image, ImageDraw, ImageFilter
SRC, OUT = sys.argv[1], sys.argv[2]
LEAF = os.path.join(SRC, 'Free_Icon_Pack_v3.1__Basic_', 'Free Icon Pack v3.1 (Basic)', 'Nature', 'Leaf', '256px')
def leaf(name): return Image.open(os.path.join(LEAF, name + ' 256px.png')).convert('RGBA')
GREEN = [leaf('Leaf 1st'), leaf('Leaf 2nd')]
AMBER = [leaf('Golden Leaf 1st'), leaf('Golden Leaf 2nd')]
N = 1024  # intern doppelt, Ausgabe 512
OUTLINE = (13, 14, 18, 255)
A0 = math.degrees(math.atan2(-175, 70))  # Blatt-Achse (Stiel -> Spitze) im Original

def bez(p0, p1, p2, p3, n=220):
    pts = []
    for i in range(n + 1):
        t = i / n; u = 1 - t
        pts.append((u*u*u*p0[0] + 3*u*u*t*p1[0] + 3*u*t*t*p2[0] + t*t*t*p3[0],
                    u*u*u*p0[1] + 3*u*u*t*p1[1] + 3*u*t*t*p2[1] + t*t*t*p3[1]))
    return pts

def stroke(img, pts, r0, r1, fill, dark, light, outline=7):
    d = ImageDraw.Draw(img)
    n = len(pts)
    rad = [r0 + (r1 - r0) * (i / (n - 1)) for i in range(n)]
    for (x, y), r in zip(pts, rad):
        d.ellipse([x - r - outline, y - r - outline, x + r + outline, y + r + outline], fill=OUTLINE)
    for (x, y), r in zip(pts, rad):
        d.ellipse([x - r, y - r, x + r, y + r], fill=dark)
    for (x, y), r in zip(pts, rad):
        rr = r * 0.78
        d.ellipse([x - rr - r * 0.12, y - rr - r * 0.18, x + rr - r * 0.12, y + rr - r * 0.18], fill=fill)
    for (x, y), r in zip(pts[::2], rad[::2]):
        rr = max(1.5, r * 0.2)
        d.ellipse([x - rr - r * 0.4, y - rr - r * 0.45, x + rr - r * 0.4, y + rr - r * 0.45], fill=light)

def place_leaf(img, src, at, theta, size, shadow=True):
    lf = src.resize((size, size), Image.LANCZOS).rotate(A0 - theta, resample=Image.BICUBIC, expand=True)
    cx = at[0] + math.cos(math.radians(theta)) * size * 0.36
    cy = at[1] + math.sin(math.radians(theta)) * size * 0.36
    x, y = int(cx - lf.width / 2), int(cy - lf.height / 2)
    if shadow:
        a = lf.split()[3].point(lambda v: int(v * 0.4))
        sh = Image.new('RGBA', lf.size, (0, 0, 0, 0)); sh.putalpha(a)
        sh = Image.composite(Image.new('RGBA', lf.size, (8, 20, 12, 255)), sh, a).filter(ImageFilter.GaussianBlur(6))
        sh.putalpha(a.filter(ImageFilter.GaussianBlur(6)))
        img.alpha_composite(sh, (x + 8, y + 12))
    # dunkler Rand wie die UI
    a = lf.split()[3]
    rim = Image.new('RGBA', lf.size, OUTLINE); rim.putalpha(a.filter(ImageFilter.MaxFilter(9)))
    img.alpha_composite(rim, (x, y))
    img.alpha_composite(lf, (x, y))

def along(pts, frac):
    i = int(frac * (len(pts) - 1)); j = min(len(pts) - 1, i + 1)
    (x0, y0), (x1, y1) = pts[i], pts[j]
    return (x0, y0), math.degrees(math.atan2(y1 - y0, x1 - x0))

def finish(img, name):
    out = img.resize((N // 2, N // 2), Image.LANCZOS)
    out.save(os.path.join(OUT, name + '.png'))
    out.transpose(Image.FLIP_LEFT_RIGHT).save(os.path.join(OUT, name[:-1] + 'r.png'))  # tl -> tr, bl -> br

os.makedirs(OUT, exist_ok=True)
random.seed(11)
STEM = ((96, 176, 58, 255), (40, 112, 34, 255), (170, 230, 120, 255))
ROOT = ((156, 98, 52, 255), (94, 56, 30, 255), (214, 160, 100, 255))
C = 330  # Fensterecke im Bild (intern)

# --- oben links: Ranke ueber die Ecke, Blaetter gebuendelt -------------------------------------------
tl = Image.new('RGBA', (N, N), (0, 0, 0, 0))
top = bez((C - 40, C + 10), (C + 140, C - 80), (C + 430, C + 50), (N - 40, C - 20))
side = bez((C + 10, C - 40), (C - 80, C + 170), (C + 50, C + 430), (C - 30, N - 50))
curl1 = bez((C + 300, C + 20), (C + 340, C + 190), (C + 200, C + 250), (C + 230, C + 140), 120)
curl2 = bez((C + 30, C + 330), (C + 170, C + 380), (C + 190, C + 250), (C + 110, C + 270), 120)
stroke(tl, side, 40, 13, *STEM)
stroke(tl, top, 42, 13, *STEM)
stroke(tl, curl1, 15, 7, *STEM, outline=6)
stroke(tl, curl2, 13, 6, *STEM, outline=6)
for frac, sgn, sz, src in [(0.16, -1, 300, GREEN[0]), (0.32, 1, 250, GREEN[1]), (0.48, -1, 230, AMBER[0]),
                           (0.62, 1, 210, GREEN[0]), (0.76, -1, 190, GREEN[1]), (0.9, 1, 150, AMBER[1])]:
    p, ang = along(top, frac); place_leaf(tl, src, p, ang + sgn * 60, sz)
for frac, sgn, sz, src in [(0.2, 1, 270, GREEN[1]), (0.4, -1, 230, GREEN[0]), (0.6, 1, 200, AMBER[1]),
                           (0.8, -1, 160, GREEN[1])]:
    p, ang = along(side, frac); place_leaf(tl, src, p, ang + sgn * 60, sz)
for th, sz, src in [(-160, 360, GREEN[0]), (-115, 330, GREEN[1]), (-205, 300, AMBER[0]), (-70, 280, GREEN[0]),
                    (-135, 240, AMBER[1])]:
    place_leaf(tl, src, (C - 10, C - 10), th, sz)
finish(tl, 'decor_tl')

# --- unten links: kraeftige Wurzeln aus der Ecke, ein paar Blaetter -----------------------------------
bl = Image.new('RGBA', (N, N), (0, 0, 0, 0))
B = N - C
roots = [
    (bez((C - 60, B + 30), (C + 140, B + 90), (C + 380, B - 10), (N - 30, B + 30)), 46, 12),
    (bez((C - 20, B + 60), (C + 200, B + 180), (C + 400, B + 130), (C + 580, B + 190)), 30, 9),
    (bez((C + 10, B + 20), (C - 100, B - 170), (C + 40, B - 400), (C - 30, 70)), 44, 12),
    (bez((C - 40, B + 10), (C - 180, B - 60), (C - 150, B - 260), (C - 240, B - 340)), 28, 8),
    (bez((C - 50, B + 50), (C - 170, B + 130), (C - 280, B + 100), (C - 320, B + 190)), 26, 8),
]
for pts, r0, r1 in roots:
    stroke(bl, pts, r0, r1, *ROOT)
# Rindenrillen
d = ImageDraw.Draw(bl)
for pts, r0, r1 in roots:
    for i in range(12, len(pts) - 20, 26):
        (x, y), (x2, y2) = pts[i], pts[i + 10]
        r = r0 + (r1 - r0) * i / len(pts)
        d.line([(x - r * 0.1, y + r * 0.25), (x2 - r * 0.1, y2 + r * 0.25)], fill=(94, 56, 30, 255), width=max(3, int(r * 0.18)))
stroke(bl, bez((C - 80, B + 30), (C - 30, B - 20), (C + 30, B + 10), (C + 70, B + 50), 60), 62, 48, *ROOT)
for th, sz, src in [(-125, 300, GREEN[0]), (-45, 260, GREEN[1]), (165, 230, AMBER[1]), (-175, 230, GREEN[1]),
                    (-85, 220, AMBER[0])]:
    place_leaf(bl, src, (C - 20, B + 10), th, sz)
p, ang = along(roots[0][0], 0.55); place_leaf(bl, GREEN[1], p, ang - 70, 190)
p, ang = along(roots[0][0], 0.8); place_leaf(bl, AMBER[0], p, ang + 70, 150)
p, ang = along(roots[2][0], 0.5); place_leaf(bl, GREEN[0], p, ang + 70, 180)
p, ang = along(roots[2][0], 0.75); place_leaf(bl, AMBER[1], p, ang - 70, 140)
finish(bl, 'decor_bl')
print('ok')

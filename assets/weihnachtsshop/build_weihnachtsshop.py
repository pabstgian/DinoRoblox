# Weihnachts-Huette (Christmas Shop) - Blender-Baukript (Blender 5.x, ohne Fenster).
# Aufruf: blender.exe -b --factory-startup -P build_weihnachtsshop.py -- <Ausgabeordner> [render]
# Gebaut wird nur aus Roblox-Grundformen (Quader, Keil, Zylinder, Kugel). huette.json enthaelt jede Form mit Farbe,
# Material und Gruppe. In Studio wird jede Gruppe zu einem Teil vereint (Union), nichts wird hochgeladen.
# Koordinaten wie in Roblox: x, y oben, Vorderseite -z, Boden y = 0. Einheit = Stud.
import bpy, bmesh, sys, os, json, math, random
from mathutils import Matrix, Vector, Euler

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["."]
OUT = ARGS[0]
os.makedirs(OUT, exist_ok=True)
R = random.Random(24)
P = []
pi = math.pi


def T(x=0, y=0, z=0, rx=0, ry=0, rz=0):
    """Wie CFrame.new(x,y,z) * CFrame.Angles(rx,ry,rz)."""
    return (Matrix.Translation((x, y, z)) @ Matrix.Rotation(rx, 4, "X") @ Matrix.Rotation(ry, 4, "Y")
            @ Matrix.Rotation(rz, 4, "Z"))


def add(kind, group, mat, color, size, m):
    P.append({"k": kind, "g": group, "m": mat, "c": color.lstrip("#"), "s": [abs(v) for v in size], "t": m.copy()})


def box(g, mat, c, size, m): add("B", g, mat, c, size, m)
def wedge(g, mat, c, size, m): add("W", g, mat, c, size, m)
def ball(g, mat, c, d, m): add("S", g, mat, c, (d, d, d), m)


def cyl(g, mat, c, r, length, m, axis="y"):
    """Zylinder, Achse x / y / z (lokal)."""
    q = {"x": Matrix(), "y": Matrix.Rotation(pi / 2, 4, "Z"), "z": Matrix.Rotation(pi / 2, 4, "Y")}[axis]
    add("C", g, mat, c, (length, r * 2, r * 2), m @ q)


def shade(c, k):
    c = c.lstrip("#")
    v = [int(c[i:i + 2], 16) for i in (0, 2, 4)]
    v = [max(0, min(255, round(a * k if k <= 1 else a + (255 - a) * (k - 1)))) for a in v]
    return "%02X%02X%02X" % tuple(v)


# ---------------------------------------------------------------- Farben
SNOW, SNOW2, SNOW3 = "D6E2F2", "E4ECF8", "BFD0E6"
LOG = ["8A5430", "7C4928", "965E38", "6F4124"]
PLANK = ["A36A3E", "955E35", "B07647", "8A5530"]
DARK = "4E2D1A"
RED, RED2, WHITE = "D42A36", "B01E2B", "EDF1F8"
GOLD, GOLD2 = "F2B33A", "C98A22"
GREEN, GREEN2, GREEN3 = "2A7A4B", "1F5F3B", "37935C"
STONE = ["7D8598", "6C7487", "8E96A8", "636B7E"]
TILE = ["8E2430", "A02B37", "7E1E2A", "96303C"]
WARM = "FFC25A"
ICE = "BFE2F7"
BULB = ["FF3030", "FFC21A", "14CC48", "2A8CFF", "FF50E0"]
PAPER = [("D9333F", "E6ECF5"), ("2E9E57", GOLD), ("2F8FE0", "E6ECF5"), (GOLD, "D9333F"), ("C94FC8", "E6ECF5"), ("F07A28", "E6ECF5")]


# ---------------------------------------------------------------- Bausteine
def bow(g, m, s, c):
    for q in (-1, 1):
        box(g, "S", c, (s, s * .62, s * .36), m @ T(q * s * .6, s * .1, 0, rz=q * .42))
        box(g, "S", shade(c, .8), (s * .5, s * .26, s * .38), m @ T(q * s * .66, s * .13, 0, rz=q * .42))
        box(g, "S", c, (s * .34, s * .95, s * .24), m @ T(q * s * .36, -s * .52, 0, rz=q * .4))
    box(g, "S", shade(c, .85), (s * .5, s * .5, s * .5), m)


def gift(g, m, w, h, idx, d=None):
    a, b = PAPER[idx % len(PAPER)]
    d = d or w
    lid = max(.16, h * .2)
    box(g, "S", a, (w, h, d), m @ T(0, h / 2, 0))
    box(g, "S", shade(a, 1.14), (w * 1.1, lid, d * 1.1), m @ T(0, h + lid / 2, 0))
    box(g, "S", b, (w * .2, h + .01, d + .07), m @ T(0, h / 2, 0))
    box(g, "S", b, (w + .07, h + .01, d * .2), m @ T(0, h / 2, 0))
    box(g, "S", b, (w * .2, lid + .06, d * 1.1 + .06), m @ T(0, h + lid / 2, 0))
    box(g, "S", b, (w * 1.1 + .06, lid + .06, d * .2), m @ T(0, h + lid / 2, 0))
    bow(g, m @ T(0, h + lid + w * .16, 0), w * .3, b)


def candy(g, m, r, h, n):
    """Zuckerstange: weisser Stab mit schraegen roten Streifen."""
    cyl(g, "S", WHITE, r, h, m @ T(0, h / 2, 0))
    for i in range(n):
        cyl(g, "S", RED, r * 1.12, h / n * .44, m @ T(0, h * (i + .5) / n, 0, rz=.2))


def cane(g, m, r, h, hook, n=6):
    """Gebogene Zuckerstange, Haken nach +x."""
    seg = h / n
    for i in range(n):
        cyl(g, "S", RED if i % 2 else WHITE, r, seg + .02, m @ T(0, seg * (i + .5), 0))
    k = 6
    for i in range(k):
        a0, a1 = pi - pi * i / k, pi - pi * (i + 1) / k
        p0 = Vector((hook + hook * math.cos(a0), h + hook * math.sin(a0), 0))
        p1 = Vector((hook + hook * math.cos(a1), h + hook * math.sin(a1), 0))
        d = p1 - p0
        cyl(g, "S", WHITE if i % 2 else RED, r, d.length + r * .55, m @ T(*((p0 + p1) / 2), rz=math.atan2(d.y, d.x)), "x")


def lantern(m, s):
    """Haengelaterne, Aufhaengung bei y = 0."""
    box("props", "M", DARK, (.12 * s, .8 * s, .12 * s), m @ T(0, -.4 * s, 0))
    box("props", "M", GOLD2, (.7 * s, .24 * s, .7 * s), m @ T(0, -.86 * s, 0))
    box("props", "M", GOLD, (1.15 * s, .24 * s, 1.15 * s), m @ T(0, -1.06 * s, 0))
    box("glow", "N", WARM, (.7 * s, 1.1 * s, .7 * s), m @ T(0, -1.7 * s, 0))
    for x in (-1, 1):
        for z in (-1, 1):
            box("props", "M", GOLD2, (.15 * s, 1.2 * s, .15 * s), m @ T(x * .42 * s, -1.7 * s, z * .42 * s))
    box("props", "M", GOLD, (1.1 * s, .22 * s, 1.1 * s), m @ T(0, -2.36 * s, 0))
    box("snow", "S", SNOW2, (.9 * s, .16 * s, .9 * s), m @ T(0, -.93 * s, 0))


def icicles(z0, z1, line, step, seed):
    """Pixel-Eiszapfen entlang z; line(z) -> (x, y)."""
    rr = random.Random(seed)
    z = z0
    while z < z1:
        x, y = line(z)
        h = rr.choice((.5, .8, 1.15, 1.5))
        box("ice", "I", ICE, (.34, h * .55, .34), T(x, y - h * .27, z))
        box("ice", "I", "D8F0FC", (.18, h * .6, .18), T(x, y - h * .75, z))
        z += step * rr.uniform(.8, 1.25)


def bulb(i, m, s=.42):
    box("bulb%d" % (i % 5), "N", BULB[i % 5], (s, s * 1.15, s), m)


def garland(p0, p1, sag, n, start=0, size=.62):
    """Tannen-Girlande mit Laempchen von p0 nach p1."""
    a, b = Vector(p0), Vector(p1)
    for i in range(n + 1):
        t = i / n
        p = a.lerp(b, t) - Vector((0, sag * 4 * t * (1 - t), 0))
        box("green", "S", (GREEN, GREEN2, GREEN3)[i % 3], (size * 1.25, size * .8, size * .85), T(*p, rx=i * 1.1, ry=i * .8, rz=.5 * (-1) ** i))
        if i % 2 == 1:
            bulb(start + i // 2, T(p.x, p.y - size * .3, p.z - size * .75), size * .6)


# ================================================================ 1. Steinsockel
box("base", "S", STONE[1], (16.4, .8, 11.6), T(0, .4, .5))
box("base", "S", STONE[3], (15.8, .4, 11), T(0, .95, .5))


def stones(x0, x1, make):
    x = x0
    i = 0
    while x < x1 - .3:
        w = min(R.uniform(1.25, 2.1), x1 - x)
        if x1 - x - w < .7:
            w = x1 - x
        make(x + w / 2, w - .12, R.uniform(.9, 1.1), i)
        x += w
        i += 1


for side in (-1, 1):
    stones(-8.4, 8.4, lambda c, w, h, i: box("base", "S", STONE[(i + side) % 4], (w, h, .7), T(c, h / 2, .5 + side * 5.75)))
    stones(-5.2, 6.2, lambda c, w, h, i: box("base", "S", STONE[(i * 3 + side) % 4], (.7, h, w), T(side * 8.15, h / 2, c)))
for x, z, w, d in ((-6.6, -5.35, 3.2, 1), (3.2, 6.4, 5, .9), (-4.6, 6.4, 3.4, .9), (8.3, 2.6, .9, 4), (-8.3, 3.6, .9, 3), (6.9, -5.35, 2.4, 1)):
    box("snow", "S", SNOW, (w, .3, d), T(x, 1.12, z))
    box("snow", "S", SNOW2, (w * .6, .28, d * .8), T(x + w * .08, 1.3, z))
# Holzboden
for i in range(8):
    box("wood", "W", PLANK[i % 4], (13.6 / 8 - .04, .16, 7.6), T(-6.8 + 13.6 / 8 * (i + .5), 1.2, 1.4))

# ================================================================ 2. Blockhaus-Waende (Rundholz mit gekreuzten Enden)
WX, ZB, ZF = 6.7, 5.0, -2.4
for i in range(7):
    y = 1.75 + i * 1.08
    c = LOG[i % 4]
    cyl("wood", "W", c, .58, WX * 2 + 1.9, T(0, y, ZB), "x")
    for s in (-1, 1):
        cyl("wood", "W", LOG[(i + 1 + (s > 0)) % 4], .58, ZB - ZF + 1.6, T(s * WX, y + .5, (ZB + ZF) / 2 + .55), "z")
        # helle Schnittflaechen
        cyl("wood", "W", "D9A868", .42, .06, T(s * (WX + .97), y, ZB), "x")
        cyl("wood", "W", "D9A868", .42, .06, T(s * WX, y + .5, ZB + 1.38), "z")
box("wood", "W", DARK, (WX * 2, 8, .3), T(0, 5.1, ZB - .5))
# Seitenfenster mit Laeden, Sims und Schnee
for s in (-1, 1):
    m = T(s * (WX + .62), 5.3, 1.9, ry=-s * pi / 2)  # lokal -z zeigt nach aussen
    m = T(s * (WX + .62), 5.3, 1.9) @ Matrix.Rotation(-s * pi / 2, 4, "Y")
    box("glow", "N", WARM, (2.5, 2.7, .2), m)
    for a in (-1, 1):
        box("trim", "S", WHITE, (.34, 3.2, .4), m @ T(a * 1.35, 0, -.05))
        box("trim", "S", WHITE, (3.05, .34, .4), m @ T(0, a * 1.45, -.05))
        box("trim", "S", RED2, (1.05, 3.1, .22), m @ T(a * 2.1, 0, -.05))
        for q in (-.95, 0, .95):
            box("trim", "S", RED, (.8, .72, .3), m @ T(a * 2.1, q, -.05))
    box("trim", "S", WHITE, (.2, 2.7, .3), m @ T(0, 0, -.02))
    box("trim", "S", WHITE, (2.5, .2, .3), m @ T(0, 0, -.02))
    box("wood", "W", DARK, (3.7, .35, .9), m @ T(0, -1.75, -.25))
    box("snow", "S", SNOW2, (3.5, .3, .8), m @ T(0, -1.45, -.3))
    box("snow", "S", SNOW2, (3.4, .35, .6), m @ T(0, 1.72, -.15))

# ================================================================ 3. Theke
CT = 4.05  # Oberkante
box("wood", "W", DARK, (13.6, 2.6, 1.7), T(0, 2.45, -3.55))
for i in range(9):
    w = 13.2 / 9
    box("wood", "W", PLANK[(i * 3) % 4], (w - .1, 2.2, .3), T(-6.6 + w * (i + .5), 2.45, -4.45))
box("wood", "W", LOG[3], (13.9, .4, .45), T(0, 1.4, -4.5))
box("wood", "W", "B67A48", (14.6, .5, 2.9), T(0, 3.8, -3.75))
box("trim", "M", GOLD, (14.7, .2, .16), T(0, 3.72, -5.2))
for s in (-1, 1):
    box("snow", "S", SNOW2, (2.1, .26, 1.1), T(s * 6.05, 4.12, -4.7))
    box("snow", "S", SNOW, (1.2, .22, .7), T(s * 6.3, 4.33, -4.75))
# Girlande an der Theke, in der Mitte Schleife
garland((-6.7, 3.45, -4.95), (-2.25, 3.45, -4.95), .95, 9, 0)
garland((-2.25, 3.45, -4.95), (2.25, 3.45, -4.95), .95, 9, 2)
garland((2.25, 3.45, -4.95), (6.7, 3.45, -4.95), .95, 9, 4)
for x in (-2.25, 2.25):
    bow("trim", T(x, 3.4, -5.25), .8, RED)

# ================================================================ 4. Pfosten als Zuckerstangen
for s in (-1, 1):
    x = s * 7.15
    box("base", "S", STONE[2], (1.9, .55, 1.9), T(x, 1.3, -4.3))
    box("trim", "M", GOLD, (1.6, .3, 1.6), T(x, 1.7, -4.3))
    candy("trim", T(x, 1.8, -4.3), .6, 7.0, 7)
    box("trim", "M", GOLD, (1.6, .4, 1.6), T(x, 8.8, -4.3))
    bow("trim", T(x, 6.6, -5.1), .85, GREEN)
box("wood", "W", LOG[1], (16, .9, 1), T(0, 9.25, -4.3))

# ================================================================ 5. Dach (First entlang z)
EX, EY, RY = 9.6, 8.7, 17.6
Z0, Z1 = -5.9, 6.6
SL = math.hypot(EX, RY - EY)
AN = math.atan2(RY - EY, EX)


def roof(s, u, lift, z):
    """Punkt auf der Dachflaeche: u von 0 (Traufe) bis SL (First)."""
    return T(s * EX, EY, z) @ T(0, 0, 0, rz=s * -AN) @ T(-s * u, lift, 0)


for s in (-1, 1):
    box("wood", "W", DARK, (SL + .1, .4, Z1 - Z0 - .5), roof(s, SL / 2, -.1, (Z0 + Z1) / 2))
    rows, cols = 7, 9
    for r in range(rows):
        u = (r + .5) * SL / rows
        for c in range(cols):
            w = (Z1 - Z0) / cols
            z = Z0 + w * (c + .5)
            box("roof", "S", TILE[(r * 5 + c * 3 + (r * c) % 3) % 4], (SL / rows + .35, .34, w - .07),
                roof(s, u - .1, .26, z) @ T(0, 0, 0, rz=s * .07))
    # Schneedecke: je Streifen verschieden weit herunter
    cols = 10
    w = (Z1 - Z0 + .5) / cols
    low = [6.6, 5.0, 3.6, 4.6, 6.4, 7.6, 6.2, 4.4, 3.4, 5.4] if s > 0 else [5.6, 4.0, 3.2, 4.8, 7.0, 7.9, 4.2, 5.4, 6.8, 5.2]
    for c in range(cols):
        z = Z0 - .25 + w * (c + .5)
        u0 = low[c]
        k = ((c * 7 + 3) % 5) * .05
        box("snow", "S", SNOW, (SL - u0, .6 + k, w + .01), roof(s, (SL + u0) / 2, .7, z))
        u1 = u0 + 1.3 + (c * 3 % 4) * .35
        box("snow", "S", SNOW2, (SL - u1, .5 + k, w + .012), roof(s, (SL + u1) / 2, 1.05 + k, z))
        if c % 2:
            u2 = u1 + 1.5 + (c % 3) * .5
            box("snow", "S", "ECF2FB", (SL - u2, .4, w * .8), roof(s, (SL + u2) / 2, 1.4 + k, z))
        box("snow", "S", SNOW3, (.55, .5, w * .82), roof(s, u0 - .15, .58, z))
    # Schnee an der Traufe
    for z, l in ((-3.6, 2.6), (.4, 3.4), (4.4, 2.2)):
        box("snow", "S", SNOW2, (1.1, .5, l), roof(s, .45, .68, z))
    box("trim", "S", WHITE, (.4, .7, Z1 - Z0), T(s * (EX + .05), EY - .1, (Z0 + Z1) / 2))
    icicles(Z0 + .5, Z1 - .3, lambda z, s=s: (s * (EX + .05), EY - .4), .95, 5 + s)
# Firstschnee
box("snow", "S", SNOW2, (2.4, 1, Z1 - Z0 + .7), T(0, RY + 1, (Z0 + Z1) / 2))
box("snow", "S", SNOW2, (1.3, .7, (Z1 - Z0) * .7), T(0, RY + 1.6, .9))

# Giebel vorn und hinten: Bretter, nach oben schmaler
for zz, back in ((-4.75, False), (5.35, True)):
    n = 8
    for i in range(n):
        y0 = 9.0 + i * (RY - 9.4) / n
        h = (RY - 9.4) / n
        half = EX * (RY - y0 - h * .55) / (RY - EY) - .3
        if half > .2:
            box("wood", "W", PLANK[(i * 3 + back) % 4], (half * 2, h - .06, .5), T(0, y0 + h / 2, zz))
    box("wood", "W", DARK, (12, .3, .3), T(0, 9.6, zz + (.1 if not back else -.1)))

# Ortgang: Lebkuchen-Balken mit Zuckerguss-Zacken und Laempchen
for zz, f in ((Z0 - .1, -1), (Z1 + .1, 1)):
    for s in (-1, 1):
        box("trim", "S", RED, (SL + .55, 1.05, .55), roof(s, SL / 2 - .05, -.2, zz))
        box("trim", "S", WHITE, (SL + .5, .3, .66), roof(s, SL / 2 - .05, .3, zz))
        n = 11
        for i in range(n):
            u = (i + .5) * SL / n
            cyl("trim", "S", WHITE, .42, .5, roof(s, u, -.72, zz), "z")
            if f < 0:
                bulb(i + (s > 0) * 2, roof(s, u, -.22, zz - .42), .46)
    # Schmuckblock an den Enden
    for s in (-1, 1):
        box("trim", "M", GOLD, (1.2, 1.2, .8), T(s * (EX - .1), EY - .25, zz, rz=pi / 4))

# ================================================================ 6. Stern auf dem Giebel (dreht sich)
SY = RY + 3.7
STAR_M = T(0, SY, Z0 + .7)
def star(g, m, rad, thick, c1, c2):
    """Fuenfzackiger Stern aus Keilen, jede Zacke halb hell, halb dunkel."""
    ri = rad * .46
    ap, hb = ri * math.cos(pi / 5), ri * math.sin(pi / 5)
    for i in range(5):
        k = m @ T(0, 0, 0, rz=i * 2 * pi / 5)
        for q in (-1, 1):
            turn = Matrix.Rotation(-q * pi / 2, 4, "Y")
            c = c1 if q > 0 else c2
            wedge(g, "N", c, (thick, rad - ap, hb), k @ T(q * hb / 2, (rad + ap) / 2, 0) @ turn)
            wedge(g, "N", c, (thick, ap, hb), k @ T(q * hb / 2, ap / 2, 0) @ turn @ Matrix.Rotation(pi, 4, "Z"))


star("star", STAR_M, 2.3, .45, "FFB21E", "F29A12")
star("star", STAR_M, 1.65, .75, "FFE07A", "FFCB45")
cyl("trim", "M", GOLD2, .16, 1.6, T(0, RY + 1.9, Z0 + .7))

# ================================================================ 7. Rundfenster mit Kranz im Giebel
WM = T(0, 14.5, -5.35)
cyl("glow", "N", WARM, 1.05, .3, WM, "z")
box("trim", "S", WHITE, (.18, 2.1, .4), WM)
box("trim", "S", WHITE, (2.1, .18, .4), WM)
for i in range(16):
    a = i * 2 * pi / 16
    box("green", "S", (GREEN, GREEN3, GREEN2)[i % 3], (.82, .62, .8), WM @ T(1.52 * math.cos(a), 1.52 * math.sin(a), -.25, rz=a + .5 * (-1) ** i))
    if i % 2:
        ball("trim", "S", RED if i % 4 == 1 else GOLD, .44, WM @ T(1.55 * math.cos(a), 1.55 * math.sin(a), -.72))
bow("trim", WM @ T(0, -1.5, -.85), .95, RED)

# ================================================================ 8. Schild
SM = T(0, 11.25, -6.75)
box("wood", "W", DARK, (12.2, 2.9, .5), SM @ T(0, 0, .2))
box("sign", "S", "1B2350", (11.3, 2.05, .3), SM @ T(0, 0, -.12))
for q in (-1, 1):
    box("trim", "M", GOLD, (12.3, .36, .7), SM @ T(0, q * 1.28, 0))
    box("trim", "M", GOLD, (.36, 2.9, .7), SM @ T(q * 6, 0, 0))
    for r in (-1, 1):
        box("trim", "M", GOLD2, (.75, .75, .85), SM @ T(q * 6, r * 1.28, 0, rz=pi / 4))
    box("wood", "W", LOG[0], (.5, .5, 1.7), SM @ T(q * 4.6, .2, .9))
    # Zuckerstangen links und rechts am Schild
    m = SM @ T(q * 6.85, -1.35, -.05) @ (Matrix.Rotation(0 if q > 0 else pi, 4, "Y"))
    cane("trim", m, .23, 2.3, .55, 6)
for x, w, h in ((-3.9, 3.6, .5), (-.6, 4.4, .38), (3.7, 4.2, .55)):
    box("snow", "S", SNOW2, (w, h, 1.05), SM @ T(x, 1.46 + h / 2, 0))
for x, h in ((-5, .6), (-3.8, .35), (2.6, .5), (4.7, .7)):
    box("snow", "S", SNOW, (.5, h, .82), SM @ T(x, 1.46 - h / 2, -.02))

# ================================================================ 9. Markise
AM = T(0, 9.75, -4.9) @ Matrix.Rotation(-.2, 4, "X")
n = 11
w = 14.3 / n
for i in range(n):
    x = -7.15 + w * (i + .5)
    c = RED if i % 2 == 0 else WHITE
    box("awning", "S", c, (w + .004, .32, 3.5), AM @ T(x, 0, -1.75))
    e = AM @ T(x, 0, -3.5)
    p = e.translation
    box("awning", "S", shade(c, .94), (w + .004, .5, .3), T(p.x, p.y - .2, p.z))
    cyl("awning", "S", shade(c, .94), w / 2, .3, T(p.x, p.y - .44, p.z), "z")
    if i % 2 == 1:
        bulb(i // 2, T(p.x, p.y - 1.2, p.z), .4)
p = (AM @ T(0, 0, -3.5)).translation
for x, wd in ((-5.2, 3.4), (.6, 4.8), (5.6, 2.7)):
    box("snow", "S", SNOW2, (wd, .4, 1.6), AM @ T(x, .3, -.9))
    box("snow", "S", SNOW, (wd * .7, .36, 1.0), AM @ T(x + .2, .26, -2.1))
for s in (-1, 1):
    box("wood", "W", DARK, (.35, .35, 3.6), AM @ T(s * 7.0, -.3, -1.75))
    lantern(T(s * 7.0, p.y - .35, p.z + .25), .95)

# ================================================================ 10. Kamin
KX, KZ = -5.0, 2.7
for i in range(8):
    y = 11.4 + i * .95
    box("roof", "S", ("9C4A3A", "8A3F32", "A85645")[i % 3], (2.3 - .06 * (i % 2), .88, 2.3 - .06 * (i % 2)), T(KX, y, KZ))
    box("roof", "S", "C9B8A8", (2.16, .1, 2.16), T(KX, y + .46, KZ))
box("base", "S", STONE[2], (2.9, .5, 2.9), T(KX, 19.1, KZ))
box("snow", "S", SNOW2, (2.7, .5, 2.7), T(KX, 19.55, KZ))
box("snow", "S", SNOW2, (1.9, .35, 1.9), T(KX + .2, 19.9, KZ))
box("base", "S", "2A2020", (1.1, .3, 1.1), T(KX, 20.05, KZ))

# ================================================================ 11. Regale mit Waren
for i, y in enumerate((3.4, 5.5, 7.5)):
    box("wood", "W", "B67A48", (11.6, .26, 1.7), T(0, y, 3.75))
    box("trim", "M", GOLD2, (11.6, .14, .12), T(0, y - .02, 2.88))
for x in (-5.9, -2.0, 2.0, 5.9):
    box("wood", "W", LOG[3], (.32, 7.6, 1.6), T(x, 4.9, 3.8))
G = [(-4.9, 0, 1.1, 1.1, 0), (-3.4, 0, 1.2, .9, 3), (3.1, 0, 1.2, 1.0, 1), (4.7, 0, 1.3, 1.15, 4),
     (-4.7, 1, 1.25, .95, 2), (-3.2, 1, .95, 1.1, 5), (3.3, 1, 1.0, 1.05, 3), (4.8, 1, 1.15, .8, 0),
     (-5.0, 2, .9, .7, 4), (-3.4, 2, 1.2, .65, 1), (3.0, 2, 1.0, .7, 2), (4.6, 2, 1.1, .65, 5), (-.7, 2, 1.0, .65, 0), (.9, 2, .9, .7, 1)]
for x, r, wd, h, c in G:
    gift("goods", T(x, (3.4, 5.5, 7.5)[r] + .13, 3.45, ry=R.uniform(-.25, .25)), wd, h, c)
# Glaeser mit Suessigkeiten auf der Theke (rechts vom Ei)
for k, (x, c) in enumerate(((5.0, "F07A28"), (6.1, "C94FC8"))):
    cyl("goods", "S", c, .4, .75, T(x, CT + .4, -3.3 + k * .15))
    cyl("goods", "S", WHITE, .43, .16, T(x, CT + .9, -3.3 + k * .15))
    cyl("goods", "S", RED if k else GREEN, .46, .22, T(x, CT + 1.06, -3.3 + k * .15))
    ball("goods", "M", GOLD, .3, T(x, CT + 1.28, -3.3 + k * .15))
# goldene Kasse
box("goods", "M", GOLD2, (1.7, .8, 1.3), T(-5.3, CT + .4, -3.3, ry=.25))
wedge("goods", "M", GOLD, (1.6, .8, 1.1), T(-5.3, CT + 1.2, -3.25, ry=.25))
box("goods", "S", "1B2350", (1.1, .5, .3), T(-5.35, CT + 1.75, -2.95, ry=.25))
# Podest fuer das Ei
cyl("trim", "M", GOLD2, 1.35, .24, T(2.75, CT + .12, -3.7))
cyl("trim", "M", GOLD, 1.12, .22, T(2.75, CT + .34, -3.7))

# ================================================================ 12. Verkaeufer: kleiner Dino mit Nikolausmuetze
D, D2, D3, BEL = "3FA66A", "2F8855", "58C283", "E9DCA6"
DM = T(-1.5, 2.75, -1.0, ry=-.05)
box("dino", "S", D, (2.3, 2.6, 2.0), DM @ T(0, .8, 0))
box("dino", "S", BEL, (1.5, 2.3, .3), DM @ T(0, .75, -.95))
for y in (.1, .65, 1.2):
    box("dino", "S", shade(BEL, .88), (1.5, .1, .34), DM @ T(0, y, -.96))
HM = DM @ T(0, 3.0, -.25)
box("dino", "S", D, (2.7, 1.9, 2.2), HM)
box("dino", "S", D, (2.2, 1.0, 1.4), HM @ T(0, -.05, -1.6))
box("dino", "S", D3, (2.0, .16, 1.0), HM @ T(0, .45, -1.72))
box("dino", "S", D2, (2.05, .5, 1.9), HM @ T(0, -.95, -1.15))
box("dino", "S", "8E2430", (1.8, .2, 1.4), HM @ T(0, -.62, -1.35))
for x in (-.8, -.4, 0, .4, .8):
    box("dino", "S", WHITE, (.2, .26, .2), HM @ T(x, -.62, -2.16))
for s in (-1, 1):
    box("dino", "S", D2, (.24, .24, .1), HM @ T(s * .5, .28, -2.3))
    box("dino", "S", WHITE, (.92, 1.0, .5), HM @ T(s * .72, .72, -1.12))
    box("dino", "S", "14141C", (.5, .72, .2), HM @ T(s * .66, .68, -1.36))
    box("dino", "S", WHITE, (.2, .24, .1), HM @ T(s * .66 - .1, .88, -1.45))
    # hochgezogene Brauen als froehlicher Bogen
    box("dino", "S", D2, (.5, .2, .4), HM @ T(s * .5, 1.52, -1.3, rz=s * .3))
    box("dino", "S", D2, (.5, .2, .4), HM @ T(s * .92, 1.5, -1.3, rz=s * -.4))
    # Laecheln: Mundwinkel nach oben
    box("dino", "S", "8E2430", (.18, .5, .9), HM @ T(s * 1.05, -.4, -1.75, rz=s * -.35))
    box("dino", "S", "8E2430", (.42, .16, .12), HM @ T(s * .95, -.42, -2.28, rz=s * .7))
    box("dino", "S", "F08A8A", (.2, .35, .5), HM @ T(s * 1.28, -.3, -.5))
    # Arme auf der Theke
    box("dino", "S", D, (.6, .6, 1.8), DM @ T(s * 1.35, 1.35, -1.35, rx=-.2))
    box("dino", "S", D3, (.72, .4, .6), DM @ T(s * 1.35, 1.22, -2.3))
    for q in (-.22, 0, .22):
        box("dino", "S", WHITE, (.14, .2, .24), DM @ T(s * 1.35 + q, 1.16, -2.65))
# Schal
box("dino", "S", RED, (2.75, .6, 2.4), DM @ T(0, 1.95, -.1))
for x in (-.9, -.1, .7):
    box("dino", "S", WHITE, (.3, .62, 2.44), DM @ T(x, 1.95, -.1))
box("dino", "S", RED, (.7, 1.3, .3), DM @ T(.75, 1.35, -1.25, rz=.12))
box("dino", "S", WHITE, (.72, .25, .34), DM @ T(.7, .95, -1.26, rz=.12))
# Muetze
box("dino", "S", WHITE, (2.9, .6, 2.4), HM @ T(0, 1.55, .15))
for i, (x, y, wd, a) in enumerate(((0, 2.1, 2.4, 0), (.12, 2.65, 1.95, -.08), (.4, 3.1, 1.5, -.25), (.85, 3.4, 1.1, -.6), (1.35, 3.4, .8, -1.1))):
    box("dino", "S", RED if i % 2 == 0 else shade(RED, .92), (wd, .72, wd * .88), HM @ T(x, y, .1, rz=a))
ball("dino", "S", WHITE, .95, HM @ T(1.9, 2.95, .1))

# ================================================================ 13. Vor der Huette: Geschenkberg, Sack, Schneemann, Fass
gift("props", T(9.6, 0, -4.6, ry=.3), 2.4, 1.9, 0)
gift("props", T(11.4, 0, -3.0, ry=-.4), 1.8, 1.5, 1)
gift("props", T(9.7, 2.28, -4.5, ry=.8), 1.5, 1.1, 3)
gift("props", T(9.5, 0, -2.2, ry=.1), 1.9, 2.5, 2)
gift("props", T(11.2, 0, -5.4, ry=.6), 1.2, 1.0, 4)
# Fass mit Zuckerstangen
FM = T(-9.6, 0, -2.4)
cyl("props", "W", LOG[0], 1.05, 2.3, FM @ T(0, 1.15, 0))
cyl("props", "W", LOG[2], 1.14, 1.2, FM @ T(0, 1.15, 0))
for y in (.45, 1.85):
    cyl("props", "M", GOLD2, 1.18, .2, FM @ T(0, y, 0))
cyl("snow", "S", SNOW2, .95, .16, FM @ T(0, 2.34, 0))
for i, (x, z, a, b) in enumerate(((-.4, -.3, .2, .6), (.35, -.35, -.22, 2.4), (0, .4, .05, 4.2))):
    cane("props", FM @ T(x, 1.9, z, ry=b, rz=a), .16, 1.7, .36, 5)
# Schneemann mit Muetze
SMN = T(-10.6, 0, -5.6, ry=-.35)
ball("snow", "S", SNOW, 2.7, SMN @ T(0, 1.05, 0))
ball("snow", "S", SNOW2, 2.0, SMN @ T(0, 2.75, 0))
ball("snow", "S", SNOW2, 1.5, SMN @ T(0, 4.05, 0))
for y in (2.4, 2.95):
    ball("props", "S", "20202A", .24, SMN @ T(0, y, -.97))
for s in (-1, 1):
    ball("props", "S", "20202A", .22, SMN @ T(s * .27, 4.25, -.66))
    box("props", "W", DARK, (1.5, .16, .16), SMN @ T(s * 1.45, 3.05, -.1, rz=s * .5))
box("props", "S", "F07A28", (.2, .2, .8), SMN @ T(0, 4.02, -1.0))
cyl("props", "S", RED, .74, .34, SMN @ T(0, 3.45, 0))
box("props", "S", RED, (.4, .95, .22), SMN @ T(.35, 3.0, -.78, rz=.1))
cyl("props", "S", "20202A", 1.0, .16, SMN @ T(0, 4.66, .05))
cyl("props", "S", "20202A", .66, 1.0, SMN @ T(0, 5.15, .05))
cyl("props", "S", RED, .69, .26, SMN @ T(0, 4.85, .05))
# Schneewehen
for x, z, a, b in ((10.4, -3.8, 4.8, 5.0), (-10.2, -4.2, 3.8, 5.4)):
    box("snow", "S", SNOW3, (a, .16, b * .7), T(x, .08, z))
    box("snow", "S", SNOW3, (a * .7, .165, b), T(x, .08, z))
    box("snow", "S", SNOW, (a * .6, .3, b * .55), T(x, .1, z + .3))

# ---------------------------------------------------------------- Ausgabe
data = []
for p in P:
    t = p["t"]
    data.append([p["k"], p["g"], p["m"], p["c"]] + [round(v, 3) for v in p["s"]]
                + [round(t[r][3], 3) for r in range(3)] + [round(t[r][c], 5) for r in range(3) for c in range(3)])
json.dump(data, open(os.path.join(OUT, "huette.json"), "w"), separators=(",", ":"))
groups = {}
for p in P:
    groups[p["g"] + "/" + p["m"]] = groups.get(p["g"] + "/" + p["m"], 0) + 1
print("FORMEN", len(P), "GRUPPEN", len(groups), groups)

# ---------------------------------------------------------------- Blender-Szene
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
scene = bpy.context.scene
TOB = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
MATS = {}


def lin(h):
    return [((c + .055) / 1.055) ** 2.4 if c > .04045 else c / 12.92 for c in (int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))]


def material(mt, c):
    if (mt, c) not in MATS:
        m = bpy.data.materials.new(mt + c)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*lin(c), 1)
        b.inputs["Roughness"].default_value = {"M": .35, "I": .1}.get(mt, .75)
        b.inputs["Metallic"].default_value = .35 if mt == "M" else 0
        if mt == "N":
            b.inputs["Emission Color"].default_value = (*lin(c), 1)
            b.inputs["Emission Strength"].default_value = 1.6
        MATS[(mt, c)] = m
    return MATS[(mt, c)]


objs = {}
for p in P:
    bm, slot = objs.setdefault(p["g"], (bmesh.new(), []))
    key = (p["m"], p["c"])
    if key not in slot:
        slot.append(key)
    M = TOB @ p["t"] @ Matrix.Diagonal((*p["s"], 1))
    before = set(bm.faces)
    if p["k"] == "B":
        bmesh.ops.create_cube(bm, size=1, matrix=M)
    elif p["k"] == "S":
        bmesh.ops.create_uvsphere(bm, u_segments=20, v_segments=12, radius=.5, matrix=M)
    elif p["k"] == "C":
        bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=.5, radius2=.5, depth=1, matrix=M @ Matrix.Rotation(pi / 2, 4, "Y"))
    else:
        v = [bm.verts.new(M @ Vector(q)) for q in ((-.5, -.5, -.5), (.5, -.5, -.5), (.5, -.5, .5), (-.5, -.5, .5), (.5, .5, .5), (-.5, .5, .5))]
        for f in ((0, 1, 2, 3), (3, 2, 4, 5), (0, 5, 4, 1), (0, 3, 5), (1, 4, 2)):
            bm.faces.new([v[i] for i in f])
    for f in set(bm.faces) - before:
        f.material_index = slot.index(key)
        f.smooth = False
for g, (bm, slot) in objs.items():
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(g)
    bm.to_mesh(me)
    for mt, c in slot:
        me.materials.append(material(mt, c))
    scene.collection.objects.link(bpy.data.objects.new(g, me))

# Ei nur als Platzhalter im Bild (in Studio kommt das echte Ei hin)
for r, y, c in ((.95, .35, RED), (1.2, .9, "2E9E57"), (1.2, 1.5, RED), (1.05, 2.05, GOLD), (.75, 2.5, RED), (.6, 2.9, WHITE), (.4, 3.3, RED)):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=.6, location=TOB @ Vector((2.75, CT + .45 + y, -3.7)))
    bpy.context.object.data.materials.append(material("S", c))

if "render" in ARGS:
    bpy.ops.mesh.primitive_plane_add(size=200, location=(0, 0, 0))
    bpy.context.object.data.materials.append(material("S", "B9A27C"))
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy, sun.data.angle = 3.2, .05
    sun.rotation_euler = (math.radians(-48), math.radians(12), math.radians(-28))
    scene.collection.objects.link(sun)
    lamp = bpy.data.objects.new("L", bpy.data.lights.new("L", "POINT"))
    lamp.data.energy, lamp.data.color = 700, (1, .72, .4)
    lamp.location = TOB @ Vector((0, 8.2, -1.5))
    scene.collection.objects.link(lamp)
    world = bpy.data.worlds.new("W")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (.42, .62, .95, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = .75
    scene.world = world
    cam = bpy.data.objects.new("C", bpy.data.cameras.new("C"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.lens = 40
    for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            scene.render.engine = e
            break
        except Exception:
            pass
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x, scene.render.resolution_y = 1400, 1100
    for name, pos, look in (("vorn", (0, 8, -46), (0, 11, 0)), ("schraeg", (27, 14, -35), (0, 10, 0)),
                            ("nah", (-5, 7.5, -21), (0, 6.6, 0)), ("hinten", (-26, 16, 26), (0, 8.5, 0))):
        a, b = TOB @ Vector(pos), TOB @ Vector(look)
        cam.location = a
        cam.rotation_euler = (b - a).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(OUT, name + ".png")
        bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, "Weihnachtsshop.blend"))

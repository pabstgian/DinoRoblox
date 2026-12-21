"""Obsidianth – Feuer-Insel, Mythic, Grösse 9. Festival-Seeschlange, die in hohen Bögen durch Lava taucht.

Erkennungsmerkmal: zwei hohe Bögen, an jedem Tauchpunkt ein Lavaring mit Spritzern, hoch aufgerichteter Kopf mit einer
Mähne aus Lava, grosse helle Glasplatten auf dem Rücken. Gelenke: Tail1..4, Neck, Neck2, FlipperFrontL/R.
"""
from dragons._bausteine import *

PAL = palette(
    (0.17, 0.15, 0.22),            # g   Obsidian
    light=(0.72, 0.86, 0.96),      # gl  Glas
    dark=(0.42, 0.50, 0.64),       # gd  Glas dunkel
    darker=(0.30, 0.27, 0.38),     # gdd Obsidian Glanz
    belly=(1.0, 0.80, 0.42),       # b   heller Glutbauch
    belly_dark=(0.86, 0.42, 0.12), # bd
    mouth=(1.0, 0.27, 0.07),       # p   Lavarot
    mouth_dark=(0.55, 0.08, 0.05),
    eye=(1.0, 0.66, 0.10),         # am  Lava hell
)


def at(q, dx, dy, dz):
    """Punkt am Schlangenstück q (vor, links, oben)."""
    return vadd(q["c"], vadd(vmul(q["x"], dx), vadd(vmul(q["y"], dy), vmul(q["z"], dz))))


def pool(d, n, c, r, j="Body"):
    """Lavaring am Tauchpunkt: flache Pfütze und Spritzer nach aussen."""
    for i in range(2):
        d.box(f"po{n}{i}", (r * 1.75, r * 1.75, 0.16 - 0.02 * i), (c[0], c[1], 0.0), "am" if i else "p", j, rot=yaw(45 * i + 10))
    for i in range(5):
        a = math.radians(72 * i + 30)
        o = (math.cos(a), math.sin(a), 0)
        p = vadd((c[0], c[1], 0.02), vmul(o, r * 0.8))
        blade(d, f"ps{n}{i}", p, vadd(p, (o[0] * r * 0.42, o[1] * r * 0.42, 0.95 if i % 2 else 0.6)), 0.55, o, 0.14, "p" if i % 2 else "am", j)


def build():
    d = Dino("Obsidianth", PAL, "MarineReptile", 0.9)
    C = [(-7.0, 0.5, 2.9), (-6.6, 0.45, 1.6), (-5.9, 0.4, 0.22), (-5.0, 0.3, 1.5), (-4.1, 0.1, 2.7), (-3.2, -0.1, 1.5), (-2.4, -0.3, 0.45),
         (-1.7, -0.35, 2.2), (-0.75, -0.3, 3.9), (0.4, -0.15, 3.7), (1.1, 0, 2.0), (1.8, 0.1, 0.55), (2.75, 0.1, 1.4), (3.1, 0.05, 2.9),
         (3.4, 0, 4.4), (3.95, 0, 5.7)]
    P = smooth(C, 24)
    S = serpent(d, P, lambda u: (0.4 + 0.75 * min(1, u * 1.8) ** 0.8, 0.4 + 0.75 * min(1, u * 1.8) ** 0.8), body=(0.45, 0.68), tails=4,
                necks=2, fin=None, ring="gdd", belly="b")
    for q in d.parts:                                          # jeder dritte Schuppenring glüht
        if q.name[:2] == "sr" and int(q.name[2:]) % 3 == 1:
            q.role = "am"
    # Glasplatten auf dem Rücken, abwechselnd gross und klein
    for i in range(2, 23, 2):
        q = S[i]
        h = q["h"] * (0.75 + 0.55 * (i % 4 == 0))
        blade(d, f"gp{i}", at(q, 0.05, 0, q["h"] * 0.42), at(q, -0.35, 0, q["h"] * 0.45 + h), q["L"] * 1.35, q["y"], 0.16, "gl" if i % 4 == 0 else "gd", q["j"])
    for i in range(5, 23, 4):                                  # glühende Risse an der Seite
        q = S[i]
        for sd, s in SIDES:
            gem(d, f"ri{i}{sd}", at(q, 0.08, s * q["w"] * 0.51, 0.05), q["x"], q["y"], q["w"] * 0.6, 0.08, "am", q["j"])
    # Schwanzfächer aus Lava
    v = norm(vsub(P[0], P[1]))
    sv = norm(cross(v, (0, 1, 0)))
    for i, (a, L) in enumerate(((0, 1.6), (34, 1.3), (-34, 1.3))):
        w = vadd(vmul(v, math.cos(math.radians(a))), vmul(sv, math.sin(math.radians(a))))
        blade(d, f"qu{i}", vadd(P[0], vmul(v, -0.1)), vadd(P[0], vmul(w, L)), 0.6, (0, 1, 0), 0.16, "am" if i == 0 else "p", S[0]["j"])
    # Lavaringe an den drei Tauchpunkten
    for n, (x, y, r) in enumerate(((-5.9, 0.4, 0.95), (-2.4, -0.3, 1.2), (1.95, 0.1, 1.4))):
        j = min(S, key=lambda q: abs(q["c"][0] - x) + q["c"][2])["j"]
        pool(d, n, (x, y, 0), r, j)
    # Kopf: breiter Festival-Kopf mit Glashörnern
    N = P[-1]
    k = dhead(d, vadd(N, (0.3, 0, -0.1)), pitch(-7), 1.7, parent=S[-1]["j"], jaw_open=20, skull=(0.95, 1.1, 0.72), snout=(0.9, 0.86, 0.42),
              bridge=0.75, taper=0.92, nose=None, brow=None, eye=1.35, eye_z=0.58, round_eye=True, upper=4, lower=2, fang=1.7,
              jaw=(0.94, 0.24), lip="p", cheek=False, top="gdd", socket="p")
    xe = k.a["xe"]
    k.box("nz", (0.32, 0.62, 0.32), (xe - 0.12, 0, 0.5), "gl")
    k.box("mg", (1.0, 0.5, 0.08), (0.6, 0, 0.06), "am", jaw=True)
    for sd, s in SIDES:
        k.box(f"nf{sd}", (0.24, 0.22, 0.22), (xe - 0.14, s * 0.4, 0.4), "bd")
        k.box(f"bb{sd}", (0.66, 0.3, 0.2), (0.32, s * 0.42, 0.84), "p", r=pitch(-20))
        k.blade(f"bc{sd}", (0.08, s * 0.48, 0.86), (-0.55, s * 0.8, 1.25), 0.34, (0, s, 0.4), 0.14, "am")
        k.horn(f"ho{sd}", (-0.02, s * 0.3, 0.72), (-0.35, s * 0.55, 0.95), 1.35, 0.27, 3, -20 * s, (1, 0, 0), "gd", "gl", 0.55)
        a = k.p((xe - 0.2, s * 0.45, 0.22))
        whisker(d, f"bt{sd}", smooth([a, vadd(a, (0.4, 0.8 * s, 0.4)), vadd(a, (0.0, 1.6 * s, 0.5)), vadd(a, (-0.9, 2.2 * s, 0.0)),
                                      vadd(a, (-1.5, 2.3 * s, -0.8))], 4), 0.17, "p", tip_role="am")
    kc = k.p((-0.25, 0, 0.34))
    mane(d, "ma", kc, k.dir((1, 0, 0)), (0, 0, 1), 0.7, 2.3, 12, 0.85, ("p", "am"), "Head", back=0.95, th=0.12)
    for i, y in enumerate((-0.24, 0, 0.24)):                                                     # Lavabart
        k.blade(f"kb{i}", (0.85 - 0.1 * abs(i - 1), y, -0.24), (0.6, y * 1.3, -0.95 + 0.18 * abs(i - 1)), 0.3, (1, 0, 0.3), 0.12, "am" if i == 1 else "p", jaw=True)
    # Glasflossen am Hals
    q = S[20]
    for sd, s in SIDES:
        j = f"FlipperFront{sd}"
        A = at(q, 0, s * q["w"] * 0.45, 0)
        d.joint(j, q["j"], A)
        for i, (dx, dz, L) in enumerate(((0.15, 0.55, 1.9), (-0.3, 0.1, 1.7), (-0.55, -0.45, 1.3))):
            w = norm((dx, 1.0 * s, dz))
            blade(d, f"fi{sd}{i}", vadd(A, vmul(w, -0.05)), vadd(A, vmul(w, L)), 0.62, (1, 0, 0.15), 0.12, "gl" if i % 2 == 0 else "gd", j)
    return finish(d, neon_names=("ma", "po", "ps", "qu"), first=("su", "ps", "hkb"), never=("sb", "hnf", "hsn", "hsk", "hjw", "qu", "ma", "hho", "bt", "po", "gp", "fi"))

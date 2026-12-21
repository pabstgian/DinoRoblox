"""Opaline – Kristall-Insel, Epic, Grösse 5. Eleganter weisser Langhals-Drache mit Opalflügeln.

Erkennungsmerkmal: hoher S-Hals, schneeweisse Schuppen und steil aufgestellte Flügel, deren Häute in Rosa, Mint und Himmelblau
schillern; am Schwanz hängt eine lange Opalschleppe. Vom Schwan bleibt nur die Halslinie.
"""
from dragons._bausteine import *

PAL = palette(
    (0.96, 0.95, 1.0),             # g   Schneeweiss
    light=(0.56, 0.94, 0.84),      # gl  Opal mint
    dark=(1.0, 0.62, 0.79),        # gd  Opal rosa
    darker=(0.35, 0.36, 0.66),     # gdd Schieferblau
    belly=(1.0, 0.90, 0.88),       # b   zartes Rosé
    belly_dark=(0.52, 0.75, 1.0),  # bd  Opal himmelblau
    mouth=(1.0, 0.46, 0.52),
    eye=(1.0, 0.70, 0.26),
)
TIP = ("gd", "gl", "bd")


def at(q, dx, dy, dz):
    """Punkt am Körperstück q (serpent): dx vorwärts, dy links, dz zum Rücken."""
    return vadd(q["c"], vadd(vmul(q["x"], dx), vadd(vmul(q["y"], dy), vmul(q["z"], dz))))


def prof(*st):
    """Körperdicke: Stützstellen (u, Breite, Höhe), dazwischen linear."""
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def build():
    d = Dino("Opaline", PAL, "Avian", 0.84)
    P = smooth([(-5.6, 0, 1.5), (-4.4, 0, 0.75), (-2.9, 0, 0.9), (-1.5, 0, 1.75), (-0.3, 0, 2.05), (0.75, 0, 2.35), (1.35, 0, 3.15), (0.95, 0, 4.1),
                (0.85, 0, 5.0), (1.45, 0, 5.6)], 13)
    S = serpent(d, P, prof((0, 0.18, 0.18), (0.32, 0.5, 0.48), (0.46, 1.05, 1.0), (0.58, 1.15, 1.15), (0.68, 0.72, 0.76), (0.85, 0.46, 0.48),
                           (1, 0.44, 0.46)), body=(0.38, 0.62), tails=3, necks=4, ring=None, fin="gd", fin_h=0.55)
    k = dhead(d, vadd(P[-1], (0.05, 0, -0.12)), pitch(-10), 1.0, parent=S[-1]["j"], jaw_open=15, skull=(0.9, 0.76, 0.6),
              snout=(1.0, 0.46, 0.28), bridge=0.55, taper=0.7, nose="bump", brow=10, eye=1.25, upper=4, lower=2, fang=1.0,
              top="gd", lip="gd", under="b", cheek=False)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.24, 0.58), (-0.85, s * 0.3, 0.6), 1.35, 0.19, 3, -16, (0, 1, 0), "gdd", "gl")
        for i, (z, y, r) in enumerate(((0.38, 0.85, "gl"),)):
            k.blade(f"oh{sd}{i}", (-0.2, s * 0.34, z), (-1.0, s * y, z + 0.12 - 0.2 * i), 0.32, (0.3, 0, 1), 0.08, r)
    # Opalflügel: steil nach oben, Häute wechseln die Farbe
    W = (0.25, 1.75, 4.9)
    tips = [(-1.2, 2.3, 7.0), (-2.5, 2.9, 6.1), (-3.1, 2.9, 4.7), (-2.7, 2.2, 3.3)]
    bat_wing(d, (0.25, 0.45, 2.55), (-0.15, 1.35, 3.7), W, tips, (-1.1, 0.4, 2.1), bone=0.17, sag=0.2, membrane="gd", membrane2="gl",
             bone_role="g", finger_role="gdd", claw="gdd", inner_sag=0.2)
    for p in d.parts:                                                    # innerstes Feld blau
        if p.name[:3] in ("wmc", "wmd", "wme", "wmf"):
            p.role = "bd"
    for sd, s in SIDES:
        for i, t in enumerate(tips[:3]):                                 # Opale an den Fingern
            gem(d, f"wo{sd}{i}", mirror(vlerp(W, t, 0.62), s), mirror(vsub(t, W), s), (0.2, 0.9 * s, -0.3), 0.36, 0.16, "am", f"WingTip{sd}")
    # Schleppe: Schleierfedern vom Schwanzansatz, liegen seitlich neben dem Schwanz
    for i, (n, L, y) in enumerate(((3, 2.3, 0.62), (2, 1.9, 0.5))):
        q = S[n]
        for sd, s in SIDES:
            a = at(q, 0.1, s * q["w"] * 0.4, 0.05)
            v = norm(vadd(vmul(q["x"], -1), (0, y * s, 0.1)))
            feather(d, f"sl{i}{sd}", a, v, (0, -0.15 * s, 1), L, 0.5, 0.08, TIP[i], TIP[(i + 1) % 3], q["j"], body=0.6)
    v = norm(vsub(P[0], P[1]))
    for i, y in enumerate((0, 0.45, -0.45)):
        blade(d, f"sp{i}", P[0], vadd(P[0], vmul(norm(vadd(v, (0, y, 0))), 1.3 - abs(y) * 0.6)), 0.42, (0.5, 0, 1), 0.1, "gd" if i else "gl", S[0]["j"])
    for sd, s in SIDES:
        stump_leg(d, sd, s, (-0.45, 0.45, 1.6), (-0.15, 0.55, 0.95), (-0.45, 0.55, 0.13), 0.52, dark="gd", nail="gdd", claw=0.36, foot=1.15)
    return finish(d)

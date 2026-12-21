"""Narwyrm – Eis-Insel (Tiefsee), Legendary, Grösse 7. Seedrache mit überlangem Drehhorn, der sich aufbäumt.

Erkennungsmerkmal: Körper als U (Schwanzflosse hoch, Kopf hoch), langes gedrehtes Horn mit leuchtenden Runen, zwei breite
Flügelflossen, Eisschollen als Rückenpanzer. Perlgrau mit Gold (nicht blau und nicht waagrecht wie Auroravel).
Gelenke: FlipperFront/WingTip (Flügelflossen), FlipperBack, Neck, Neck2, Horn, Tail1..3, FlukeL/R.
"""
from dragons._bausteine import *

PAL = palette(
    (0.70, 0.75, 0.85),            # g   Perlgrau
    light=(0.42, 0.88, 0.88),      # gl  Flossenhaut Meergrün
    dark=(0.36, 0.41, 0.60),       # gd  Schiefer
    darker=(0.17, 0.19, 0.34),     # gdd
    belly=(0.99, 0.99, 1.0),       # b   Weiss
    belly_dark=(0.98, 0.74, 0.28), # bd  Gold
    mouth=(0.90, 0.40, 0.52),
    eye=(0.30, 1.0, 0.80),         # am  Runenlicht
)


def at(q, x, y, z):
    return vadd(q["c"], vadd(vmul(q["x"], x), vadd(vmul(q["y"], y), vmul(q["z"], z))))


def build():
    d = Dino("Narwyrm", PAL, "MarineReptile", 0.76)
    P = smooth([(-5.4, 0, 4.4), (-4.7, 0, 2.9), (-3.4, 0, 1.75), (-1.7, 0, 1.5), (-0.1, 0, 2.1), (1.0, 0, 3.2), (1.7, 0, 4.4), (2.5, 0, 5.1)], 13)
    W = [0.42, 0.62, 0.86, 1.15, 1.5, 1.8, 1.95, 1.9, 1.7, 1.42, 1.2, 1.05, 0.96]
    S = serpent(d, P, lambda u: (W[min(12, int(u * 13))], W[min(12, int(u * 13))] * 0.95), body=(0.34, 0.7), tails=3, necks=2,
                ring=None, fin=None, belly="b", up=norm((-0.5, 0, 1)))
    R = [cols(q["x"], q["y"], q["z"]) for q in S]
    for i in range(3, 11):                                     # weisse Bauchplatten bis an die Seiten
        q = S[i]
        for sd, s in SIDES:
            d.add(f"wf{i}{sd}", "box", (q["L"] * 0.9, 0.12, q["h"] * 0.3), at(q, 0, s * q["w"] * 0.49, -q["h"] * 0.34), R[i], "b", q["j"])
    for m, (i, x, z, sz) in enumerate(((2, 0, 0.1, 0.4), (4, -0.1, 0.12, 0.6), (6, 0.1, 0.14, 0.62), (8, 0, 0.12, 0.5))):
        q = S[i]
        for sd, s in SIDES:                                    # Flecken
            gem(d, f"fl{m}{sd}", at(q, x, s * q["w"] * 0.505, z * q["h"]), q["x"], q["y"], sz, 0.08, "gd", q["j"])
    # Eisschollen als Rückenpanzer: stehen wie grosse Schuppen ab
    for m, (i, L, w, tl) in enumerate(((3, 0.85, 0.85, 30), (4, 1.05, 1.15, 32), (5, 1.25, 1.45, 32), (6, 1.4, 1.65, 32), (7, 1.35, 1.55, 34), (8, 1.15, 1.35, 36), (9, 0.95, 1.1, 38))):
        q = S[i]
        f = Frame(at(q, -0.1, 0, q["h"] / 2 + 0.2), mmul(R[i], pitch(-tl)))
        d.box(f"so{m}", (L, w, 0.2), (-0.1, 0, 0), "gl", q["j"], frame=f)
        d.box(f"sq{m}", (L * 0.86, w * 0.86, 0.16), (-0.12, 0, 0.16), "b", q["j"], frame=f)
        blade(d, f"sx{m}", f.p((-L * 0.55, 0, 0.05)), f.p((-L * 0.55 - 0.5, 0, 0.1)), w * 0.8, f.dir((0, 0, 1)), 0.2, "gl", q["j"])
    for i, h in ((1, 0.5), (2, 0.6), (11, 0.75), (12, 0.65)):  # Zacken an Hals und Schwanz
        q = S[i]
        blade(d, f"za{i}", at(q, 0.1, 0, q["h"] * 0.44), at(q, -0.4, 0, q["h"] * 0.5 + h), 0.55, q["y"], 0.18, "gl", q["j"])
    q = S[10]                                                  # Goldreif mit Rune
    d.add("go", "box", (0.24, q["w"] * 1.14, q["h"] * 1.14), at(q, 0.0, 0, 0), R[10], "bd", q["j"])
    for sd, s in SIDES:
        gem(d, f"gr{sd}", at(q, 0, s * q["w"] * 0.58, 0), q["x"], q["y"], 0.42, 0.12, "am", q["j"])

    k = dhead(d, (2.55, 0, 4.85), pitch(10), 1.55, parent=S[-1]["j"], jaw_open=14, skull=(0.95, 0.96, 0.74), snout=(0.92, 0.64, 0.4),
              bridge=0.85, taper=0.8, nose=None, brow=16, eye=1.05, eye_z=0.52, upper=4, lower=3, tooth=0.13, lip="bd")
    xe = k.a["xe"]
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.36, 0.66), (-0.9, s * 0.35, 0.35), 1.15, 0.22, 3, 14, (0, -1, 0), "bd", "b")
        k.blade(f"oh{sd}", (-0.1, s * 0.47, 0.35), (-0.8, s * 1.0, 0.36), 0.44, (0.3, 0, 1), 0.1, "gl")
    # Drehhorn mit Runen, wächst aus dem Nasenrücken
    a, v = k.p((xe - 0.48, 0, 0.5)), norm(k.dir((1, 0, 0.42)))
    d.joint("Horn", "Head", a)
    R0 = rot_x_to_dir(v)
    d.add("hr", "box", (0.36, 0.78, 0.78), vadd(a, vmul(v, 0.05)), R0, "bd", "Horn")
    N, Lh = 10, 3.7
    for i in range(N):
        w = 0.54 * (1 - 0.72 * i / N)
        c = vadd(a, vmul(v, 0.15 + Lh * (i + 0.5) / N))
        d.add(f"dh{i}", "box", (Lh / N + 0.05, w, w), c, mmul(R0, roll(27 * i)), "b" if i % 2 == 0 else "bd", "Horn")
        if i < 8 and i % 2 == 0:                               # Leuchtrunen
            d.add(f"ru{i}a", "box", (0.1, w * 1.3, w * 0.34), c, mmul(R0, roll(27 * i + 20)), "am", "Horn")
            d.add(f"ru{i}b", "box", (0.22, w * 0.3, w * 1.3), c, mmul(R0, roll(27 * i + 20)), "am", "Horn")
    d.spike("ds", 0.16, 0.75, vadd(a, vmul(v, 0.13 + Lh)), v, "b", "Horn")
    # Flügelflossen
    bat_wing(d, (0.35, 0.7, 2.7), (0.2, 2.0, 3.8), (-0.1, 3.2, 4.2), [(-1.2, 5.9, 5.0), (-2.7, 5.1, 3.5), (-2.9, 3.3, 2.2)],
             (-1.4, 0.8, 1.7), bone=0.28, th=0.1, sag=0.22, membrane="gl", bone_role="g", finger_role="gd", claw="b",
             names=("FlipperFront", "WingTip"))
    for sd, s in SIDES:                                        # hintere Flossen
        a = mirror((-2.7, 0.55, 1.4), s)
        d.joint(f"FlipperBack{sd}", "Body", a)
        blade(d, f"bf{sd}", a, vadd(a, (-1.2, 1.15 * s, -0.55)), 0.85, norm((0.4, 0, 1)), 0.16, "gd", f"FlipperBack{sd}")
    t = P[0]                                                   # Fluke
    v = norm(vsub(P[0], P[1]))
    for sd, s in SIDES:
        j = f"Fluke{sd}"
        d.joint(j, S[0]["j"], t)
        o = vadd(t, vmul(v, -0.3))
        e = vadd(t, vadd(vmul(v, 0.95), (-0.85, 1.75 * s, 0)))
        m = vadd(t, vadd(vmul(v, 0.65), (-0.1, 0.08 * s, 0)))
        tri(d, f"fk{sd}", o, e, m, 0.18, "gl", j)
        d.beam(f"fq{sd}", o, e, 0.24, 0.24, "gd", j, extend=0.1)
    return finish(d, never=("dh", "so", "sx"))

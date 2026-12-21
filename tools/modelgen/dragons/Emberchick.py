"""Emberchick – Feuer-Insel, Common, Grösse 2. Frisch geschlüpftes Feuerdrachen-Baby.

Erkennungsmerkmal: steckt noch in der unteren Eierschale (Zackenrand wie eine Hose) und trägt den Deckel schief auf dem Kopf.
Schuppenbauch, Stummelflügel, Rückenzacken, Schwanz mit Glutspitze.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.73, 0.16),             # g   Bernsteingelb
    light=(1.0, 0.88, 0.45),       # gl  Bauch hell
    dark=(0.96, 0.44, 0.10),       # gd  Orange
    darker=(0.66, 0.24, 0.08),     # gdd Rostbraun
    belly=(1.0, 0.97, 0.86),       # b   Eierschale
    belly_dark=(1.0, 0.58, 0.16),  # bd  Flecken
    mouth=(0.95, 0.42, 0.36),
    eye=(1.0, 0.50, 0.10),         # am  Glut
)


def build():
    d = Dino("Emberchick", PAL, "Avian", 0.85)
    d.joint("Body", "Root", (0, 0, 1.3))
    for i, q in enumerate(((1.5, 1.2, 1.7), (1.2, 1.5, 1.6), (1.36, 1.36, 1.75))):
        d.box(f"bo{i}", q, (0, 0, 1.5), "g")
    for i, z in enumerate((1.62, 1.95, 2.26)):                                 # Bauchschuppen
        d.box(f"bs{i}", (0.2, 0.92 - 0.12 * i, 0.26), (0.74 - 0.03 * i, 0, z), "gl")
    # Schale unten
    for i, q in enumerate(((2.0, 1.5, 0.62), (1.5, 2.0, 0.62), (1.8, 1.8, 0.66))):
        d.box(f"sc{i}", q, (0, 0, 0.88), "b")
    d.box("sb", (1.4, 1.4, 0.3), (0, 0, 0.5), "b")
    for i in range(8):
        a = math.radians(45 * i)
        n = (math.cos(a), math.sin(a), 0)
        q = vadd((0, 0, 1.1), vmul(n, 0.94 if i % 2 == 0 else 1.18))
        blade(d, f"sz{i}", q, vadd(q, vadd(vmul(n, 0.06), (0, 0, 0.5 if i % 2 else 0.36))), 0.85 if i % 2 == 0 else 0.6, n, 0.12, "b")
    for i, (x, y, z) in enumerate(((1.0, 0.4, 0.95), (1.0, -0.3, 0.8), (0.3, 1.0, 0.85), (0.3, -1.0, 0.95))):
        d.box(f"sf{i}", (0.24, 0.1, 0.24) if abs(y) > 0.9 else (0.1, 0.26, 0.24), (x, y, z), "bd")

    d.joint("Neck", "Body", (0.05, 0, 2.25))
    d.box("ne", (0.9, 0.95, 0.5), (0.1, 0, 2.42), "g", "Neck")
    # Drachenkopf mit Schnauze
    k = dhead(d, (0.28, 0, 2.6), IDENT, 1.3, parent="Neck", jaw_open=14, skull=(0.98, 1.06, 0.8), snout=(0.6, 0.66, 0.36),
              bridge=0.62, taper=0.84, nose="bump", brow=None, eye=1.55, eye_x=0.3, eye_z=0.46, round_eye=True, upper=2,
              lower=0, tooth=0.11, fang=1.1, jaw=(0.93, 0.17), cheek=False, lip="gd", under="gl")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.22, s * 0.4, 0.72), (-0.75, s * 0.45, 0.85), 0.72, 0.22, 1, role="gdd", tip_role="bd")
        k.blade(f"oh{sd}", (-0.12, s * 0.5, 0.4), (-0.6, s * 0.98, 0.42), 0.42, (0.3, 0, 1), 0.12, "gd")
    Q = Frame(k.p((0.1, 0.05, 0.8)), mmul(roll(-9), pitch(-8)))                # Schalendeckel
    d.box("ei", (1.0, 1.04, 0.36), (0, 0, 0.18), "b", "Head", frame=Q)
    d.box("eo", (0.7, 0.72, 0.22), (0, 0, 0.44), "b", "Head", frame=Q)
    d.box("et", (0.26, 0.26, 0.06), (0.1, -0.12, 0.56), "bd", "Head", frame=Q)
    for n, (o, nr) in enumerate((((0.47, 0, 0.06), (1, 0, 0)), ((-0.47, 0, 0.06), (-1, 0, 0)), ((0, 0.49, 0.06), (0, 1, 0)),
                                 ((0, -0.49, 0.06), (0, -1, 0)))):
        t = cross((0, 0, 1), nr)
        for i in (-1, 1):
            p = vadd(o, vmul(t, 0.25 * i))
            blade(d, f"ez{n}{i + 1}", Q.p(p), Q.p(vadd(p, vadd(vmul(nr, 0.05), (0, 0, -0.26)))), 0.48, Q.dir(nr), 0.1, "b", "Head")

    for sd, s in SIDES:
        # Stummelflügel mit Flughaut
        S, W = (-0.35, s * 0.62, 2.1), (-0.6, s * 1.5, 3.0)
        A, B = (-1.25, s * 1.85, 2.15), (-0.85, s * 0.8, 1.55)
        d.joint(f"Wing{sd}", "Body", S)
        d.beam(f"wo{sd}", S, W, 0.22, 0.22, "gd", f"Wing{sd}", extend=0.15)
        tri(d, f"wa{sd}", S, W, A, 0.1, "bd", f"Wing{sd}"), tri(d, f"wb{sd}", S, A, B, 0.1, "bd", f"Wing{sd}")
        d.spike(f"wk{sd}", 0.14, 0.32, W, (0.5, s * 0.2, 1), "w", f"Wing{sd}")
        # Beinchen schauen unten aus der Schale
        H, F = (0.1, s * 0.42, 0.5), (0.15, s * 0.45, 0.12)
        d.joint(f"LegUpper{sd}", "Body", H), d.joint(f"Foot{sd}", f"LegUpper{sd}", F)
        d.beam(f"le{sd}", H, F, 0.4, 0.4, "g", f"LegUpper{sd}", extend=0.1)
        d.box(f"fo{sd}", (0.66, 0.5, 0.22), vadd(F, (0.14, 0, 0)), "gd", f"Foot{sd}")
        for i in (-1, 0, 1):
            d.spike(f"kr{sd}{i + 1}", 0.13, 0.24, vadd(F, (0.42, i * 0.17, -0.02)), (1, 0, -0.2), "w", f"Foot{sd}")
    # Drachenschwanz über den Schalenrand
    T = [(-0.6, 0, 1.55), (-1.25, 0, 1.35), (-1.85, 0, 1.5), (-2.25, 0, 2.0)]
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[1])
    tube(d, "ta", T, [(0.62, 0.56), (0.44, 0.42), (0.28, 0.28)], "g", ["Tail1", "Tail2", "Tail2"])
    for i, (x, z) in enumerate(((-0.8, 1.7), (-1.45, 1.6))):
        blade(d, f"tz{i}", (x + 0.15, 0, z), (x - 0.25, 0, z + 0.42), 0.36, (0, 1, 0), 0.14, "gd", f"Tail{i + 1}")
    e = T[-1]
    for i, (n, w, r) in enumerate((((0, 1, 0), 0.6, "gd"), ((1, 0, 0.4), 0.6, "gd"), ((1, 1, 0.4), 0.42, "am"))):
        blade(d, f"fl{i}", vadd(e, (0.03, 0, -0.08)), vadd(e, (-0.25, 0, 0.85 - 0.2 * (i == 2))), w, n, 0.18, r, "Tail2")
    return finish(d, never=("s", "e"))

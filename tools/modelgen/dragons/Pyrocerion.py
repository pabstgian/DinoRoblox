"""Pyrocerion – Feuer-Insel, Legendary, Grösse 7. Stolzer Drache, dessen Geweih wie ein Feuerbaum brennt.

Erkennungsmerkmal: heller Elfenbein-Drache mit steil erhobenem Hals, darüber eine breite Krone aus Ästen, an jedem Ende
eine Flamme; glutrote Flügel mit Goldfingern nach hinten gelegt, Schwanz endet in einer Flammenfahne.
Gelenke zusätzlich: WingL/R, WingTipL/R, Neck2, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.96, 0.87, 0.72),            # g   Elfenbein
    light=(1.0, 0.52, 0.12),       # gl  Flammenorange
    dark=(0.78, 0.22, 0.13),       # gd  Glutrot
    darker=(0.36, 0.14, 0.14),     # gdd dunkles Rotbraun (Äste)
    belly=(1.0, 0.76, 0.36),       # b   helles Gold (Bauchplatten)
    belly_dark=(0.90, 0.58, 0.14), # bd  Gold
    mouth=(0.95, 0.45, 0.42),
    eye=(1.0, 0.86, 0.25),         # am  Feuergelb
)


def flame(d, name, p, v, L, w, j):
    """Flamme: dicker orangener Bauch, orange und gelbe Klinge gekreuzt."""
    v = norm(v)
    n1 = norm(cross(v, (0.3, 1, 0.1)))
    n2 = cross(v, n1)
    a = vadd(p, vmul(v, -L * 0.12))
    m = vadd(a, vmul(v, L * 0.36))
    for i, n in enumerate((n1, n2)):
        blade(d, f"{name}{i}", m, vadd(a, vmul(v, L)), w, n, w * 0.34, "gl" if i == 0 else "am", j)
    d.add(f"{name}b", "box", (w * 0.66, w * 0.66, L * 0.42), vadd(a, vmul(v, L * 0.24)), mmul(rot_to_dir(v), yaw(45)), "gl", j)


def build():
    d = Dino("Pyrocerion", PAL, "Sauropod", 0.86)
    d.joint("Body", "Root", (0, 0, 2.5))
    B = [(-1.5, 0, 2.35), (-0.4, 0, 2.45), (0.9, 0, 2.8)]
    for i, (w, h) in enumerate(((1.15, 1.2), (1.35, 1.55))):
        d.beam(f"bo{i}", B[i], B[i + 1], w, h * 0.74, "g", extend=0.25)
        d.beam(f"bq{i}", B[i], B[i + 1], w * 0.72, h, "g", extend=0.2)
    for i in range(4):
        d.box(f"be{i}", (0.5, 0.86, 0.15), (-1.1 + 0.5 * i, 0, (1.74, 1.76, 1.72, 1.86)[i]), "b", rot=pitch(4 * i))
    for sd, s in SIDES:                                        # Schultersonne
        gem(d, f"sg{sd}", (0.75, s * 0.68, 2.85), (0, 0, 1), (0, 1, 0), 0.62, 0.1, "bd")
        gem(d, f"sh{sd}", (0.75, s * 0.72, 2.85), (0, 0, 1), (0, 1, 0), 0.34, 0.1, "am")
    # steiler stolzer Hals mit Feuermähne
    N = [(0.95, 0, 3.0), (1.5, 0, 3.75), (1.7, 0, 4.55), (1.9, 0, 5.25)]
    J = ["Neck", "Neck2", "Neck2"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    S = [(0.92, 1.05), (0.72, 0.82), (0.58, 0.64)]
    tube(d, "ne", N, S, "g", J, up=(1, 0, 0))
    for i in range(3):
        a, b = N[i], N[i + 1]
        f = norm(cross((0, 1, 0), vsub(b, a)))
        o = vmul(f, S[i][1] / 2)
        for q in range(2):
            d.beam(f"nb{i}{q}", vadd(vlerp(a, b, 0.05 + 0.5 * q), o), vadd(vlerp(a, b, 0.45 + 0.5 * q), o), S[i][0] * 0.74, 0.14, "b", J[i],
                   up=(1, 0, 0))
            p = vadd(vlerp(a, b, 0.25 + 0.5 * q), vmul(o, -0.8))
            blade(d, f"nm{i}{q}", p, vadd(p, vadd(vmul(f, -0.95 + 0.08 * i), (0, 0, 0.3))), 0.55, (0, 1, 0), 0.2, "gd" if q else "gl", J[i])
    k = dhead(d, (2.2, 0, 5.18), pitch(-6), 1.12, parent="Neck2", jaw_open=12, skull=(0.9, 0.8, 0.66), snout=(1.1, 0.52, 0.34),
              bridge=0.7, taper=0.8, nose="bump", brow=18, eye=1.15, eye_x=0.28, upper=4, lower=3, tooth=0.13, jaw=(0.94, 0.18),
              lip="bd", top="gd", under="b", cheek=False)
    gem(d, "sn", k.p((0.5, 0, 0.7)), k.dir((1, 0, -0.35)), k.dir((0.35, 0, 1)), 0.32, 0.1, "am", "Head")
    for sd, s in SIDES:
        k.blade(f"oh{sd}", (-0.18, s * 0.33, 0.42), (-0.85, s * 0.9, 0.3), 0.4, (0.5, 0, 1), 0.09, "gd")
        # Geweih: Hauptast schwingt nach hinten-aussen und wieder nach vorne, Sprossen nach vorne-oben
        A = [k.p((-0.05, s * 0.2, 0.62))]
        for dv in ((-0.35, 0.42, 0.62), (-0.5, 0.72, 0.62), (-0.18, 0.8, 0.8), (0.3, 0.55, 0.95)):
            A.append(vadd(A[-1], mirror(dv, s)))
        W = (0.36, 0.32, 0.27, 0.22)
        for i in range(4):
            d.beam(f"ge{sd}{i}", A[i], A[i + 1], W[i], W[i], "gdd", "Head", extend=W[i] * 0.5)
        tw = [(1, (0.75, 0.05, 0.5), 0.85), (2, (0.8, 0.0, 0.85), 1.0), (2, (-0.55, 0.45, 0.6), 0.75), (3, (0.7, -0.35, 1.0), 0.95)]
        for i, (q, v, L) in enumerate(tw):
            v = norm(mirror(v, s))
            e = vadd(A[q], vmul(v, L))
            d.beam(f"gz{sd}{i}", A[q], e, 0.2, 0.2, "gdd", "Head", extend=0.1)
            flame(d, f"fl{sd}{i}", e, vadd(vmul(v, 0.6), (-0.12, 0, 0.75)), 1.0 + 0.1 * (i % 2), 0.46, "Head")
        flame(d, f"fl{sd}9", A[4], (0, 0.1 * s, 1), 1.4, 0.6, "Head")
    # Flügel weit nach hinten gelegt, damit das Geweih frei steht
    bat_wing(d, (0.55, 0.55, 3.2), (-0.3, 1.6, 3.95), (-0.9, 2.7, 4.1),
             [(-3.4, 4.6, 5.0), (-3.7, 3.9, 3.3), (-2.8, 2.5, 2.3)], (-1.2, 0.5, 2.8), bone=0.17, sag=0.28,
             membrane="gd", membrane2="gl", bone_role="g", finger_role="bd", claw="bd")
    # Schwanz im grossen Bogen, Flammenfahne
    T = [(-1.45, 0, 2.35), (-2.4, 0, 1.75), (-3.4, 0, 1.25), (-4.4, 0, 1.3), (-5.1, 0, 1.95)]
    J = ["Tail1", "Tail2", "Tail3", "Tail4"]
    for i in range(4):
        d.joint(J[i], "Body" if i == 0 else J[i - 1], T[i])
    tube(d, "ta", T, [(0.86, 0.9), (0.66, 0.68), (0.5, 0.5), (0.36, 0.36)], "g", J)
    for i, (x, z, L, j) in enumerate(((0.0, 3.2, 0.55, "Body"), (-0.6, 3.05, 0.55, "Body"), (-1.2, 2.92, 0.5, "Body"), (-1.9, 2.5, 0.48, "Tail1"),
                                      (-2.75, 1.93, 0.42, "Tail2"), (-3.7, 1.53, 0.36, "Tail3"))):
        blade(d, f"za{i}", (x + 0.1, 0, z - 0.12), (x - 0.4, 0, z + L), 0.46, (0, 1, 0), 0.16, "gd" if i % 2 == 0 else "bd", j)
    flame(d, "tf", T[4], (-0.5, 0, 0.9), 1.7, 0.75, "Tail4")
    for i, (v, L) in enumerate((((-1, 0, 0.35), 1.1), ((0.15, 0, 1), 1.0))):
        blade(d, f"tg{i}", T[4], vadd(T[4], vmul(norm(v), L)), 0.5, (0, 1, 0), 0.2, "gl", "Tail4")
    for sd, s in SIDES:                                        # schlanke hohe Beine, Goldkrallen
        stump_leg(d, sd, s, (-1.1, 0.48, 2.25), (-0.8, 0.6, 1.3), (-1.2, 0.62, 0.13), 0.7, dark="bd", nail="gdd", claw=0.3)
        stump_leg(d, sd, s, (0.75, 0.56, 2.45), (0.62, 0.68, 1.35), (0.8, 0.7, 0.13), 0.62, dark="bd", nail="gdd", claw=0.3,
                  names=("FrontUpper", "FrontLower", "FrontFoot"), pre="v")
    return finish(d, never=("ge", "gz", "fl"))

"""Ashling – Feuer-Insel, Common, Grösse 2. Kleiner aschgrauer Wyvern, die Flügel sind seine Arme.

Erkennungsmerkmal: grosse ausgebreitete Flügel mit leuchtendem Augenmuster, zarter Körper auf zwei Beinen, geschwungene Hörner.
"""
from dragons._bausteine import *

PAL = palette(
    (0.74, 0.72, 0.72),            # g   Aschgrau
    light=(0.93, 0.90, 0.87),      # gl  helle Asche (Flughaut)
    dark=(0.48, 0.45, 0.48),       # gd  Grau dunkel
    darker=(0.27, 0.24, 0.28),     # gdd
    belly=(1.0, 0.95, 0.88),       # b   Bauch
    belly_dark=(0.98, 0.40, 0.12), # bd  Glutring
    mouth=(0.95, 0.52, 0.48),
    eye=(1.0, 0.64, 0.12),         # am  Glut
)


def build():
    d = Dino("Ashling", PAL, "Avian", 0.7)
    d.joint("Body", "Root", (0, 0, 1.4))
    d.beam("bo", (-0.75, 0, 1.15), (0.55, 0, 1.75), 0.86, 0.74, "g", extend=0.2)
    d.beam("bp", (-0.75, 0, 1.15), (0.55, 0, 1.75), 0.62, 0.96, "g", extend=0.1)
    for i in range(3):
        a = vadd(vlerp((-0.6, 0, 1.15), (0.6, 0, 1.75), i / 3), (0.17, 0, -0.46))
        d.beam(f"bs{i}", a, vadd(a, (0.36, 0, 0.18)), 0.56, 0.12, "b")
    d.joint("Neck", "Body", (0.55, 0, 1.85))
    d.beam("ne", (0.4, 0, 1.75), (0.85, 0, 2.5), 0.52, 0.54, "g", "Neck", extend=0.2)
    k = dhead(d, (0.95, 0, 2.45), pitch(-3), 1.2, parent="Neck", jaw_open=14, skull=(0.9, 0.98, 0.76), snout=(0.7, 0.5, 0.32),
              bridge=0.7, taper=0.7, nose="flat", brow=None, eye=1.55, eye_x=0.26, eye_z=0.5, round_eye=True, upper=2,
              lower=0, tooth=0.1, fang=1.1, jaw=(0.93, 0.14), cheek=False, lip="gd")
    for sd, s in SIDES:                                                        # nach hinten geschwungene Hörner
        H = [k.p(q) for q in ((-0.15, s * 0.3, 0.7), (-0.45, s * 0.5, 1.1), (-0.95, s * 0.72, 1.3), (-1.4, s * 0.8, 1.2))]
        tube(d, f"ho{sd}", H, [(0.24, 0.24), (0.18, 0.18), (0.12, 0.12)], "gdd", "Head")
        k.blade(f"oh{sd}", (-0.2, s * 0.44, 0.4), (-0.75, s * 0.85, 0.3), 0.36, (0.3, 0, 1), 0.1, "gl")
    for i, (x, z, j) in enumerate(((0.4, 2.3, "Neck"), (0.15, 2.0, "Body"), (-0.4, 1.75, "Body"))):
        blade(d, f"rz{i}", (x + 0.15, 0, z - 0.1), (x - 0.3, 0, z + 0.42), 0.4, (0, 1, 0), 0.14, "gdd", j)

    S, E, W = (0.2, 0.4, 1.95), (0.05, 1.2, 2.65), (0.3, 2.05, 3.2)
    T1, T2 = (-0.15, 3.5, 3.05), (-0.45, 2.75, 1.35)
    bat_wing(d, S, E, W, [T1, T2], (-0.6, 0.4, 1.2), bone=0.15, th=0.08, sag=0.12, membrane="gl", membrane2="gl", bone_role="g",
             finger_role="gd", claw="w", pre="f")
    c = vlerp(vlerp(T1, T2, 0.42), W, 0.36)
    n = norm(cross(vsub(T1, W), vsub(T2, W)))
    for sd, s in SIDES:                                                        # Glutaugen, von vorne und hinten sichtbar
        q, m = mirror(c, s), norm(mirror(n, s))
        u = norm(cross(m, (0, 1, 0)))
        gem(d, f"mg{sd}", q, u, m, 1.02, 0.13, "bd", f"WingTip{sd}")
        gem(d, f"mh{sd}", q, u, m, 0.72, 0.18, "am", f"WingTip{sd}")
        gem(d, f"mi{sd}", q, u, m, 0.34, 0.23, "k", f"WingTip{sd}")
        stump_leg(d, sd, s, (-0.35, 0.32, 1.1), (-0.05, 0.42, 0.65), (-0.25, 0.42, 0.12), 0.42, dark="gd", toes=3, foot=1.25, knee=False, claw=0.28)
    # langer Schwanz mit Aschefahne
    T = smooth([(-0.75, 0, 1.15), (-1.6, 0, 0.95), (-2.4, 0, 1.2), (-3.0, 0, 1.75)], 4)
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2])
    tube(d, "ta", T, [(0.52, 0.5), (0.4, 0.38), (0.3, 0.28), (0.2, 0.2)], "g", ["Tail1"] * 2 + ["Tail2"] * 2)
    v = norm(vsub(T[-1], T[-2]))
    nr = cross(v, (0, 1, 0))
    for i, y in enumerate((-0.65, 0, 0.65)):
        w = norm(vadd(v, (0, y, 0)))
        blade(d, f"tf{i}", vadd(T[-1], vmul(v, -0.08)), vadd(T[-1], vmul(w, 0.95 if y else 1.15)), 0.42, nr, 0.12, "gdd" if y else "bd", "Tail2")
    return finish(d, never=("f", "m", "ho"))

"""Pyrostrix – Feuer-Insel, Legendary, Grösse 6. Mächtiger Laufdrache mitten im Sprint, Flügel weit offen.

Erkennungsmerkmal: ab dem Knie brennende Laufbeine, Flammenmähne am kräftigen S-Hals, riesige Flügel, deren Rand aus Feuerfedern besteht,
langer Schwanz mit Feuerfeder-Fächer.   Gelenke: Wing/WingTip L/R, Neck, Neck2, Neck3, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.60, 0.11, 0.33),            # g   Weinrot-Magenta
    light=(1.0, 0.52, 0.12),       # gl  Orange (Haut, Federn)
    dark=(0.38, 0.06, 0.26),       # gd  Pflaume
    darker=(0.20, 0.05, 0.16),     # gdd
    belly=(1.0, 0.82, 0.40),       # b   Goldgelb
    belly_dark=(0.98, 0.34, 0.12), # bd  Glutrot-Orange
    mouth=(0.95, 0.42, 0.45),
    eye=(1.0, 0.90, 0.35),         # am  Weissglut-Gelb
)


def build():
    d = Dino("Pyrostrix", PAL, "Avian", 0.47)
    d.joint("Body", "Root", (-0.2, 0, 3.6))
    torso(d, [(-1.8, 0, 3.4), (-0.7, 0, 3.4), (0.95, 0, 3.8), (1.8, 0, 4.4)], [(1.35, 1.35), (1.1, 1.05), (1.85, 1.95), (1.35, 1.35)], n=4, belly="b",
          shoulder="gd", keel=0.18)
    # Hals: dick an der Brust, S-Bogen nach vorne
    P = smooth([(1.6, 0, 4.25), (2.6, 0, 4.75), (2.85, 0, 5.65), (3.0, 0, 6.4), (3.65, 0, 6.85)], 6)
    W = (1.3, 1.1, 0.96, 0.84, 0.76, 0.72)
    J = ["Neck"] * 2 + ["Neck2"] * 2 + ["Neck3"] * 2
    d.joint("Neck", "Body", P[0]), d.joint("Neck2", "Neck", P[2]), d.joint("Neck3", "Neck2", P[4])
    for i in range(6):
        a, b, w = P[i], P[i + 1], W[i]
        v = norm(vsub(b, a))
        o = cross((0, 1, 0), v)                                                # Kehle
        d.beam(f"ha{i}", a, b, w * 0.94, w, "g", J[i], up=vmul(o, -1), extend=w * 0.3)
        d.beam(f"hb{i}", vadd(vlerp(a, b, 0.06), vmul(o, w * 0.5)), vadd(vlerp(a, b, 0.94), vmul(o, w * 0.5)), w * 0.66, 0.16, "b" if i % 2 else "gl", J[i], up=o)
        m = vadd(vlerp(a, b, 0.5), vmul(o, -w * 0.38))
        L = 1.35 - 0.03 * i
        blade(d, f"mb{i}", m, vadd(m, vadd(vmul(o, -L), vmul(v, -0.75))), 0.85, (0, 1, 0), 0.24, "bd" if i % 2 else "gl", J[i])
        if i % 2:
            blade(d, f"mi{i}", m, vadd(m, vadd(vmul(o, -L * 0.7), vmul(v, -0.5))), 0.55, (0, 1, 0), 0.34, "am", J[i])
    k = dhead(d, (3.95, 0, 6.72), pitch(-8), 1.32, parent="Neck3", jaw_open=18, skull=(0.92, 0.82, 0.62), snout=(1.12, 0.5, 0.34),
              bridge=0.75, taper=0.7, nose="bump", brow=22, eye=1.2, upper=4, lower=0, tooth=0.13, fang=1.4, jaw=(0.93, 0.18),
              lip="gd", main="g", top="gd", cheek=False)
    for i, (y, L, r) in enumerate(((0, 1.5, "gl"), (0.2, 1.2, "bd"), (-0.2, 1.2, "bd"))):   # Flammenkamm
        p0 = (0.08 if i == 3 else -0.08, y, 0.56)
        v = norm((-1.0, y * 1.2, 0.8 if i < 3 else 1.0))
        k.blade(f"kf{i}", p0, vadd(p0, vmul(v, L)), 0.42, (0, 1, 0), 0.14, r)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.34, 0.5), (-0.9, s * 0.42, 0.25), 1.8, 0.26, 3, 17, (0, 1, 0), "b", "w")
        k.blade(f"wa{sd}", (-0.05, s * 0.4, 0.2), (-0.8, s * 0.85, -0.05), 0.42, (0.3, 0, 1), 0.09, "gl")

    # riesige Flügel: Flughaut, am Rand Feuerfedern
    S, sp, ch = (0.95, 0.8, 4.65), norm((-0.12, 0.78, 0.62)), norm((-0.85, 0, -0.5))
    at = lambda u, v: vadd(S, vadd(vmul(sp, u), vmul(ch, v)))
    Wr = at(3.3, -1.1)
    tips = [at(6.9, 0.0), at(5.9, 1.9), at(4.2, 2.7), at(2.5, 2.7)]
    bat_wing(d, S, at(1.6, -1.05), Wr, tips, (-1.3, 0.5, 3.95), bone=0.28, th=0.09, sag=0.12, inner_sag=0.15, membrane="gl", membrane2="bd", bone_role="g",
             finger_role="gd", claw="b", pre="f")
    nr = norm(cross(sp, ch))
    F = [(vlerp(tips[0], tips[1], t), Wr, L, "WingTip") for t, L in ((0.14, 1.75), (0.62, 1.65))] + \
        [(vlerp(tips[1], tips[2], t), Wr, L, "WingTip") for t, L in ((0.1, 1.5), (0.6, 1.45))] + \
        [(vlerp(tips[2], tips[3], t), Wr, L, "WingTip") for t, L in ((0.1, 1.4), (0.62, 1.3))]
    for sd, s in SIDES:
        for i, (a, o, L, j) in enumerate(F):                                   # Feuerfedern: dicht überlappend
            u = norm(vsub(a, o))
            m = vadd(a, vmul(u, -0.55))
            blade(d, f"ff{sd}{i}", mirror(m, s), mirror(vadd(m, vmul(u, L)), s), 1.15, mirror(nr, s), 0.13, "bd" if i % 2 else "am", j + sd)
    # Laufbeine im Sprint: kräftige Schenkel, ab dem Knie Feuer
    w = 1.08
    for sd, s in SIDES:
        st = 0.55 * s
        H, K, Q = (-0.7, 0.66, 3.3), (-0.7 + st * 0.6, 0.9, 1.7), (-0.7 + st, 0.92, -0.45)
        drake_leg(d, sd, s, H, K, Q, w, toes=2, claw=0.36, main="g", dark="bd", nail="w", foot=1.0)
        d.parts[[p.name for p in d.parts].index(f"lsh{sd}")].role = "gl"
        K2, A, Q = (mirror(p, s) for p in (vadd(K, (0.42 * w, 0.04 * w, 0.08 * w)), vadd(Q, (-0.55 * w, 0, 0.72 * w)), Q))
        d.box(f"lk{sd}", (0.62, 0.9, 0.5), K2, "gd", f"LegLower{sd}", rot=pitch(25))
        for i, (a, b, t, L, jn) in enumerate(((K2, A, 0.35, 1.7, "LegLower"), (A, Q, 0.1, 1.35, "Foot"))):
            m = vadd(vlerp(a, b, t), (-0.05, 0, 0))
            blade(d, f"bf{sd}{i}", m, vadd(m, (-L * 0.9, 0, L * 0.62)), 0.72, (0, 1, 0), 0.34, "bd" if i % 2 else "gl", jn + sd)
            blade(d, f"bk{sd}{i}", m, vadd(m, (-L * 0.6, 0, L * 0.4)), 0.42, (0, 1, 0), 0.42, "am", jn + sd)
    # Rückenflammen
    for i, (x, z) in enumerate(((0.3, 4.5), (-0.75, 4.05))):
        blade(d, f"ru{i}", (x + 0.25, 0, z - 0.12), (x - 0.6, 0, z + 0.95), 0.85, (0, 1, 0), 0.22, "bd" if i % 2 else "gl")
    # langer Schwanz mit Feuerfeder-Fächer
    T = smooth([(-1.75, 0, 3.4), (-3.3, 0, 3.0), (-5.0, 0, 2.7), (-6.6, 0, 3.1), (-7.7, 0, 4.0)], 6)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail3"]
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2]), d.joint("Tail3", "Tail2", T[4])
    tube(d, "ta", T, [(q, q * 0.96) for q in (1.15, 0.94, 0.76, 0.6, 0.46, 0.36)], "g", J)
    for i in range(4):
        a = vlerp(T[i], T[i + 1], 0.45)
        blade(d, f"tz{i}", vadd(a, (0.25, 0, 0.3 - 0.04 * i)), vadd(a, (-0.45, 0, 1.15 - 0.1 * i)), 0.7, (0, 1, 0), 0.18, "bd" if i % 2 else "gl", J[i])
    v0 = norm(vsub(T[-1], T[-2]))
    n0 = norm(cross(v0, (0, 1, 0)))
    for i, (a, L) in enumerate(((0, 2.4), (30, 2.0), (-30, 2.0), (60, 1.5), (-60, 1.5))):
        c, q = math.cos(math.radians(a)), math.sin(math.radians(a))
        v = norm(vadd(vmul(v0, c), vadd((0, q * 0.75, 0), vmul(n0, -q * 0.65))))
        feather(d, f"tf{i}", vadd(T[-1], vmul(v0, -0.1)), v, norm(vadd(n0, (0, 0.8, 0))), L, 0.6, 0.12, "bd" if i % 2 == 0 else "gl", "am", "Tail3", body=0.5)
    return finish(d, never=("ff", "bf", "ta", "hsk", "hji", "tf"))

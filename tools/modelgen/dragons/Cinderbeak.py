"""Cinderbeak – Feuer-Insel, Rare, Grösse 4. Wyvern im Gleitflug mit Aschekragen.

Erkennungsmerkmal: roter S-Hals, der aus einem Kragen gestaffelter heller Aschefedern steigt, Hornspitze an der Oberlippe, sehr breite,
zerfranste Flughaut.   Gelenke: Wing/WingTip L/R, Neck, Neck2, LegUpper/LegLower/Foot L/R, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.52, 0.31, 0.28),            # g   Dunkelbraun
    light=(0.93, 0.47, 0.18),      # gl  Rostorange (Flughaut)
    dark=(0.32, 0.18, 0.19),       # gd
    darker=(0.18, 0.10, 0.13),     # gdd
    belly=(0.92, 0.89, 0.88),      # b   Asche hell (Kragen)
    belly_dark=(1.0, 0.76, 0.28),  # bd  Horn
    mouth=(0.92, 0.30, 0.27),      # p   rote Haut
    mouth_dark=(0.70, 0.16, 0.18),
    eye=(1.0, 0.86, 0.22),
)


def build():
    d = Dino("Cinderbeak", PAL, "Pterosaur", 0.55)
    d.joint("Body", "Root", (-0.3, 0, 3.0))
    B = [(-1.9, 0, 2.7), (-0.95, 0, 2.8), (0.55, 0, 3.2), (1.2, 0, 3.6)]
    torso(d, B, [(1.0, 0.92), (0.88, 0.8), (1.5, 1.5), (1.05, 1.05)], n=5, belly="pd", belly2="p", shoulder="gd")
    # Hals: S-Bogen nach oben, an der Brust am dicksten
    N = smooth([(1.05, 0, 3.5), (1.95, 0, 3.75), (2.3, 0, 4.5), (2.35, 0, 5.15), (2.85, 0, 5.6)], 5)
    W = (1.0, 0.84, 0.7, 0.62, 0.58)
    J = ["Neck"] * 2 + ["Neck2"] * 3
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    for i in range(5):
        a, b, w = N[i], N[i + 1], W[i]
        v = norm(vsub(b, a))
        o = cross((0, 1, 0), v)
        d.beam(f"ha{i}", a, b, w * 0.94, w, "p", J[i], up=vmul(o, -1), extend=w * 0.3)
        d.beam(f"hb{i}", vadd(vlerp(a, b, 0.08), vmul(o, w * 0.48)), vadd(vlerp(a, b, 0.92), vmul(o, w * 0.48)), w * 0.64, 0.13, "pd", J[i], up=o)
        if i > 1:
            m = vadd(vlerp(a, b, 0.5), vmul(o, -w * 0.4))
            blade(d, f"hz{i}", m, vadd(m, vadd(vmul(o, -0.55), vmul(v, -0.35))), 0.45, (0, 1, 0), 0.14, "gdd", J[i])
    # Aschekragen: zwei gestaffelte Reihen, liegen nach hinten an
    for q, (t, r, L, n) in enumerate(((0.12, 0.5, 1.6, 8), (0.8, 0.4, 1.3, 7))):
        ax = norm(vsub(N[1], N[0]) if q == 0 else vsub(N[2], N[1]))
        mane(d, f"k{q}", vlerp(N[0], N[1], t), ax, (0, 0, 1), r, L, n, 0.72, ("b",), "Neck", back=1.35, th=0.14, arc=(-42, 222))

    k = dhead(d, (3.1, 0, 5.45), pitch(-10), 1.12, parent="Neck2", jaw_open=20, skull=(0.9, 0.82, 0.6), snout=(1.1, 0.5, 0.36),
              bridge=0.75, taper=0.74, nose="flat", brow=24, eye=1.3, eye_z=0.56, upper=4, lower=2, tooth=0.13, fang=0.6, jaw=(0.9, 0.18),
              cheek=False, main="p", top="gd", lip="pd", under="pd")
    xe = k.a["xe"]
    k.blade("hk", (xe - 0.1, 0, 0.2), (xe + 0.06, 0, -0.2), 0.3, (0, 1, 0), 0.15, "bd")      # Hornspitze an der Oberlippe
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.3, 0.52), (-0.95, s * 0.35, 0.3), 1.5, 0.24, 3, -13, (0, 1, 0), role="gdd", tip_role="bd")
        k.blade(f"wa{sd}", (-0.1, s * 0.4, 0.28), (-0.8, s * 0.85, 0.15), 0.38, (0.3, 0, 1), 0.1, "b")

    # sehr breite, zerfranste Flügel im Gleitflug
    S, sp, ch = (0.45, 0.6, 3.75), norm((-0.05, 0.88, 0.45)), norm((-0.86, 0, -0.5))
    at = lambda u, v: vadd(S, vadd(vmul(sp, u), vmul(ch, v)))
    Wr = at(2.95, -0.85)
    tips = [at(6.3, 0.3), at(5.4, 1.85), at(3.9, 2.5), at(2.2, 2.35)]
    bat_wing(d, S, at(1.4, -0.75), Wr, tips, (-1.4, 0.4, 2.95), bone=0.22, th=0.07, sag=0.24, inner_sag=0.25, membrane="gl", bone_role="g", finger_role="gd",
             claw="bd", pre="f")
    nr = norm(cross(sp, ch))
    for sd, s in SIDES:
        for i in range(2):                                                     # Fransen zwischen den Fingern
            a = vlerp(vlerp(tips[i], tips[i + 1], 0.5), Wr, 0.36)
            u = norm(vsub(vlerp(tips[i], tips[i + 1], 0.4 + 0.1 * i), Wr))
            blade(d, f"fr{sd}{i}", mirror(vadd(a, vmul(u, -0.12)), s), mirror(vadd(a, vmul(u, 0.75)), s), 0.5, mirror(nr, s), 0.08, "gl", f"WingTip{sd}")
        # kräftige, im Flug angezogene Beine
        H, K, F = (-1.3, s * 0.45, 2.6), (-0.8, s * 0.6, 1.95), (-1.55, s * 0.62, 1.45)
        jn = [f"{x}{sd}" for x in ("LegUpper", "LegLower", "Foot")]
        d.joint(jn[0], "Body", H), d.joint(jn[1], jn[0], K), d.joint(jn[2], jn[1], F)
        d.beam(f"lt{sd}", vadd(H, (0, 0, 0.12)), K, 0.62, 0.86, "g", jn[0], extend=0.2)
        d.beam(f"ls{sd}", K, F, 0.4, 0.44, "g", jn[1], extend=0.16)
        d.box(f"lk{sd}", (0.44, 0.42, 0.34), F, "bd", jn[2], rot=pitch(-30))
        for i, (x, y) in enumerate(((1, 0.6), (1, -0.6), (-0.8, 0))):
            q = vadd(F, (0.38 * x, 0.3 * y, -0.3))
            d.beam(f"lz{sd}{i}", F, q, 0.2, 0.22, "bd", jn[2], extend=0.1)
            d.spike(f"lc{sd}{i}", 0.18, 0.4, q, (0.35 * x, 0.2 * y, -1), "gdd", jn[2])
    # Schwanz mit ausgefranster Raute
    T = smooth([(-1.85, 0, 2.7), (-3.2, 0, 2.35), (-4.6, 0, 2.4), (-5.8, 0, 3.05)], 5)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3"]
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2]), d.joint("Tail3", "Tail2", T[4])
    tube(d, "ta", T, [(w, w * 0.92) for w in (0.82, 0.66, 0.52, 0.4, 0.3)], "g", J)
    for i, (x, z, j) in enumerate(((-1.4, 3.15, "Body"), (-2.35, 2.85, "Tail1"), (-3.3, 2.6, "Tail1"), (-4.2, 2.55, "Tail2"))):
        blade(d, f"za{i}", (x + 0.15, 0, z - 0.2), (x - 0.4, 0, z + 0.5 - 0.04 * i), 0.5, (0, 1, 0), 0.14, "gdd", j)
    v = norm(vsub(T[-1], T[-2]))
    n0 = cross(v, (0, 1, 0))
    for i, (y, z) in enumerate(((-0.6, 0), (0, 0), (0.6, 0), (0, 0.65), (0, -0.65))):
        u = norm(vadd(v, vadd((0, y, 0), vmul(n0, z))))
        blade(d, f"tf{i}", vadd(T[-1], vmul(v, -0.1)), vadd(T[-1], vmul(u, 1.75 if i == 1 else 1.25)), 0.55, n0 if y else (0, 1, 0), 0.12,
              "gl" if i == 1 else "b", "Tail3")
    return finish(d, never=("f", "k0", "k1", "hk"))

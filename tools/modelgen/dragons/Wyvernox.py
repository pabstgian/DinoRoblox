"""Wyvernox – Feuer-Insel, Legendary, Grösse 7. Schwerer Kampf-Wyvern: 2 dicke Beine, zerfetzte Flügel, Stachelkeule.

Erkennungsmerkmal: der Schwanz schwingt hoch hinter den Rücken und endet in einer grossen Stachelkugel, die Flughäute
sind tief eingerissen, am Kinn sitzen lange Hörner. Narben über Auge, Brust und Flanke. Gelenke: Tail1..3, Neck, Neck2.
"""
from dragons._bausteine import *

PAL = palette(
    (0.60, 0.17, 0.15),            # g   Blutrot
    light=(0.98, 0.52, 0.18),      # gl  Flughaut orange
    dark=(0.36, 0.11, 0.13),       # gd  dunkles Rot
    darker=(0.20, 0.17, 0.20),     # gdd Kohle
    belly=(0.93, 0.76, 0.52),      # b   Horn, Bauch
    belly_dark=(0.70, 0.52, 0.36), # bd
    mouth=(1.0, 0.62, 0.52),       # p   Narben, Zunge
    mouth_dark=(0.45, 0.08, 0.08),
    eye=(1.0, 0.84, 0.20),
)


def slash(d, name, a, b, w, nrm, role, j):
    """Narbe: schmale Raute."""
    m = vlerp(a, b, 0.5)
    blade(d, name + "a", m, a, w, nrm, 0.07, role, j)
    blade(d, name + "b", m, b, w, nrm, 0.07, role, j)


def build():
    d = Dino("Wyvernox", PAL, "Avian", 0.82)
    B = [(-1.55, 0, 2.3), (-0.65, 0, 2.62), (0.35, 0, 3.05), (1.25, 0, 3.6)]
    d.joint("Body", "Root", (-0.4, 0, 2.7))
    tube(d, "bo", B, [(1.35, 1.35), (1.75, 1.75), (1.9, 1.95)], "g", "Body")
    d.box("sh", (1.1, 2.35, 0.95), (0.55, 0, 3.5), "g", rot=pitch(25))                 # Schultern
    for i in range(4):                                                                  # Bauchplatten
        t = i / 3
        c = vlerp((-0.85, 0, 1.72), (1.42, 0, 2.95), t)
        d.box(f"ba{i}", (0.72, 1.15 + 0.12 * i, 0.22), c, "b" if i % 2 else "bd", rot=pitch(26 + 12 * t))
    # Hals
    N = [(1.15, 0, 3.75), (1.75, 0, 4.35), (2.1, 0, 5.0), (2.55, 0, 5.45)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    tube(d, "ne", N, [(1.25, 1.3), (1.0, 1.05), (0.88, 0.9)], "g", ["Neck", "Neck2", "Neck2"])
    for i, (q, w) in enumerate((((1.78, 0, 3.65), 0.9), ((2.25, 0, 4.4), 0.75))):
        d.box(f"nb{i}", (0.24, w, 0.75), q, "b" if i == 0 else "bd", "Neck" if i == 0 else "Neck2", rot=pitch(-28 + 10 * i))
    # Kopf: breit und kantig
    k = dhead(d, (2.65, 0, 5.3), pitch(-6), 1.22, parent="Neck2", jaw_open=22, skull=(0.95, 1.0, 0.7),
              snout=(0.95, 0.74, 0.4), bridge=0.7, taper=0.86, brow=22, eye=1.05, upper=4, lower=3, fang=1.6, tooth=0.17,
              top="gdd", lip="gd", jaw=(0.96, 0.24))
    xe = k.a["xe"]
    k.blade("nh", (xe - 0.35, 0, 0.42), (xe - 0.05, 0, 1.0), 0.42, (0, 1, 0), 0.16, "b")          # Nasenhorn
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.1, s * 0.36, 0.66), (-0.8, s * 0.55, 0.35), 1.5, 0.3, 3, 26, (0, -1, 0), "bd", "b", 0.5)
        k.horn(f"ki{sd}", (1.12, s * 0.26, -0.24), (0.45, s * 0.25, -1), 0.85, 0.2, 2, -26, (0, 1, 0), "bd", "b", 0.6)
        k.horn(f"kj{sd}", (0.45, s * 0.42, -0.2), (0.1, s * 0.35, -1), 0.6, 0.18, 1, 0, role="bd", tip_role="b")
        k.blade(f"wa{sd}", (-0.1, s * 0.5, 0.25), (-0.7, s * 0.95, 0.2), 0.45, (0.3, 0, 1), 0.12, "gdd")
    # Narbe quer über dem rechten Auge und auf der Schnauze
    a = k.p((0.62, -0.42, 0.72)), k.p((0.18, -0.53, 0.02))
    slash(d, "na0", a[0], a[1], 0.14, k.dir((0.2, -1, 0)), "p", "Head")
    # Rückenzacken Hals -> Schwanz
    for i, (q, h, j) in enumerate((((2.0, 0, 5.4), 0.6, "Neck2"), ((1.5, 0, 4.85), 0.7, "Neck2"), ((0.85, 0, 4.2), 0.85, "Neck"),
                                   ((-0.05, 0, 3.75), 0.85, "Body"), ((-0.85, 0, 3.35), 0.75, "Body"))):
        blade(d, f"za{i}", vadd(q, (0, 0, -0.12)), vadd(q, (-0.6 * h, 0, h)), 0.62, (0, 1, 0), 0.2, "gdd", j)
    # Schwanz schwingt hoch, Stachelkugel
    T = [(-1.4, 0, 2.35), (-2.45, 0, 2.0), (-3.5, 0, 2.05), (-4.4, 0, 2.6), (-4.85, 0, 3.55), (-4.75, 0, 4.5)]
    for n, i in (("Tail1", 0), ("Tail2", 2), ("Tail3", 3)):
        d.joint(n, "Body" if i == 0 else "Tail1" if i == 2 else "Tail2", T[i])
    tube(d, "ta", T, [(1.1, 1.1), (0.9, 0.9), (0.72, 0.72), (0.58, 0.58), (0.5, 0.5)], "g",
         ["Tail1", "Tail1", "Tail2", "Tail3", "Tail3"])
    for i, (q, h, v, j) in enumerate((((-1.9, 0, 2.65), 0.6, (-0.4, 0, 1), "Tail1"), ((-2.95, 0, 2.4), 0.55, (-0.2, 0, 1), "Tail1"),
                                      ((-3.75, 0, 2.62), 0.5, (0.4, 0, 1), "Tail2"), ((-4.42, 0, 3.15), 0.5, (0.9, 0, 0.6), "Tail3"))):
        blade(d, f"zt{i}", q, vadd(q, vmul(norm(v), h)), 0.5, (0, 1, 0), 0.17, "gdd", j)
    c = (-4.6, 0, 5.15)
    ball(d, "ke", c, 0.92, "gdd", "Tail3")
    d.box("kr", (0.95, 0.95, 0.3), (-4.72, 0, 4.5), "bd", "Tail3")
    d.box("kg", (1.62, 1.62, 0.2), c, "am", "Tail3", rot=yaw(22))                          # Glutring
    dirs = [(0, 0, 1), (1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0)]
    dirs += [(x, y, z) for x in (1, -1) for y in (1, -1) for z in (0.95, -0.75)]
    for i, v in enumerate(dirs):
        v = norm(v)
        nr = norm(cross(v, (0.3, 0.5, 0.8)))
        q = vadd(c, vmul(v, 0.6))
        blade(d, f"ks{i}", q, vadd(c, vmul(v, 1.8)), 0.6, nr, 0.24, "b", "Tail3")
    # Beine
    for sd, s in SIDES:
        stump_leg(d, sd, s, (-0.45, 0.95, 2.45), (0.1, 1.2, 1.3), (-0.35, 1.2, 0.17), 1.05, claw=0.3)
        blade(d, f"ks{sd}", (0.4, 1.2 * s, 1.35), (0.95, 1.2 * s, 1.85), 0.42, (0, 1, 0), 0.22, "gdd", f"LegLower{sd}")
        # Krallennarben an Flanke und Schenkel
        for i in range(3):
            x = -0.55 + 0.3 * i
            slash(d, f"nb{sd}{i}", (x + 0.22, 1.56 * s, 2.35), (x - 0.02, 1.66 * s, 1.65), 0.15, (0, 1, 0.14 * s), "p", f"LegUpper{sd}")
        # Flügel: tief eingerissen
        S, E, W, R0 = (mirror(p, s) for p in ((0.75, 0.9, 3.85), (0.0, 2.2, 5.0), (0.85, 3.4, 6.15), (-0.95, 0.8, 3.05)))
        TP = [mirror(p, s) for p in ((0.35, 7.0, 6.9), (-1.2, 6.6, 5.0), (-2.2, 5.0, 3.5), (-2.0, 3.1, 2.85))]
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", S), d.joint(jt, jw, W)
        d.beam(f"wu{sd}", S, E, 0.42, 0.46, "g", jw, extend=0.25)
        d.beam(f"wf{sd}", E, W, 0.34, 0.36, "g", jw, extend=0.25)
        d.box(f"wk{sd}", (0.46, 0.46, 0.46), W, "gdd", jt)
        up = norm(vsub(W, E))
        blade(d, f"wc{sd}", W, vadd(W, vadd(vmul(up, 0.95), (0.55, 0, 0))), 0.34, (0, 1, 0.3), 0.18, "b", jt)
        for i, t in enumerate(TP):
            d.beam(f"wi{sd}{i}", W, t, 0.17, 0.17, "gd", jt)
        for i in range(3):
            a, b = TP[i], TP[i + 1]
            e = (0.42, 0.62, 0.5)[i]
            m1 = vlerp(vlerp(a, b, e - 0.02), W, 0.08)
            m2 = vlerp(vlerp(a, b, e + 0.12), W, (0.42, 0.5, 0.38)[i])
            q = vlerp(W, vlerp(a, b, e), 0.42)                    # hier endet der Riss
            tri(d, f"wm{sd}{i}", W, vlerp(W, a, 0.94), m1, 0.06, "gl", jt)
            tri(d, f"wn{sd}{i}", W, m2, vlerp(W, b, 0.94), 0.06, "gl", jt)
        L = TP[-1]
        m = vlerp(vlerp(L, R0, 0.5), E, 0.35)
        for nm, A, B_, C in (("wx", W, L, E), ("wy", E, L, m), ("wz", E, m, R0), ("wq", E, R0, S)):
            tri(d, f"{nm}{sd}", A, B_, C, 0.06, "gl", jw)
    return finish(d, never=("ks", "ke", "wm", "wn"))

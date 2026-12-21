"""Pyrohawk – Feuer-Insel, Rare, Grösse 4. Schneller Wyvern mit schmalen spitzen Sichelflügeln.

Erkennungsmerkmal: Flügel laufen in eine einzige lange Spitze aus und sind nach hinten gepfeilt; aschviolett mit leuchtenden
Glutstreifen auf Flügeln, Flanken und Schwanz, Hakenschnauze, vorgestreckte Hakenkrallen. Gelenke: Wing/WingTip, Neck2, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.42, 0.34, 0.46),            # g   Aschviolett
    light=(0.60, 0.50, 0.60),      # gl  Flughaut
    dark=(0.27, 0.21, 0.31),       # gd  Kohle
    darker=(0.16, 0.13, 0.19),     # gdd
    belly=(1.0, 0.88, 0.70),       # b   Creme
    belly_dark=(1.0, 0.70, 0.16),  # bd  Gelb (Füsse, Schnauzenhaken)
    mouth=(0.92, 0.42, 0.36),
    eye=(1.0, 0.50, 0.08),         # am  Glut
)


def build():
    d = Dino("Pyrohawk", PAL, "Avian", 0.74)
    P = [(-0.95, 0, 2.35), (0.05, 0, 2.6), (0.95, 0, 2.95)]
    d.joint("Body", "Root", P[1])
    d.beam("bo0", P[0], P[1], 0.86, 0.8, "g", extend=0.3)
    d.beam("bo1", P[1], P[2], 1.05, 1.05, "g", extend=0.25)
    for i, (a, b, w, dz) in enumerate(((P[0], P[1], 0.6, -0.42), (P[1], P[2], 0.74, -0.55))):
        for n in (0, 1):
            d.beam(f"bu{i}{n}", vadd(vlerp(a, b, 0.5 * n + 0.04), (0.1, 0, dz)), vadd(vlerp(a, b, 0.5 * n + 0.46), (0.1, 0, dz)), w, 0.12, "b")
    for sd, s in SIDES:                                                    # Glutstreifen an der Flanke
        for i, (x, z, y) in enumerate(((0.75, 2.72, 0.53), (0.4, 2.58, 0.53), (-0.35, 2.38, 0.44), (-0.7, 2.28, 0.44))):
            d.box(f"st{sd}{i}", (0.14, 0.08, 0.55), (x, y * s, z), "am", rot=pitch(-28))
    # Hals: geschwungen
    N = [P[2], (1.65, 0, 3.45), (2.15, 0, 4.0)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    for i, (w, j) in enumerate(((0.68, "Neck"), (0.54, "Neck2"))):
        x = norm(vsub(N[i + 1], N[i]))
        z = norm(cross(x, (0, 1, 0)))
        d.beam(f"ne{i}", N[i], N[i + 1], w, w, "g", j, up=z, extend=0.22)
        d.beam(f"nu{i}", vadd(vlerp(N[i], N[i + 1], 0.12), vmul(z, -w * 0.5)), vadd(vlerp(N[i], N[i + 1], 0.95), vmul(z, -w * 0.5)), w * 0.68, 0.1, "b", j, up=z)
        m = vadd(vlerp(N[i], N[i + 1], 0.5), vmul(z, w * 0.42))
        blade(d, f"nz{i}", m, vadd(m, vadd(vmul(z, 0.26), vmul(x, -0.55))), 0.5, (0, 1, 0), 0.14, "am", j)
    k = dhead(d, vadd(N[2], (0.12, 0, -0.12)), pitch(-8), 1.05, parent="Neck2", jaw_open=20, skull=(0.95, 0.76, 0.58), snout=(0.85, 0.46, 0.32),
              bridge=0.85, taper=0.7, nose="flat", brow=26, eye=1.05, eye_z=0.58, upper=3, lower=2, hook=0.36, jaw=(0.88, 0.16), tooth=0.12,
              cheek=False, lip="bd", top="gd")
    for p in d.parts:                                                      # Schnabelhaken schmaler
        if p.name.startswith("hhk"):
            p.size = (p.size[0], p.size[1] * 0.75, p.size[2])
    for sd, s in SIDES:                                                    # lange gerade Hörner, ganz nach hinten gelegt
        k.horn(f"ho{sd}", (-0.12, s * 0.26, 0.5), (-1, s * 0.22, 0.28), 1.55, 0.22, 3, -5, (0, -1, 0), "gdd", "bd", 0.45)
        k.blade(f"oh{sd}", (-0.15, s * 0.38, 0.26), (-0.95, s * 0.72, 0.18), 0.32, (0, 0.6 * s, 1), 0.1, "gl")
        k.blade(f"bs{sd}", (0.36, s * 0.4, 0.2), (0.05, s * 0.41, -0.08), 0.2, (0, 1, 0), 0.06, "am")
    # Sichelflügel
    S, E, W = (0.45, 0.42, 3.05), (0.35, 1.2, 3.75), (0.95, 2.15, 4.1)
    tips, root, sag = [(-1.75, 5.1, 4.55), (-1.15, 3.0, 3.35), (-1.25, 1.7, 2.95)], (-0.6, 0.4, 2.65), 0.34
    bat_wing(d, S, E, W, tips, root, bone=0.17, th=0.08, sag=sag, membrane="gl", bone_role="gd", finger_role="gd", claw="bd")
    for sd, s in SIDES:
        W_, A, B, C = (mirror(p, s) for p in (W, *tips))
        for i, (p, q) in enumerate(((A, B), (B, C))):
            m = vlerp(vlerp(p, q, 0.5), W_, sag)
            for n, t in enumerate((0.42, 0.62, 0.82) if i == 0 else (0.8,)):
                a, b = vlerp(W_, p, t), vlerp(W_, m, t)
                plate(d, f"gs{sd}{i}{n}", a, b, 0.17, 0.14, norm(cross(vsub(p, W_), vsub(m, W_))), "am", f"WingTip{sd}")
        # Beine nach vorn gestreckt, Hakenkrallen
        stump_leg(d, sd, s, (-0.5, 0.36, 2.2), (0.1, 0.55, 1.7), (0.6, 0.58, 1.4), 0.4, toes=0, main="g", dark="bd", knee=False)
        for t in range(3):
            y = 0.58 + 0.2 * (t - 1)
            d.beam(f"ze{sd}{t}", (0.72, (0.58 + 0.12 * (t - 1)) * s, 1.4), (1.05, y * s, 1.5), 0.13, 0.17, "bd", f"Foot{sd}")
            d.spike(f"kr{sd}{t}", 0.18, 0.46, (1.03, y * s, 1.54), (0.6, 0, -0.85), "w", f"Foot{sd}")
    # langer Schwanz mit Pfeilspitze
    T = [(-1.0, 0, 2.35), (-1.9, 0, 2.2), (-2.9, 0, 2.3), (-3.9, 0, 2.65), (-4.7, 0, 3.05)]
    par = "Body"
    for i, w in enumerate((0.56, 0.44, 0.33, 0.24)):
        if i < 3:
            d.joint(f"Tail{i + 1}", par, T[i])
            par = f"Tail{i + 1}"
        d.beam(f"ta{i}", T[i], T[i + 1], w, w, "g", par, extend=0.16)
        d.beam(f"tr{i}", vlerp(T[i], T[i + 1], 0.42), vlerp(T[i], T[i + 1], 0.58), w + 0.08, w + 0.08, "am", par)
    v = norm(vsub(T[4], T[3]))
    for sd, s in SIDES:
        tri(d, f"pf{sd}", vadd(T[4], vmul(v, -0.05)), vadd(T[4], vadd(vmul(v, -0.35), (0, 0.55 * s, 0))), vadd(T[4], vmul(v, 1.0)), 0.13, "am", par)
    d.beam("pk", T[4], vadd(T[4], vmul(v, 0.55)), 0.16, 0.2, "gdd", par)
    return finish(d)

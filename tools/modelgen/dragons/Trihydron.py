"""Trihydron – Tempel-Insel, Legendary, Grösse 7. Sumpf-Hydra mit drei langen Hälsen auf breitem, flachem Körper.

Erkennungsmerkmal: drei lange S-Hälse mit Flossenkamm (Mitte hoch, links und rechts weit ausgestellt), Schilf und Rohrkolben
auf dem Rücken, Schwimmhäute, giftgrün leuchtende Beulen. Keine Flügel.
Gelenke: Mitte = Neck, Neck2, Neck3, Head, Jaw; links H1Neck, H1Neck2, H1Neck3, H1Head, H1Jaw; rechts H2...; Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.52, 0.62, 0.24),            # g   Sumpfgrün-Oliv
    light=(0.20, 0.74, 0.66),      # gl  Türkis (Schwimmhäute, Flossen)
    dark=(0.33, 0.42, 0.17),       # gd  Oliv dunkel
    darker=(0.20, 0.22, 0.13),     # gdd
    belly=(0.95, 0.90, 0.56),      # b   Schilfgelb
    belly_dark=(0.52, 0.32, 0.18), # bd  Rohrkolben-Braun
    mouth=(0.80, 0.34, 0.58),
    eye=(0.72, 1.0, 0.16),         # am  Giftgrün
)


def build():
    d = Dino("Trihydron", PAL, "Sprawler", 1.05)
    d.joint("Body", "Root", (-0.6, 0, 1.2))
    d.box("bo", (3.0, 2.1, 1.15), (-0.7, 0, 1.25), "g")
    d.box("bs", (2.2, 2.6, 0.8), (-0.7, 0, 1.2), "g")
    d.box("sh", (1.1, 2.3, 1.15), (0.75, 0, 1.45), "g", rot=pitch(14))
    d.box("bt", (2.5, 1.4, 0.3), (-0.8, 0, 1.9), "gdd")
    d.box("be", (2.8, 1.6, 0.16), (-0.6, 0, 0.66), "b")
    for i, (x, y, r) in enumerate(((0.35, 0.85, 0.34), (-0.35, -0.95, 0.4), (-1.15, 0.95, 0.42), (-1.75, -0.8, 0.32), (0.45, -0.8, 0.28))):
        d.box(f"gb{i}", (r, r, r), (x, y, 1.78), "am", rot=rot(roll(45), pitch(35)))       # Giftbeulen
    # Schilf auf dem Rücken: Halme mit Rohrkolben und Blätter
    for i, (x, y, h, lx, ly) in enumerate(((-0.25, 0.3, 1.9, -0.12, 0.12), (-0.75, -0.25, 2.3, -0.2, -0.1), (-1.3, 0.25, 2.0, -0.3, 0.12),
                                           (-1.75, -0.2, 1.5, -0.42, -0.1), (-0.3, -0.55, 1.45, -0.1, -0.25))):
        a, v = (x, y, 1.95), norm((lx, ly, 1))
        d.beam(f"ha{i}", a, vadd(a, vmul(v, h)), 0.1, 0.1, "gd")
        d.beam(f"ro{i}", vadd(a, vmul(v, h * 0.72)), vadd(a, vmul(v, h * 0.72 + 0.5)), 0.24, 0.24, "bd")
        w = norm((lx * 2 - 0.35, ly * 5, 1))
        blade(d, f"bl{i}", a, vadd(a, vmul(w, h * 0.78)), 0.3, (0.3, 1, 0), 0.07, "gl" if i % 2 else "g")

    # drei Hälse mit Köpfen: jeder schaut anders
    HALS = (("", 0.0, [(0.95, 0, 1.75), (1.25, 0, 2.95), (1.1, 0, 4.2), (1.85, 0, 5.1)], 0, -6, 1.12, 20),
            ("H1", 1.0, [(0.85, 0.75, 1.65), (1.65, 1.35, 2.2), (1.75, 1.95, 3.3), (2.35, 2.35, 3.95)], 22, 2, 1.0, 12),
            ("H2", -1.0, [(0.85, -0.75, 1.65), (1.85, -1.25, 1.75), (2.35, -1.9, 2.45), (3.05, -2.2, 2.75)], -14, -10, 1.0, 28))
    for h, (H, s, N, yw, pt, sc, op) in enumerate(HALS):
        P = smooth(N, 5)
        J = [f"{H}Neck", f"{H}Neck", f"{H}Neck2", f"{H}Neck2", f"{H}Neck3"]
        for i, t in enumerate((0, 2, 4)):
            d.joint(J[t], "Body" if i == 0 else J[t - 1], P[t])
        for i in range(5):
            w = (0.8, 0.7, 0.6, 0.54, 0.5)[i] * (1 if h == 0 else 0.94)
            x = norm(vsub(P[i + 1], P[i]))
            z = vadd((-1, 0, 0.35), (0, 0, 0))
            z = norm(vsub(z, vmul(x, dot(z, x))))
            y = cross(z, x)
            c = vlerp(P[i], P[i + 1], 0.5)
            L = vlen(vsub(P[i + 1], P[i]))
            Rm = cols(x, y, z)
            d.add(f"n{h}{i}", "box", (L + w * 0.35, w, w), c, Rm, "g", J[i])
            d.add(f"nb{h}{i}", "box", (L * 0.86, w * 0.66, 0.12), vadd(c, vmul(z, -w * 0.5)), Rm, "b", J[i])
            if i > 0:                                          # Flossenkamm
                a = vadd(c, vmul(z, w * 0.42))
                blade(d, f"nf{h}{i}", a, vadd(a, vadd(vmul(z, 0.55), vmul(x, -0.4))), 0.62, y, 0.09, "gl", J[i])
        k = dhead(d, vadd(P[-1], (0.05, 0.04 * s, -0.2)), rot(yaw(yw), pitch(pt)), sc, j=f"{H}Head", jj=f"{H}Jaw", parent=J[-1], pre=f"h{h}",
                  jaw_open=op, skull=(0.85, 0.86, 0.5), snout=(1.05, 0.62, 0.27), bridge=0.5, taper=0.92, nose="bump", brow=18, eye=0.95, eye_x=0.12,
                  eye_z=0.66, upper=2, lower=1, tooth=0.14, fang=1.3, jaw=(0.96, 0.17), cheek=False, lite=True, top="gd", lip="gd")
        for sd, t in SIDES:                                    # Ohrflossen und Hörner, je Kopf anders
            k.blade(f"of{sd}", (-0.15, t * 0.38, 0.25), (-0.65, t * 1.05, 0.5), 0.6, (0.6, 0, 1), 0.08, "gl")
            if h == 0:
                k.horn(f"ho{sd}", (-0.15, t * 0.26, 0.46), (-0.7, t * 0.35, 0.75), 1.05, 0.2, 2, 18, (0, -1, 0), "bd", "b")
            else:
                k.horn(f"ho{sd}", (-0.15, t * 0.3, 0.44), (-0.6, t * 0.6, 0.6), 0.62, 0.18, 1, role="bd", tip_role="b")
        k.box("gt", (0.16, 0.16, 0.34), (0.95, 0, -0.32), "am", jaw=True)          # Gifttropfen am Kinn
    # Beine: breit ausgestellt, grosse Schwimmfüsse
    for sd, s in SIDES:
        for x, nm, pre, q in ((-1.75, ("LegUpper", "LegLower", "Foot"), "l", -0.1), (0.65, ("FrontUpper", "FrontLower", "FrontFoot"), "v", 0.35)):
            H, K, F = (x, 1.05 * s, 1.25), (x + q * 0.6, 1.85 * s, 1.15), (x + q, 2.0 * s, 0.18)
            js = [f"{n}{sd}" for n in nm]
            d.joint(js[0], "Body", H), d.joint(js[1], js[0], K), d.joint(js[2], js[1], F)
            d.beam(f"{pre}t{sd}", H, K, 0.78, 0.74, "g", js[0], extend=0.3)
            d.beam(f"{pre}s{sd}", K, F, 0.58, 0.6, "g", js[1], up=(1, 0, 0), extend=0.15)
            d.box(f"{pre}f{sd}", (0.6, 0.6, 0.24), vadd(F, (0.05, 0, -0.04)), "gd", js[2])
            Z = [vadd(F, (1.05 * math.cos(math.radians(a)), 1.05 * math.sin(math.radians(a)) + 0.18 * s, -0.08)) for a in (-42, 0, 42)]
            A = vadd(F, (0.05, 0.02 * s, -0.04))
            for i in range(2):
                tri(d, f"{pre}h{sd}{i}", A, Z[i], Z[i + 1], 0.09, "gl", js[2])
            for i in range(3):
                d.beam(f"{pre}z{sd}{i}", A, vlerp(A, Z[i], 1.08), 0.15, 0.17, "gd", js[2])
    # Schwanz: breit wie bei einem Molch, Paddel mit Flosse
    T = [(-2.0, 0, 1.25), (-3.0, 0.15, 0.95), (-4.0, 0.1, 0.72), (-4.9, -0.25, 0.62), (-5.7, -0.75, 0.7)]
    for i in range(4):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[i])
        w = (1.25, 0.92, 0.66, 0.44)[i]
        d.beam(f"ta{i}", T[i], T[i + 1], w, w * 0.85, "g" if i % 2 == 0 else "gd", f"Tail{i + 1}", extend=0.25)
        a = vadd(vlerp(T[i], T[i + 1], 0.45), (0, 0, w * 0.36))
        blade(d, f"tf{i}", a, vadd(a, (-0.65, -0.05 * i, 0.72)), 0.95, norm(cross((0, 0, 1), vsub(T[i + 1], T[i]))), 0.1, "gl", f"Tail{i + 1}")
    v = norm(vsub(T[4], T[3]))
    n = norm(cross((0, 0, 1), v))
    e = vadd(T[4], vmul(v, -0.2))
    blade(d, "pa0", e, vadd(e, vadd(vmul(v, 1.1), (0, 0, 0.95))), 0.6, n, 0.1, "gl", "Tail4")
    blade(d, "pa1", e, vadd(e, vadd(vmul(v, 1.3), (0, 0, 0.1))), 0.6, n, 0.1, "gl", "Tail4")
    return finish(d, never=("ha", "ro", "gb"))

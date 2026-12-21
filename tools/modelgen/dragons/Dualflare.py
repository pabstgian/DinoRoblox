"""Dualflare – Feuer-Insel, Epic, Grösse 5. Nachtblauer Wyvern mit zwei langen Schwänzen, einer brennt blau, einer orange.

Erkennungsmerkmal: links alles blau (Flughaut, Hornspitzen, Schwanzflamme), rechts alles orange; die Schwänze schwingen in zwei
Bögen seitlich hoch. Gelenke: Tail1 (Ansatz), TailL1..3 / TailR1..3, Neck, Neck2, Wing/WingTip, LegUpper/LegLower/Foot.
"""
from dragons._bausteine import *

PAL = palette(
    (0.22, 0.27, 0.50),            # g   Nachtblau
    light=(0.18, 0.66, 1.0),       # gl  blaues Feuer
    dark=(0.14, 0.16, 0.33),       # gd
    darker=(0.08, 0.09, 0.19),     # gdd
    belly=(0.95, 0.92, 0.88),      # b   Elfenbein
    belly_dark=(1.0, 0.50, 0.08),  # bd  oranges Feuer
    mouth=(0.92, 0.42, 0.42),
    eye=(1.0, 0.90, 0.45),         # am  helles Glühen
)


def flame(d, name, at, v, L, W, nrm, role, j):
    """Flammenbüschel: Mitte, zwei Seitenzungen, heller Kern."""
    v = norm(v)
    for i, (a, l) in enumerate(((0, 1.0), (32, 0.66), (-32, 0.66))):
        blade(d, f"{name}{i}", vadd(at, vmul(v, -0.1)), vadd(at, vmul(rotate_about(v, norm(nrm), a), L * l)),
              W * (1 if i == 0 else 0.75), nrm, 0.16, role, j)
    blade(d, f"{name}k", at, vadd(at, vmul(v, L * 0.6)), W * 0.5, nrm, 0.26, "am", j)


def build():
    d = Dino("Dualflare", PAL, "Avian", 0.8)
    P = [(-1.0, 0, 2.15), (-0.1, 0, 2.6), (0.65, 0, 3.35)]
    d.joint("Body", "Root", P[1])
    d.beam("bo0", P[0], P[1], 1.0, 1.0, "g", extend=0.3), d.beam("bo1", P[1], P[2], 1.2, 1.15, "g", extend=0.3)
    for i in range(4):                                                     # Bauchplatten und Rückenzacken
        a, b = (P[0], P[1]) if i < 2 else (P[1], P[2])
        x = norm(vsub(b, a))
        z = norm(cross(x, (0, 1, 0)))
        t = 0.5 * (i % 2)
        d.beam(f"bu{i}", vadd(vlerp(a, b, t + 0.05), vmul(z, -0.56)), vadd(vlerp(a, b, t + 0.45), vmul(z, -0.56)), 0.78, 0.16, "b", up=z)
        m = vadd(vlerp(a, b, t + 0.25), vmul(z, 0.5))
        blade(d, f"rz{i}", m, vadd(m, vadd(vmul(z, 0.45), vmul(x, -0.35))), 0.45, (0, 1, 0), 0.18, "b")
    N = [P[2], (1.0, 0, 4.15), (0.95, 0, 4.95), (1.35, 0, 5.55)]           # S-Hals
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    for i, (w, j) in enumerate(((0.78, "Neck"), (0.62, "Neck2"), (0.56, "Neck2"))):
        x = norm(vsub(N[i + 1], N[i]))
        z = norm(cross(x, (0, 1, 0)))
        d.beam(f"ne{i}", N[i], N[i + 1], w, w, "g", j, up=z, extend=0.25)
        d.beam(f"nu{i}", vadd(vlerp(N[i], N[i + 1], 0.08), vmul(z, -w * 0.5)), vadd(vlerp(N[i], N[i + 1], 0.92), vmul(z, -w * 0.5)),
               w * 0.7, 0.12, "b", j, up=z)
        m = vadd(vlerp(N[i], N[i + 1], 0.5), vmul(z, w * 0.42))
        blade(d, f"nz{i}", m, vadd(m, vadd(vmul(z, 0.42), vmul(x, -0.3))), 0.42, (0, 1, 0), 0.16, "b", j)
    k = dhead(d, (1.5, 0, 5.4), pitch(-6), 1.15, parent="Neck2", jaw_open=20, skull=(0.9, 0.82, 0.62), snout=(0.85, 0.5, 0.34),
              bridge=0.75, taper=0.76, nose="flat", brow=20, eye=1.1, eye_z=0.58, upper=4, lower=3, tooth=0.13, cheek=False)
    for sd, s in SIDES:
        c = "gl" if s > 0 else "bd"
        k.horn(f"ho{sd}", (-0.12, s * 0.28, 0.55), (-0.75, s * 0.55, 0.65), 1.55, 0.22, 3, 20, (0, -1, 0), "gdd", c, 0.55)
        k.horn(f"hp{sd}", (-0.2, s * 0.38, 0.25), (-0.8, s * 0.7, 0.05), 0.6, 0.17, 1, role="gdd", tip_role=c)
        k.box(f"sr{sd}", (0.62, 0.06, 0.1), (0.62, s * 0.29, 0.26), c, r=pitch(-14))
        for i, (x, z) in enumerate(((0.35, 3.05), (0.0, 2.75), (-0.55, 2.35))):       # Glutrauten an der Flanke
            gem(d, f"fr{sd}{i}", (x, (0.6 if i < 2 else 0.5) * s, z), (1, 0, 1), (0, 1, 0), 0.4, 0.1, c)
        stump_leg(d, sd, s, (-0.45, 0.5, 2.25), (0.1, 0.72, 1.25), (-0.35, 0.72, 0.14), 0.62, toes=3, claw=0.36, foot=1.1, nail="b")
    bat_wing(d, (0.25, 0.55, 3.35), (-0.6, 1.5, 4.3), (-0.05, 2.35, 5.6),
             [(-0.6, 4.0, 7.2), (-1.35, 4.5, 5.4), (-1.75, 3.9, 3.7), (-1.6, 2.5, 2.9)], (-0.75, 0.5, 2.5),
             bone=0.19, th=0.08, sag=0.3, bone_role="gd", finger_role="gd", claw="b")
    for p in d.parts:                                                      # rechte Flughaut orange
        if p.name[:3] in ("wma", "wmb", "wmc", "wmd", "wme", "wmf") and p.joint.endswith("R"):
            p.role = "bd"
    # zwei Schwänze
    d.joint("Tail1", "Body", (-1.05, 0, 2.1))
    d.box("tb", (0.8, 1.15, 0.8), (-1.25, 0, 2.0), "g", "Tail1", rot=pitch(20))
    for sd, s in SIDES:
        c = "gl" if s > 0 else "bd"
        T = smooth([(-1.4, 0.3 * s, 1.95), (-2.3, 0.8 * s, 1.25), (-3.4, 1.7 * s, 1.0), (-4.3, 2.5 * s, 1.7), (-4.4, 2.5 * s, 2.9),
                    (-4.0, 2.0 * s, 3.7)], 7)
        par = "Tail1"
        for i in range(7):
            if i % 2 == 0 and i < 6:
                d.joint(f"Tail{sd}{i // 2 + 1}", par, T[i])
                par = f"Tail{sd}{i // 2 + 1}"
            w = 0.62 - 0.065 * i
            d.beam(f"ta{sd}{i}", T[i], T[i + 1], w, w, "g" if i < 4 else c, par, extend=0.16)
            m = vlerp(T[i], T[i + 1], 0.5)
            if i in (0, 2):
                blade(d, f"tz{sd}{i}", vadd(m, (0, 0, w * 0.4)), vadd(m, (-0.3, 0, w * 0.4 + 0.42)), 0.42, (0, 1, 0), 0.16, "b", par)
            if i > 3:                                                      # Flammen am Schwanzrücken
                v = norm(vsub(T[i + 1], T[i]))
                o = norm(vsub(m, (-3.3, 1.2 * s, 2.4)))
                blade(d, f"fz{sd}{i}", vadd(m, vmul(o, w * 0.3)), vadd(m, vadd(vmul(o, 0.75), vmul(v, 0.6))), 0.5, cross(v, o), 0.14, c, par)
        v = norm(vsub(T[7], T[6]))
        flame(d, f"fl{sd}", T[7], v, 1.35, 0.62, norm(cross(v, (0.3, s, 0))), c, par)
    return finish(d, neon_names=("fl", "fz", "fr"), never=("fl", "fz"))

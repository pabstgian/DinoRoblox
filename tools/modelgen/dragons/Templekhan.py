"""Templekhan – Hybrid Feuer + Tempel, Mythic, Grösse 9. Jade-Tempeldrache mit Lava in den Rissen.

Erkennungsmerkmal: EIN gewaltiges Hörnerpaar wie bei einem Stier, weit zur Seite und dann steil nach oben, mit Goldringen und
Glutspitzen. Jadekörper mit gestuftem Goldgrat (Tempelstufen), Terrakotta-Schwingen weit offen, darin glühende Lavarisse.
Gelenke: Neck, Neck2, Wing/WingTip L/R, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.10, 0.60, 0.48),            # g   Jade
    light=(0.46, 0.84, 0.64),      # gl  helle Jade
    dark=(0.86, 0.38, 0.20),       # gd  Terrakotta
    darker=(0.30, 0.14, 0.13),     # gdd gebrannter Ton
    belly=(1.0, 0.90, 0.68),       # b   Elfenbein / Sandstein
    belly_dark=(1.0, 0.75, 0.18),  # bd  Tempelgold
    mouth=(0.95, 0.40, 0.32),
    eye=(1.0, 0.56, 0.10),         # am  Glut
)


def riss(d, name, pts, nrm, w, j):
    """Glühender Riss: Zickzack aus dünnen Leuchtstreifen."""
    for i, (a, b) in enumerate(zip(pts, pts[1:])):
        e = vmul(norm(vsub(b, a)), w * 0.25)
        plate(d, f"{name}{i}", vsub(a, e), vadd(b, e), w * (1 - 0.18 * i), 0.14, nrm, "am", j)


def stufe(d, name, c, up, fwd, s, j):
    """Goldene Tempelstufe auf dem Rücken: breiter Sockel, schmaler Aufsatz."""
    y = norm(cross(up, fwd))
    f = Frame(c, cols(cross(y, norm(up)), y, norm(up)))
    d.box(f"{name}a", (0.8 * s, 0.62 * s, 0.42 * s), (0, 0, 0.12 * s), "bd", j, frame=f)
    d.box(f"{name}b", (0.44 * s, 0.4 * s, 0.4 * s), (0, 0, 0.5 * s), "gd", j, frame=f)


def build():
    d = Dino("Templekhan", PAL, "Ceratopsian", 0.57)
    d.joint("Body", "Root", (-0.3, 0, 3.2))
    # Rumpf: Schultern hoch, Rücken fällt zur Hüfte ab
    torso(d, [(-2.5, 0, 2.6), (-1.2, 0, 2.85), (0.5, 0, 3.6), (1.6, 0, 4.2)], [(1.45, 1.35), (1.25, 1.2), (2.1, 2.2), (1.45, 1.5)],
          belly="b", keel=0.2)
    for i, (x, z, s) in enumerate(((0.75, 4.78, 1.15), (-0.2, 4.35, 1.1), (-1.1, 3.72, 1.0), (-1.95, 3.42, 0.9))):
        stufe(d, f"st{i}", (x, 0, z), norm((-0.35, 0, 1)), (1, 0, 0), s, "Body")
    for sd, s in SIDES:                                            # Schulterplatte in Tempelstufen mit Glutstein
        r = mmul(roll(-16 * s), pitch(-20))
        d.box(f"sp{sd}", (1.35, 0.3, 1.35), (0.6, 1.08 * s, 3.95), "bd", rot=r)
        d.box(f"sq{sd}", (0.95, 0.3, 0.95), (0.6, 1.2 * s, 3.95), "gd", rot=r)
        d.box(f"sr{sd}", (0.5, 0.3, 0.5), (0.6, 1.32 * s, 3.95), "am", rot=r)
        riss(d, f"ri{sd}", [(-0.4, 0.92 * s, 3.8), (-0.85, 0.8 * s, 3.45), (-0.5, 0.8 * s, 3.1), (-0.85, 0.68 * s, 2.55)], (0, s, 0), 0.2, "Body")
    # Hals: kräftiger Nacken, stolz aufgebogen
    N = smooth([(1.4, 0, 4.2), (2.5, 0, 4.9), (2.9, 0, 5.9), (3.5, 0, 6.8)], 4)
    J = ["Neck", "Neck", "Neck2", "Neck2"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    Z = ((1.4, 1.5), (1.22, 1.3), (1.08, 1.12), (0.98, 1.0))
    for i in range(4):
        a, b, (w, h) = N[i], N[i + 1], Z[i]
        d.beam(f"ne{i}", a, b, w, h, "g", J[i], up=(-1, 0, 0.6), extend=0.3 * w)
        f = norm(cross((0, 1, 0), vsub(b, a)))                    # nach vorne
        o = vmul(f, h * 0.5)
        d.beam(f"nb{i}", vadd(a, o), vadd(b, o), w * 0.62, 0.2, "b" if i % 2 else "bd", J[i], up=f, extend=0.04)
        stufe(d, f"ns{i}", vadd(vlerp(a, b, 0.5), vmul(o, -0.95)), vmul(f, -1), norm(vsub(b, a)), 0.95 - 0.08 * i, J[i])
    k = dhead(d, (3.65, 0, 6.45), pitch(-14), 1.55, parent="Neck2", jaw_open=17, skull=(0.95, 0.96, 0.7), snout=(1.05, 0.66, 0.4),
              bridge=0.75, taper=0.84, nose="bump", brow=24, eye=1.1, upper=4, lower=2, tooth=0.15, fang=1.3, top="bd", lip="gd", under="b",
              cheek=False)
    for sd, s in SIDES:                                            # Stierhörner: weit hinaus, dann steil hoch
        H = smooth([k.p(q) for q in ((-0.12, 0.34 * s, 0.6), (-0.3, 1.05 * s, 0.66), (-0.45, 1.75 * s, 1.0), (-0.45, 2.15 * s, 1.75), (-0.25, 2.1 * s, 2.55))], 6)
        W = (0.74, 0.7, 0.62, 0.52, 0.42, 0.3)
        for i in range(6):
            d.beam(f"ho{sd}{i}", H[i], H[i + 1], W[i], W[i], "gdd" if i == 0 else "b", "Head", extend=0.4 * W[i])
        d.spike(f"hs{sd}", 0.28, 0.75, H[6], vsub(H[6], H[5]), "am", "Head")
        for q, i in enumerate((1, 3)):
            d.beam(f"hr{sd}{q}", vlerp(H[i], H[i + 1], 0.35), vlerp(H[i], H[i + 1], 0.75), W[i] + 0.16, W[i] + 0.16, "bd", "Head")
        k.blade(f"oh{sd}", (-0.22, 0.42 * s, 0.2), (-0.85, 0.95 * s, 0.0), 0.36, (0.3, 0, 1), 0.12, "gd")
    # Schwingen: weit offen, breit, Terrakotta mit Lavarissen
    S, E, W = (0.4, 0.95, 4.35), (-0.5, 2.5, 6.3), (0.2, 4.7, 7.7)
    tips = [(-0.6, 9.2, 8.9), (-2.7, 8.9, 7.2), (-4.1, 7.2, 5.6), (-4.4, 4.7, 4.5)]
    bat_wing(d, S, E, W, tips, (-1.7, 0.7, 3.3), bone=0.36, th=0.09, sag=0.2, membrane="gd", membrane2="gd", bone_role="g", finger_role="bd",
             claw="b", inner_sag=0.2)
    for sd, s in SIDES:
        for i in range(3):
            a, b = tips[i], tips[i + 1]
            nr = norm(cross(vsub(a, W), vsub(b, W)))
            P = [vadd(W, vadd(vmul(vsub(a, W), p), vmul(vsub(b, W), q))) for p, q in ((0.12, 0.1), (0.3, 0.16), (0.32, 0.34), (0.5, 0.3))]
            riss(d, f"wr{sd}{i}", [mirror(p, s) for p in P], mirror(nr, s), 0.24, f"WingTip{sd}")
    # Beine: vorne lang und kräftig, hinten geknickt
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-2.0, 0.9, 2.5), (-1.95, 1.05, 1.4), (-2.05, 1.12, 0.2), 1.12, dark="gdd", nail="bd", claw=0.32, scale="gl")
        drake_leg(d, sd, s, (0.75, 0.95, 3.3), (0.75, 1.15, 1.75), (0.95, 1.2, 0.2), 1.12, names=("FrontUpper", "FrontLower", "FrontFoot"),
                  pre="v", dark="gdd", nail="bd", claw=0.32, front=True)
    # Schwanz mit goldener Speerspitze
    T = smooth([(-2.6, 0, 2.6), (-4.0, 0, 1.9), (-5.5, 0, 1.6), (-6.9, 0, 2.1), (-7.9, 0, 3.2)], 6)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail4"]
    for i, a in enumerate((0, 2, 4, 5)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[a])
    tube(d, "ta", T, [(1.15, 1.08), (0.96, 0.9), (0.8, 0.75), (0.64, 0.6), (0.5, 0.48), (0.38, 0.38)], "g", J)
    for i in (0, 2, 4):
        stufe(d, f"ts{i}", vadd(vlerp(T[i], T[i + 1], 0.6), (0, 0, 0.46 - 0.06 * i)), (0, 0, 1), (1, 0, 0), 0.8 - 0.09 * i, J[i])
    u = norm(vsub(T[6], T[5]))
    m = vadd(T[6], vmul(u, 0.55))
    for i, nr in enumerate(((0, 1, 0), norm(cross(u, (0, 1, 0))))):  # Speerspitze: zwei gekreuzte Rauten, Glutkern
        blade(d, f"tv{i}", m, vadd(T[6], vmul(u, -0.25)), 1.25, nr, 0.24, "bd", "Tail4")
        blade(d, f"tw{i}", vadd(m, vmul(u, -0.02)), vadd(T[6], vmul(u, 2.1)), 1.25, nr, 0.24, "bd", "Tail4")
    d.add("tk", "box", (0.5, 0.5, 0.5), m, mmul(rot_to_dir(u), yaw(45)), "am", "Tail4")
    return finish(d, first=("lto", "lcl", "vto", "vcl", "hlt", "hut"), never=("ho", "hsk", "w", "ta", "tv", "tw", "tk"))

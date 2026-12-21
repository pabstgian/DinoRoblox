"""Pompeior – Feuer-Insel, Epic, Grösse 5. Schleichender Drache aus erstarrter Asche mit Glut im Innern.

Erkennungsmerkmal: grosse helle Aschestein-Platten über einem durchgehenden Glutkern, schmale leuchtende Fugen und Zackenrisse auf Rumpf,
Hals und beiden Flügeln.   Gelenke: Wing/WingTip L/R, Neck, Neck2, Tail1..3 (Shards ist entfallen).
"""
from dragons._bausteine import *

PAL = palette(
    (0.84, 0.79, 0.72),            # g   Aschestein hell
    light=(0.96, 0.93, 0.87),      # gl  Bruchkante
    dark=(0.62, 0.57, 0.53),       # gd  Stein dunkel
    darker=(0.34, 0.29, 0.30),     # gdd
    belly=(0.74, 0.67, 0.60),      # b
    belly_dark=(1.0, 0.36, 0.08),  # bd  Glut (Neon)
    mouth=(1.0, 0.50, 0.20),
    mouth_dark=(0.78, 0.20, 0.08),
    eye=(1.0, 0.72, 0.16),         # am  Glut hell
)


def chunk(d, n, a, b, w, h, j, role="g", gap=0.07, up=(0, 0, 1)):
    """Grosse Steinplatte rund um den Glutkern: füllt das Stück bis auf eine schmale Fuge am Ende."""
    v = norm(vsub(b, a))
    p, q = vadd(a, vmul(v, gap)), vadd(b, vmul(v, -gap))
    d.beam(f"{n}k", a, b, w * 0.88, h * 0.9, "bd", j, extend=0.1, up=up)
    d.beam(f"{n}a", p, q, w, h * 0.8, role, j, up=up)
    d.beam(f"{n}b", p, q, w * 0.72, h * 1.08, role, j, up=up)


def crack(d, n, pts, nrm, j, w=0.09, th=0.05):
    """Leuchtender Zackenriss auf einer Fläche."""
    for i in range(len(pts) - 1):
        plate(d, f"{n}{i}", pts[i], pts[i + 1], w * (1 - 0.15 * i), th, nrm, "bd", j)


def build():
    d = Dino("Pompeior", PAL, "Sprawler", 0.66)
    d.joint("Body", "Root", (-0.4, 0, 2.2))
    P = [(-2.4, 0, 2.2), (-1.35, 0, 2.1), (-0.25, 0, 2.2), (1.0, 0, 2.55), (1.75, 0, 2.85)]
    for i, (w, h) in enumerate(((1.2, 1.15), (0.98, 0.95), (1.5, 1.45), (1.15, 1.15))):
        chunk(d, f"b{i}", P[i], P[i + 1], w, h, "Body", ("g", "g", "g", "g")[i])
    for sd, s in SIDES:                                                        # Zackenrisse an Brust und Hüfte
        crack(d, f"cr{sd}", [(0.95, s * 0.765, 2.95), (0.6, s * 0.765, 2.55), (0.75, s * 0.765, 2.3), (0.35, s * 0.765, 1.95)], (0, s, 0), "Body", 0.1)
        d.box(f"sh{sd}", (1.05, 0.32, 0.8), (0.45, s * 0.62, 2.95), "gl", rot=mmul(roll(-26 * s), pitch(16)))    # Schulterplatte
    # Hals: kräftig, vorgestreckt und angehoben
    N = smooth([(1.6, 0, 2.8), (2.4, 0, 3.05), (2.95, 0, 3.6), (3.6, 0, 3.95)], 3)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    for i, w in enumerate((1.02, 0.88, 0.78)):
        chunk(d, f"n{i}", N[i], N[i + 1], w, w, "Neck" if i == 0 else "Neck2", "g", up=(-0.5, 0, 1))
    # Rückenscherben
    for i, (x, z, L, j) in enumerate(((2.75, 3.85, 0.5, "Neck2"), (2.0, 3.38, 0.65, "Neck"), (1.2, 3.25, 0.8, "Body"), (0.3, 3.0, 0.8, "Body"),
                                      (-0.75, 2.6, 0.7, "Body"), (-1.75, 2.7, 0.65, "Body"))):
        blade(d, f"rz{i}", (x + 0.2, 0, z - 0.15), (x - 0.4, 0, z + L), 0.62, (0, 1, 0), 0.2, "gl", j)

    k = dhead(d, (3.8, 0, 3.72), pitch(-10), 1.3, parent="Neck2", jaw_open=20, skull=(0.95, 0.84, 0.6), snout=(1.05, 0.54, 0.34),
              bridge=0.75, taper=0.74, nose="flat", brow=24, eye=1.2, upper=4, lower=2, tooth=0.14, fang=1.4, jaw=(0.94, 0.18), lip="gd",
              top="gl", cheek=False)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.3, 0.52), (-1, s * 0.3, 0.2), 1.5, 0.28, 3, 13, (0, 1, 0), role="gdd", tip_role="gl")
        k.box(f"rs{sd}", (0.42, 0.05, 0.07), (-0.08, s * 0.43, 0.24), "bd", r=pitch(38))    # Risse im Gesicht
        k.box(f"rt{sd}", (0.36, 0.05, 0.07), (0.82, s * 0.275, 0.2), "bd", r=pitch(-30))
        k.blade(f"oh{sd}", (-0.15, s * 0.4, 0.4), (-0.7, s * 0.9, 0.5), 0.36, (0.3, 0, 1), 0.12, "gd")
    # schleichende Beine (Schrittstellung), Glutfuge am Knie
    for x, z, nm, pre, w, fr in ((-2.0, 2.05, ("LegUpper", "LegLower", "Foot"), "l", 0.84, False),
                                 (0.85, 2.3, ("FrontUpper", "FrontLower", "FrontFoot"), "v", 0.78, True)):
        for sd, s in SIDES:
            st = 0.32 * s * (-1 if fr else 1)
            H, K, F = (x, 0.55, z), (x + st * 0.6, 0.74, z * 0.5), (x + st + (0.1 if fr else 0), 0.76, -0.12)
            drake_leg(d, sd, s, H, K, F, w, nm, toes=3, claw=0.3, dark="gd", nail="gdd", pre=pre, front=fr)
            Kw = vadd(mirror(K, s), ((-0.38 if fr else 0.42) * w, 0, 0.06 * w))
            d.box(f"{pre}g{sd}", (w * 0.74, w * 0.7, 0.16), vadd(Kw, (0, 0, -0.18 * w)), "bd", nm[1] + sd)
            y = s * (0.6 + w * 0.47)
            crack(d, f"{pre}r{sd}", [(x + 0.42, y, z + 0.36), (x - 0.02, y, z + 0.1), (x + 0.2, y, z - 0.1), (x - 0.28, y + 0.02 * s, z - 0.45)], (0, s, 0), nm[0] + sd, 0.08, 0.1)
    # langer Schwanz aus grossen Stücken, Speerspitze
    T = smooth([(-2.35, 0, 2.2), (-3.6, 0, 1.75), (-4.9, 0, 1.5), (-6.0, 0, 2.0), (-6.5, 0, 2.95)], 6)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail3"]
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2]), d.joint("Tail3", "Tail2", T[4])
    for i, w in enumerate((0.92, 0.78, 0.64, 0.52, 0.42, 0.32)):
        v = norm(vsub(T[i + 1], T[i]))
        d.beam(f"tk{i}", T[i], T[i + 1], w * 0.85, w * 0.85, "bd", J[i], extend=0.1)
        d.beam(f"ts{i}", vadd(T[i], vmul(v, 0.05)), vadd(T[i + 1], vmul(v, -0.06)), w, w, ("g", "g", "g", "b", "b", "gd")[i], J[i])
    v = norm(vsub(T[-1], T[-2]))
    blade(d, "te", T[-1], vadd(T[-1], vmul(v, 1.2)), 0.85, (0, 1, 0), 0.2, "gl", "Tail3")
    blade(d, "tf", T[-1], vadd(T[-1], vmul(v, -0.45)), 0.85, (0, 1, 0), 0.2, "gl", "Tail3")
    # Steinflügel, beide ganz: eckige Haut, Glutrisse
    S, sp, ch = (0.7, 0.6, 3.15), norm((-0.32, 0.6, 0.74)), norm((-0.86, 0.1, -0.42))
    at = lambda u, v: vadd(S, vadd(vmul(sp, u), vmul(ch, v)))
    bat_wing(d, S, at(1.35, -0.8), at(2.7, -0.85), [at(5.2, -0.3), at(4.6, 1.6), at(3.1, 2.4), at(1.7, 2.3)], (-1.2, 0.45, 2.55), bone=0.24,
             th=0.12, sag=0.14, inner_sag=0.18, membrane="g", membrane2="b", bone_role="gd", finger_role="gdd", claw="gl", pre="f")
    nr = norm(cross(sp, ch))
    for sd, s in SIDES:
        for i, (q, j) in enumerate((([(2.8, -0.75), (3.4, -0.35), (3.55, 0.05), (4.15, 0.1), (4.55, 0.5)], "WingTip"),
                                    ([(2.75, -0.7), (3.1, 0.0), (3.0, 0.5), (3.5, 1.0), (3.6, 1.65)], "WingTip"),
                                    ([(1.35, -0.7), (1.55, 0.1), (1.15, 0.6), (1.3, 1.1), (0.95, 1.5)], "Wing"))):
            crack(d, f"fv{sd}{i}", [mirror(at(*t), s) for t in q], mirror(nr, s), j + sd, 0.14, 0.2)
    return finish(d, neon=("am", "bd"), never=("f", "b", "tk", "te", "tf"))

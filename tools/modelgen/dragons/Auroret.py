"""Auroret – Eis-Insel, Rare, Grösse 4. Verspielter Nordlicht-Drache mit Leuchtfächer am Schwanz.

Erkennungsmerkmal: der schlanke Schwanz schwingt in einem S nach oben, wechselt von Grün nach Violett und endet in einem leuchtenden
Nordlicht-Fächer. Spielhaltung (Brust tief, Kopf neugierig hoch), Flügel mit runden Hautbögen in Mint und Flieder.
Gelenke zusätzlich: Neck2, WingL/R, WingTipL/R, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.28, 0.80, 0.66),            # g   Nordlicht-Grün
    light=(0.66, 0.97, 0.80),      # gl  Mint
    dark=(0.50, 0.34, 0.88),       # gd  Violett
    darker=(0.22, 0.16, 0.46),     # gdd Nachtviolett
    belly=(0.95, 0.98, 1.0),       # b   Schneeweiss
    belly_dark=(0.80, 0.56, 1.0),  # bd  Flieder
    mouth=(0.95, 0.50, 0.68),
    eye=(0.45, 1.0, 0.70),         # am  Nordlicht
)


def build():
    d = Dino("Auroret", PAL, "Sprawler", 0.66)
    d.joint("Body", "Root", (0, 0, 1.6))
    torso(d, [(-1.45, 0, 2.05), (-0.6, 0, 1.8), (0.55, 0, 1.6), (1.15, 0, 1.95)], [(1.05, 1.05), (0.9, 0.88), (1.3, 1.25), (0.78, 0.8)], n=4)
    # Hals: geschwungen, Kopf hoch
    N = smooth([(0.95, 0, 1.75), (1.6, 0, 2.2), (1.8, 0, 2.85), (2.1, 0, 3.35)], 3)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    nj = ["Neck", "Neck", "Neck2"]
    tube(d, "ne", N, [(0.74, 0.78), (0.62, 0.66), (0.56, 0.6)], "g", nj, up=(-1, 0, 0.6))
    for i in range(3):
        a, b = N[i], N[i + 1]
        f = norm(cross((0, 1, 0), vsub(b, a)))
        d.beam(f"nb{i}", vadd(a, vmul(f, 0.38 - 0.04 * i)), vadd(b, vmul(f, 0.35 - 0.04 * i)), 0.44, 0.14, "b", nj[i], up=f, extend=0.04)
    k = dhead(d, (2.3, 0, 3.1), pitch(-6), 1.15, parent="Neck2", jaw_open=14, skull=(0.9, 0.92, 0.7), snout=(0.92, 0.52, 0.34),
              bridge=0.8, taper=0.76, nose="bump", brow=10, eye=1.35, eye_x=0.27, eye_z=0.5, round_eye=True, upper=3, lower=0,
              tooth=0.12, jaw=(0.94, 0.17), cheek=False, top="gd", lip="b")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.1, s * 0.28, 0.62), (-0.85, s * 0.22, 0.7), 1.45, 0.22, 3, -12, (0, -1, 0), "b", "gl")
        for i, (x, y, z, w) in enumerate(((-0.75, 0.95, 0.72, 0.42), (-0.8, 0.85, 0.2, 0.36))):       # Flossenohr
            k.blade(f"oh{sd}{i}", (-0.12, s * 0.42, 0.46 - 0.16 * i), (x, s * y, z), w, (0.7, 0, 0.7), 0.1, ("bd", "gd")[i])
    # Nordlicht-Flügel: runde Hautbögen, Farbe wechselt von Feld zu Feld
    bat_wing(d, (0.55, 0.5, 2.1), (0.05, 1.25, 3.3), (0.45, 2.15, 4.4), [(-0.75, 4.35, 5.5), (-2.4, 4.4, 4.2), (-2.75, 3.1, 2.7)], (-1.1, 0.42, 2.15),
             bone=0.17, sag=-0.12, inner_sag=0.12, membrane="gl", membrane2="bd", bone_role="g", finger_role="gd", claw="b", th=0.08)
    for i, (x, z, j) in enumerate(((0.55, 2.2, "Body"), (-0.15, 2.2, "Body"), (-0.85, 2.38, "Body"), (-1.5, 2.55, "Body"))):
        blade(d, f"za{i}", (x + 0.1, 0, z - 0.16), (x - 0.35, 0, z + 0.42), 0.46, (0, 1, 0), 0.14, "gd", j)
    # Schwanz: schlanker S-Bogen, Leuchtband seitlich, Fächer am Ende
    P = smooth([(-1.6, 0, 2.1), (-2.7, 0, 1.7), (-3.8, 0, 1.95), (-4.4, 0, 2.95), (-4.2, 0, 3.9)], 6)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail3"]
    R = ["g", "g", "gl", "gl", "bd", "gd"]
    for i, t in ((1, 0), (2, 2), (3, 4)):
        d.joint(f"Tail{i}", "Body" if i == 1 else f"Tail{i - 1}", P[t])
    for i in range(6):
        a, b = P[i], P[i + 1]
        z = norm(cross(vsub(b, a), (0, 1, 0)))
        q = (0.84, 0.7, 0.6, 0.52, 0.44, 0.38)[i]
        d.beam(f"ts{i}", a, b, q, q, R[i], J[i], up=z, extend=0.3 * q)
        if 0 < i < 5:
            for sd, s in SIDES:
                o = (0, s * (q * 0.5 + 0.02), 0)
                d.beam(f"tl{i}{sd}", vadd(a, o), vadd(b, o), 0.07, q * 0.26, "am", J[i], up=z)
        if i < 4:
            c = vadd(vlerp(a, b, 0.5), vmul(z, -q * 0.42 if z[2] < 0 else q * 0.42))
            blade(d, f"tz{i}", c, vadd(c, vadd(vmul(z, -0.45 if z[2] < 0 else 0.45), vmul(norm(vsub(a, b)), 0.4))), 0.44, (0, 1, 0), 0.13, "gd", J[i])
    v = norm(vsub(P[6], P[5]))
    d.joint("Tail4", "Tail3", P[6])
    e = vadd(P[6], vmul(v, -0.1))
    for i, (a, L, r) in enumerate(((0, 1.9, "am"), (33, 1.75, "bd"), (-33, 1.75, "bd"), (66, 1.35, "gd"), (-66, 1.35, "gd"))):      # Leuchtfächer
        w = rotate_about(v, (0, 1, 0), a)
        m = vadd(e, vmul(w, L * 0.48))
        nr = (0, 1, 0)
        blade(d, f"sp{i}", m, e, 0.62, nr, 0.16 + 0.06 * (i == 0), r, "Tail4")
        blade(d, f"sq{i}", vadd(m, vmul(w, -0.01)), vadd(e, vmul(w, L)), 0.62, nr, 0.16 + 0.06 * (i == 0), r, "Tail4")
    for sd, s in SIDES:                                        # hinten hoch, vorne gestreckt
        drake_leg(d, sd, s, (-1.2, 0.5, 1.95), (-0.95, 0.66, 1.1), (-1.15, 0.72, 0.13), 0.66, toes=2, dark="gd", nail="b", claw=0.32, bend=1.1)
        drake_leg(d, sd, s, (0.6, 0.55, 1.6), (0.65, 0.76, 0.8), (1.25, 0.82, 0.13), 0.56, ("FrontUpper", "FrontLower", "FrontFoot"),
                  toes=2, dark="gd", nail="b", pre="v", claw=0.34, front=True)
    return finish(d, never=("sp", "sq", "ohL", "ohR"))

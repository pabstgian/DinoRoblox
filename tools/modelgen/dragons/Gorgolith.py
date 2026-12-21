"""Gorgolith – Tempel-Insel, Epic, Grösse 5. Wasserspeier-Drache aus Schiefer, auf 2 Beinen geduckt vor dem Absprung.

Erkennungsmerkmal: lauernde Haltung (tief angewinkelte Hinterbeine, Brust hoch, Klauen griffbereit), Widderhörner,
halb geöffnete Steinschwingen mit hohen Handgelenken, glühende Risse in Haut und Flügeln.
Gelenke: LegUpper/LegLower/Foot, ArmUpper/ArmLower/Hand, Wing/WingTip, Neck, Neck2, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.56, 0.62, 0.70),            # g   Schiefergrau-Blau
    light=(0.76, 0.81, 0.85),      # gl  Stein hell (Flügelhaut)
    dark=(0.38, 0.44, 0.54),       # gd  Stein dunkel
    darker=(0.22, 0.26, 0.35),     # gdd
    belly=(0.88, 0.89, 0.86),      # b   Steinhorn
    belly_dark=(0.46, 0.62, 0.36), # bd  Moosflechte
    mouth=(0.80, 0.34, 0.30),
    eye=(1.0, 0.52, 0.12),         # am  Glut
)


def crack(d, name, pts, j, w=0.07):
    """Glühender Riss: Zickzack aus dünnen Quadern, halb im Stein."""
    for i in range(len(pts) - 1):
        d.beam(f"{name}{i}", pts[i], pts[i + 1], w * (1 - 0.15 * i), w * (1 - 0.15 * i), "am", j, extend=w * 0.5)


def hind_leg(d, sd, s, H, F, w, kx=0.55, kz=0.47, main="g", dark="gd", nail="w", claw=0.3, toes=3, pre="l"):
    """Hinterbein: schräger Schenkel nach vorne unten, schmaler Unterschenkel nach hinten, Fersengelenk, Krallen."""
    H, F = mirror(H, s), mirror(F, s)
    K = (H[0] + kx * w, F[1], F[2] + (H[2] - F[2]) * kz)
    A = vadd(F, (-0.55 * w, 0, 0.62 * w))
    ju, jl, jf = f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    fw = (1, 0, 0)
    d.beam(f"{pre}th{sd}", vadd(H, (-0.12 * w, 0, 0.42 * w)), vlerp(H, K, 0.72), w, w * 1.25, main, ju, up=fw)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.3), K, w * 0.84, w * 0.92, main, ju, up=fw, extend=w * 0.4)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.62, w * 0.6, main, jl, up=fw, extend=w * 0.3)
    d.beam(f"{pre}fe{sd}", A, vadd(F, (0.05 * w, 0, 0.02 * w)), w * 0.56, w * 0.48, dark, jf, up=fw, extend=w * 0.14)
    d.box(f"{pre}fo{sd}", (w * 1.0, w * 0.86, w * 0.3), vadd(F, (w * 0.26, 0, 0)), dark, jf)
    for t in range(toes):
        q = -1 + 2 * t / (toes - 1)
        d.spike(f"{pre}cl{sd}{t}", w * claw, w * claw * 1.9, vadd(F, (w * 0.72, 0.3 * q * w, -0.02 * w)), (1, 0.3 * q, -0.2), nail, jf)


def fore_leg(d, sd, s, S, E, F, w, main="g", dark="gd", nail="w", claw=0.3, toes=3, pre="v",
             names=("FrontUpper", "FrontLower", "FrontFoot")):
    """Vorderbein: kräftiger Oberarm, Ellbogen nach hinten, schmaler Unterarm, Pranke mit Krallen."""
    S, E, F = (mirror(p, s) for p in (S, E, F))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    A = vadd(F, (-0.08 * w, 0, 0.16 * w))
    d.joint(ju, "Body", S), d.joint(jl, ju, E), d.joint(jf, jl, A)
    fw = (1, 0, 0)
    d.beam(f"{pre}th{sd}", vadd(S, (0, 0, 0.35 * w)), vlerp(S, E, 0.7), w * 0.95, w * 1.2, main, ju, up=fw)
    d.beam(f"{pre}tk{sd}", vlerp(S, E, 0.35), E, w * 0.8, w * 0.88, main, ju, up=fw, extend=w * 0.3)
    d.beam(f"{pre}sh{sd}", E, A, w * 0.62, w * 0.66, main, jl, up=fw, extend=w * 0.26)
    d.box(f"{pre}fo{sd}", (w * 1.02, w * 0.92, w * 0.32), vadd(F, (w * 0.2, 0, 0)), dark, jf)
    for t in range(toes):
        q = -1 + 2 * t / (toes - 1)
        d.spike(f"{pre}cl{sd}{t}", w * claw, w * claw * 1.9, vadd(F, (w * 0.66, 0.32 * q * w, -0.02 * w)), (1, 0.3 * q, -0.2), nail, jf)


def build():
    d = Dino("Gorgolith", PAL, "Raptor", 0.72)
    d.joint("Body", "Root", (-0.6, 0, 2.4))
    torso(d, [(-1.1, 0, 1.6), (-0.7, 0, 2.35), (0.1, 0, 3.3), (0.55, 0, 4.0)], [(1.2, 1.15), (0.92, 0.88), (1.45, 1.35), (0.85, 0.9)],
          n=5, role="g", belly="gl", keel=0.14, shoulder="gd")
    # Hals: Bogen nach vorne, der Blick lauert nach unten
    N = [(0.45, 0, 3.85), (0.75, 0, 4.65), (1.3, 0, 5.15), (1.95, 0, 5.2)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    for i, w in enumerate((0.84, 0.7, 0.62)):
        j = "Neck" if i == 0 else "Neck2"
        x = norm(vsub(N[i + 1], N[i]))
        z = norm(cross(x, (0, 1, 0)))
        d.beam(f"ne{i}", N[i], N[i + 1], w * 0.94, w, "g", j, up=z, extend=0.28)
        o = vmul(z, -w * 0.5)
        d.beam(f"nu{i}", vadd(vlerp(N[i], N[i + 1], 0.06), o), vadd(vlerp(N[i], N[i + 1], 0.9), o), w * 0.62, 0.12, "gl", j, up=z)
        q = vadd(vlerp(N[i], N[i + 1], 0.5), vmul(z, w * 0.42))
        blade(d, f"nz{i}", q, vadd(q, vadd(vmul(z, 0.5), vmul(x, -0.45))), 0.5, (0, 1, 0), 0.18, "gdd", j)
    for i, (x, z) in enumerate(((-0.35, 4.05), (-0.82, 3.12), (-1.2, 2.5))):                      # Rückenzacken
        blade(d, f"rz{i}", (x, 0, z - 0.15), (x - 0.62, 0, z + 0.4), 0.58, (0, 1, 0), 0.2, "gdd")
    k = dhead(d, (2.05, 0, 4.97), pitch(-16), 1.12, parent="Neck2", jaw_open=20, skull=(0.9, 0.86, 0.62), snout=(0.92, 0.58, 0.35),
              bridge=0.75, taper=0.8, nose="bump", brow=24, eye=1.1, upper=2, lower=2, tooth=0.14, fang=1.5, jaw=(0.98, 0.22),
              lip="gd", under="gl", socket="gdd", cheek=False)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.08, s * 0.32, 0.54), (-0.75, s * 0.55, 0.55), 1.95, 0.28, 4, -36, (0, 1, -0.25 * s), "b", "gdd", 0.5)
        k.blade(f"oh{sd}", (-0.14, s * 0.4, 0.3), (-0.8, s * 0.95, 0.35), 0.42, (0.5, 0, 1), 0.12, "gd")

    # Beine: Hinterbeine tief angewinkelt, Klauen griffbereit
    for sd, s in SIDES:
        hind_leg(d, sd, s, (-0.95, 0.66, 1.95), (-0.2, 1.12, 0.15), 0.96, kx=1.25, kz=0.55, nail="b")
        fore_leg(d, sd, s, (0.3, 0.8, 3.35), (0.2, 1.2, 2.45), (1.1, 1.05, 2.05), 0.6, nail="b", claw=0.36, pre="a",
                 names=("ArmUpper", "ArmLower", "Hand"))

    # Steinschwingen: halb geöffnet, Handgelenke hoch, Finger wie Säulen nach aussen unten
    S, E, W = (-0.3, 0.6, 3.75), (-1.25, 1.35, 4.65), (-0.65, 2.1, 6.15)
    tips = [(-1.6, 4.5, 6.3), (-2.4, 4.65, 4.5), (-3.0, 3.85, 2.95), (-2.9, 2.3, 2.2)]
    bat_wing(d, S, E, W, tips, (-1.35, 0.4, 2.4), bone=0.2, th=0.1, sag=0.26, inner_sag=0.18, membrane="gl", membrane2="g",
             bone_role="gd", finger_role="gd", claw="b")
    for sd, s in SIDES:                                        # Glutadern in der Flughaut
        for i in range(3):
            m = vlerp(vlerp(tips[i], tips[i + 1], 0.5), W, 0.26)
            if i == 1:
                continue
            a, b = mirror(vlerp(W, m, 0.3), s), mirror(vlerp(W, m, 0.8), s)
            c = vadd(vlerp(a, b, 0.5), vmul(norm(cross(vsub(b, a), (1, 0, 0.2))), 0.1))
            crack(d, f"wg{sd}{i}", [a, c, b], f"WingTip{sd}", 0.15)
    # glühende Risse an Brust und Schenkeln
    for sd, s in SIDES:
        crack(d, f"rb{sd}", [(0.72, 0.5 * s, 2.95), (0.45, 0.72 * s, 2.75), (0.05, 0.7 * s, 2.7)], "Body", 0.11)
    for i, (p, r) in enumerate((((-0.42, 0.35, 3.75), 25), ((-1.35, -0.35, 2.25), -15))):            # Moosflechten
        d.box(f"mo{i}", (0.55, 0.45, 0.14), p, "bd", rot=rot(yaw(r), pitch(52)))
    # langer Schwanz mit Keilspitze
    T = smooth([(-1.2, 0, 1.6), (-2.1, 0, 0.8), (-3.3, 0, 0.36), (-4.5, 0, 0.42), (-5.3, 0, 1.1)], 6)
    J = ["Tail1", "Tail2", "Tail2", "Tail3", "Tail3", "Tail4"]
    for i, t in enumerate((0, 1, 3, 5)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    tube(d, "ta", T, [(0.86, 0.86), (0.7, 0.68), (0.56, 0.54), (0.44, 0.42), (0.34, 0.32), (0.26, 0.24)], "g", J)
    for i in range(1, 4):
        q = vadd(vlerp(T[i], T[i + 1], 0.3), (0, 0, 0.32 - 0.05 * i))
        blade(d, f"tz{i}", q, vadd(q, (-0.42, 0, 0.45 - 0.05 * i)), 0.42, (0, 1, 0), 0.16, "gdd", J[i])
    v = norm(vsub(T[6], T[5]))
    m = vadd(T[6], vmul(v, 0.45))
    blade(d, "te1", m, vadd(T[6], vmul(v, -0.2)), 0.85, (0, 1, 0), 0.2, "b", "Tail4")
    blade(d, "te2", vadd(m, vmul(v, -0.02)), vadd(T[6], vmul(v, 1.25)), 0.85, (0, 1, 0), 0.2, "b", "Tail4")
    return finish(d, never=("wfi",))

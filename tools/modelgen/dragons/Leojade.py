"""Leojade – Tempel-Insel, Epic, Grösse 6. Wächterdrache aus heller Jade mit wehender Mähne.

Erkennungsmerkmal: langer S-Hals mit nach hinten wehender Jademähne, runde Wolkenschwingen (Flughaut in Bögen nach aussen,
Goldfinger mit Jadelocke am Ende), eine Pranke ruht auf einer kleinen Goldperle, rotes Halsband mit Glocke.
Gelenke: Neck, Neck2, Tail1..4, Wing/WingTip, Ball (Perle), Bell.
"""
from dragons._bausteine import *

PAL = palette(
    (0.56, 0.86, 0.76),            # g   helle Jade
    light=(0.82, 0.96, 0.87),      # gl  Jade fast weiss (Flügel)
    dark=(0.10, 0.52, 0.47),       # gd  dunkle Jade (Mähne)
    darker=(0.05, 0.32, 0.32),     # gdd
    belly=(0.99, 0.94, 0.78),      # b   Elfenbein
    belly_dark=(0.98, 0.74, 0.25), # bd  Gold
    mouth=(0.90, 0.20, 0.22),      # p   Festrot
    mouth_dark=(0.58, 0.10, 0.14),
    eye=(1.0, 0.82, 0.28),
)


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
    d = Dino("Leojade", PAL, "Ceratopsian", 0.88)
    d.joint("Body", "Root", (-0.4, 0, 2.5))
    torso(d, [(-1.75, 0, 2.3), (-0.8, 0, 2.4), (0.45, 0, 2.8), (1.1, 0, 3.45)], [(1.2, 1.2), (0.98, 0.95), (1.6, 1.65), (1.0, 1.1)],
          n=4, role="g", belly="b", keel=0.16)
    for i, (x, z) in enumerate(((0.1, 3.5), (-0.55, 3.05), (-1.15, 2.88), (-1.7, 2.8))):          # Rückenkamm
        blade(d, f"rz{i}", (x, 0, z - 0.1), (x - 0.55, 0, z + 0.45), 0.6, (0, 1, 0), 0.18, "bd" if i % 2 else "gd")

    # langer S-Hals
    N = [(1.05, 0, 3.4), (1.65, 0, 4.1), (1.6, 0, 5.0), (2.05, 0, 5.75)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    for i, w in enumerate((0.98, 0.8, 0.7)):
        j = "Neck" if i == 0 else "Neck2"
        x = norm(vsub(N[i + 1], N[i]))
        z = norm(cross(x, (0, 1, 0)))
        d.beam(f"ne{i}", N[i], N[i + 1], w * 0.94, w, "g", j, up=z, extend=0.3)
        o = vmul(z, -w * 0.5)
        d.beam(f"nu{i}", vadd(vlerp(N[i], N[i + 1], 0.05), o), vadd(vlerp(N[i], N[i + 1], 0.94), o), w * 0.64, 0.12, "b", j, up=z)
        # Mähne: Kranz aus wehenden Klingen, nur oben und seitlich, liegt nach hinten an
        mane(d, f"ma{i}", vadd(vlerp(N[i], N[i + 1], 0.62), vmul(z, 0.05)), x, z, w * 0.42, (1.35, 1.5, 1.5)[i], 4 if i == 1 else 5, 0.62,
             ("gdd", "gd") if i == 1 else ("gd", "gdd"), j, back=1.5, th=0.12, arc=(0, 180))
    k = dhead(d, (2.12, 0, 5.6), pitch(-8), 1.35, parent="Neck2", jaw_open=18, skull=(0.92, 0.86, 0.66), snout=(0.92, 0.6, 0.38),
              bridge=0.7, taper=0.84, nose="bump", brow=16, eye=1.15, upper=2, lower=1, tooth=0.14, fang=1.5, jaw=(0.96, 0.22),
              cheek=False, top="gd", lip="gd", under="b", socket="gdd")
    k.box("st", (0.2, 0.24, 0.24), (0.42, 0, 0.7), "p", r=roll(45))
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.1, s * 0.26, 0.6), (-0.95, s * 0.32, 0.55), 2.1, 0.23, 4, -13, (0, 1, 0), "bd", "b", 0.45)   # lange Hörner
        k.blade(f"ba{sd}", (-0.1, s * 0.4, 0.3), (-1.0, s * 1.0, 0.1), 0.42, (0.3, 0, 1), 0.12, "gd")
    k.blade("kb", (0.9, 0, -0.22), (0.62, 0, -0.72), 0.34, (0, 1, 0), 0.18, "gd", jaw=True)
    # Halsband mit kleiner Glocke
    v = norm(vsub(N[1], N[0]))
    c = vlerp(N[0], N[1], 0.35)
    d.add("hb", "box", (0.22, 1.08, 1.16), c, rot_x_to_dir(v), "p", "Neck")
    d.joint("Bell", "Neck", (1.8, 0, 3.35))
    d.box("gl1", (0.3, 0.32, 0.34), (1.84, 0, 3.12), "bd", "Bell")
    d.box("gl2", (0.4, 0.42, 0.1), (1.84, 0, 2.94), "bd", "Bell")

    # Beine: vorne links ruht die Pranke auf der Perle
    for sd, s in SIDES:
        hind_leg(d, sd, s, (-1.7, 0.6, 2.4), (-1.75, 0.86, 0.15), 0.96, nail="b")
        up = s > 0
        fore_leg(d, sd, s, (0.5, 0.78, 2.75), (0.62, 0.98, 1.8) if up else (0.25, 0.94, 1.55),
                 (1.6, 0.92, 0.98) if up else (0.65, 0.96, 0.14), 0.82, nail="b")
    B = (1.75, 0.92, 0.42)
    d.joint("Ball", "Body", B)
    ball(d, "ku", B, 0.42, "bd", "Ball")

    # Wolkenschwingen: Haut in runden Bögen nach aussen, Goldfinger mit Jadelocke
    W = (0.05, 2.35, 5.4)
    tips = [(-1.6, 4.0, 7.6), (-2.75, 4.7, 6.3), (-3.25, 4.35, 4.7), (-3.0, 3.2, 3.5)]
    bat_wing(d, (0.2, 0.62, 3.45), (-0.65, 1.45, 4.3), W, tips, (-1.3, 0.45, 2.8), bone=0.2, th=0.09, sag=-0.13, inner_sag=0.02,
             membrane="gl", membrane2="g", bone_role="gd", finger_role="bd", claw="b")
    for sd, s in SIDES:
        for i, t in enumerate(tips):
            a, w0 = mirror(t, s), norm(mirror(vsub(t, W), s))
            nr = mirror(norm(cross(vsub(tips[0], W), vsub(tips[2], W))), s)
            gem(d, f"wq{sd}{i}", a, w0, nr, 0.62, 0.2, "gd", f"WingTip{sd}")

    # langer Schwanz mit Flammenquaste
    T = smooth([(-1.9, 0, 2.3), (-3.0, 0, 1.75), (-4.2, 0, 1.4), (-5.3, 0, 1.9), (-5.6, 0, 3.0)], 7)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail3", "Tail4"]
    for i, t in enumerate((0, 2, 4, 6)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    for i in range(7):
        w = 0.92 - 0.095 * i
        x = norm(vsub(T[i + 1], T[i]))
        d.beam(f"ta{i}", T[i], T[i + 1], w, w, "g", J[i], up=(0, 1, 0), extend=0.2)
        if i in (0, 2, 4):
            z = vmul(norm(cross(x, (0, 1, 0))), -1)
            q = vadd(vlerp(T[i], T[i + 1], 0.5), vmul(z, w * 0.42))
            blade(d, f"tz{i}", q, vadd(q, vadd(vmul(z, 0.42), vmul(x, 0.35))), 0.48, (0, 1, 0), 0.15, "bd" if i % 4 else "gd", J[i])
    v = norm(vsub(T[7], T[6]))
    for i, (a, L) in enumerate(((0, 1.6), (34, 1.15), (-34, 1.15))):
        o = rotate_about(v, (0, 1, 0), a)
        blade(d, f"qu{i}", vadd(T[7], vmul(v, -0.15)), vadd(T[7], vmul(o, L)), 0.62, (0, 1, 0), 0.2 - 0.02 * i, "gd" if i else "bd", "Tail4")
    return finish(d, never=("wfi", "wq", "ma"))

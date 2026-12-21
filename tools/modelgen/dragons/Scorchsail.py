"""Scorchsail – Feuer-Insel, Epic, Grösse 6. Hoch aufgerichteter Langhals-Vierbeiner, Segel auf dem Kreuz, Flammenflügel.

Erkennungsmerkmal: halbhohes Rückensegel von Orange nach Gelb mit brennendem Rand, hinter den Flügeln; dieselben Flammen lodern an den
Fingerspitzen der weiten Flügel. Langer S-Hals, weinroter Körper. Gelenke: Sail, Wing/WingTip, Neck, Neck2, Tail1..5.
"""
from dragons._bausteine import *

PAL = palette(
    (0.60, 0.16, 0.36),            # g   Weinrot-Purpur
    light=(1.0, 0.80, 0.28),       # gl  Segel gelb
    dark=(0.38, 0.08, 0.25),       # gd
    darker=(0.20, 0.05, 0.15),     # gdd
    belly=(1.0, 0.84, 0.62),       # b
    belly_dark=(1.0, 0.47, 0.13),  # bd  Segel und Flughaut orange
    mouth=(0.96, 0.46, 0.44),
    eye=(1.0, 0.70, 0.12),         # am  Feuer
)


def kette(d, pre, P, S, J, role="g", bauch=None, zacke=None, zh=0.42, zb=0.46, zd=0.15):
    """Hals- oder Schwanzkette: Quader entlang P, dazu Bauchplatten und eine Rückenzacke je Stück."""
    for i in range(len(P) - 1):
        a, b, (w, h) = P[i], P[i + 1], S[i]
        t = norm(vsub(b, a))
        t = t if t[0] > -0.3 else vmul(t, -1)
        n = norm(cross(t, (0, 1, 0)))
        d.beam(f"{pre}{i}", a, b, w, h, role, J[i], up=n, extend=0.24 * min(w, h))
        if bauch:
            o = vmul(n, -0.5 * h)
            d.beam(f"{pre}u{i}", vadd(vlerp(a, b, 0.06), o), vadd(vlerp(a, b, 0.94), o), w * 0.66, 0.13, bauch, J[i], up=n)
        if zacke:
            m = vadd(vlerp(a, b, 0.5), vmul(n, 0.42 * h))
            blade(d, f"{pre}z{i}", m, vadd(m, vadd(vmul(n, zh + 0.08 * h), vmul(t, -0.8 * zh))), zb, cross(n, t), zd, zacke, J[i])


def schwanz(d, T, S, role="g", zacke="gdd", zh=0.42, zb=0.46, bauch=None):
    J = [f"Tail{i + 1}" for i in range(len(S))]
    for i, j in enumerate(J):
        d.joint(j, "Body" if i == 0 else J[i - 1], T[i])
    kette(d, "ta", T, S, J, role, bauch, zacke, zh, zb)
    return J[-1]


def build():
    d = Dino("Scorchsail", PAL, "Sauropod", 0.73)
    d.joint("Body", "Root", (-0.4, 0, 2.7))
    torso(d, [(-2.2, 0, 2.45), (-1.0, 0, 2.55), (0.45, 0, 2.85), (1.4, 0, 3.55)], [(1.2, 1.2), (1.1, 1.1), (1.65, 1.75), (0.95, 1.05)],
          belly="b")
    # Segel auf Rücken und Kreuz
    d.joint("Sail", "Body", (-1.4, 0, 3.0))
    B = [(-0.6, 0, 3.2), (-1.35, 0, 3.0), (-2.15, 0, 2.9), (-3.0, 0, 2.5)]
    H = [(-0.9, 0, 3.8), (-1.75, 0, 4.95), (-2.95, 0, 4.9), (-3.85, 0, 3.6)]
    for i in range(3):
        a, b, c, e = B[i], B[i + 1], H[i], H[i + 1]
        m0, m1 = vlerp(a, c, 0.3), vlerp(b, e, 0.3)
        plate(d, f"su{i}", vlerp(a, c, 0.25), vlerp(b, e, 0.25), 0.62, 0.14, (0, 1, 0), "bd", "Sail")
        tri(d, f"sw{i}", m0, m1, c, 0.12, "gl", "Sail"), tri(d, f"sx{i}", m1, c, e, 0.12, "gl", "Sail")
        d.beam(f"sr{i}", c, e, 0.18, 0.18, "am", "Sail", extend=0.08)
        v = norm(vsub(e, c))
        n = (v[2], 0, -v[0])
        n = n if n[2] > 0 else vmul(n, -1)
        m = vlerp(c, e, 0.45)
        blade(d, f"sf{i}", m, vadd(m, vadd(vmul(n, 0.7), (-0.42, 0, 0.1))), vlen(vsub(e, c)) * 0.5, (0, 1, 0), 0.16, "am", "Sail")
    for i in range(4):
        d.beam(f"st{i}", vadd(B[i], (0, 0, -0.2)), H[i], 0.18, 0.18, "gd", "Sail")
    # weite, hohe Flügel vor dem Segel
    S_, E_, W_ = (0.6, 0.8, 3.65), (0.1, 2.0, 4.9), (0.95, 3.5, 6.2)
    tips = [(0.55, 6.6, 8.3), (-0.75, 7.3, 6.8), (-1.5, 6.6, 5.0), (-1.55, 4.6, 3.6)]
    bat_wing(d, S_, E_, W_, tips, (-0.55, 0.65, 2.95), bone=0.21, th=0.08, sag=0.2, inner_sag=0.2, membrane="bd", membrane2="bd", bone_role="g",
             finger_role="gd", claw="b")
    for sd, s in SIDES:                                                        # Flammen an den Fingerspitzen
        for i, t in enumerate(tips):
            v = norm(vsub(t, W_))
            n = norm(cross(norm(vsub(tips[0], W_)), norm(vsub(tips[2], W_))))
            e = vadd(t, vmul(norm(vadd(v, (0, 0, 0.25))), 1.05))
            blade(d, f"ff{sd}{i}", mirror(vadd(t, vmul(v, -0.25)), s), mirror(e, s), 0.5, mirror(n, s), 0.15, "am", f"WingTip{sd}")
    # langer S-Hals
    N = smooth([(1.3, 0, 3.4), (2.0, 0, 4.2), (2.15, 0, 5.2), (2.55, 0, 6.05), (3.3, 0, 6.4)], 4)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    kette(d, "ne", N, [(0.98, 1.04), (0.82, 0.86), (0.7, 0.72), (0.62, 0.64)], ["Neck", "Neck", "Neck2", "Neck2"], "g", "b", "bd", 0.44, 0.5)
    k = dhead(d, (3.45, 0, 6.18), pitch(-8), 1.25, parent="Neck2", jaw_open=17, skull=(0.9, 0.8, 0.6), snout=(1.15, 0.5, 0.33),
              bridge=0.55, taper=0.78, nose="bump", brow=18, eye=1.1, eye_x=0.3, eye_z=0.58, upper=4, lower=2, tooth=0.13, cheek=False, top="gd")
    k.horn("nh", (k.a["xe"] - 0.3, 0, 0.36), (-0.35, 0, 1), 0.5, 0.18, 1, 0, (0, -1, 0), "gdd", "b")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.26, 0.52), (-0.7, s * 0.4, 0.75), 1.45, 0.22, 3, -22, (0, -1, 0), "gdd", "b", 0.55)
        for i, (z, y, L) in enumerate(((0.3, 0.8, 0.95),)):                      # Flammenkragen
            k.blade(f"oh{sd}{i}", (-0.12, s * 0.36, z), (-0.2 - L * 0.75, s * y, z + 0.12 - 0.3 * i), 0.32, (0.3, 0, 1), 0.1, "gl")
        drake_leg(d, sd, s, (-1.85, 0.62, 2.5), (-1.7, 0.82, 1.15), (-1.85 - 0.3 * s, 0.84, -0.4), 0.84, bend=0.85, dark="gd", nail="b", claw=0.28)
        drake_leg(d, sd, s, (0.75, 0.74, 2.6), (0.75, 0.88, 1.1), (0.95 + 0.35 * s, 0.9, -0.4), 0.8, names=("FrontUpper", "FrontLower", "FrontFoot"),
                  pre="v", front=True, dark="gd", nail="b", claw=0.28)
    # Schwanz mit Flammenspitze
    T = smooth([(-2.2, 0, 2.4), (-3.5, 0, 1.7), (-4.9, 0.2, 1.2), (-6.3, 0.6, 1.4), (-7.2, 0.9, 2.2)], 5)
    j = schwanz(d, T, [(0.94, 0.92), (0.74, 0.72), (0.56, 0.54), (0.42, 0.4), (0.3, 0.3)], "g", "bd", 0.38, 0.46)
    v = norm(vsub(T[5], T[4]))
    for i, (a, L, r) in enumerate(((0, 1.25, "am"), (34, 0.9, "bd"), (-34, 0.9, "gl"))):
        blade(d, f"fl{i}", vadd(T[5], vmul(v, -0.1)), vadd(T[5], vmul(rotate_about(v, (0, 1, 0), a), L)), 0.46, (0, 1, 0), 0.18 - 0.03 * i, r, j)
    return finish(d, never=("s", "ff"))

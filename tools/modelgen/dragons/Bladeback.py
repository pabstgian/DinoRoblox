"""Bladeback – Feuer-Insel, Epic, Grösse 5. Drache mit gewölbtem Klingenrücken und Flügeln aus Stahlklingen.

Erkennungsmerkmal: Katzenbuckel mit fünf dunklen Sägezähnen (glühende Schneide), hohe Flügel, deren Fingerknochen helle Stahlklingen
sind. S-Hals, Stirnklinge, hochgebogener Schwanz mit Sichel. Gelenke: Neck2, Wing/WingTip, Tail1..5.
"""
from dragons._bausteine import *

PAL = palette(
    (0.50, 0.33, 0.31),            # g   warmes Basaltgrau
    light=(0.90, 0.90, 0.95),      # gl  Stahlklinge
    dark=(0.24, 0.18, 0.21),       # gd  Obsidian
    darker=(0.15, 0.12, 0.15),     # gdd
    belly=(0.88, 0.70, 0.54),      # b
    belly_dark=(0.86, 0.22, 0.17), # bd  Glutrot (Flughaut)
    mouth=(0.95, 0.42, 0.26), mouth_dark=(0.50, 0.12, 0.08),
    eye=(1.0, 0.52, 0.08),         # am  Glutorange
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
    d = Dino("Bladeback", PAL, "Armored", 0.66)
    d.joint("Body", "Root", (-0.1, 0, 2.4))
    B = [(-1.65, 0, 1.9), (-0.75, 0, 2.55), (0.4, 0, 2.7), (1.35, 0, 2.3)]
    torso(d, B, [(1.1, 1.1), (1.05, 1.05), (1.5, 1.55), (0.95, 1.05)], n=6, belly="b")
    # Sägezähne: dunkel, halb so gross wie früher, glühende Schneide vorne
    for i, (x, z, a, L) in enumerate(((0.95, 3.12, 66, 0.85), (0.3, 3.36, 84, 1.2), (-0.45, 3.26, 104, 1.3), (-1.15, 2.86, 122, 1.1), (-1.72, 2.42, 140, 0.85))):
        o = (math.cos(math.radians(a)), 0, math.sin(math.radians(a)))
        f = (o[2], 0, -o[0])
        b = (x, 0, z - 0.1)
        tip = vadd(b, vadd(vmul(o, L), vmul(f, -0.45 * L)))
        p1, p2 = vadd(b, vmul(f, 0.5)), vadd(b, vmul(f, -0.5))
        tri(d, f"kl{i}", p2, p1, tip, 0.26, "gdd")
        plate(d, f"ks{i}", vlerp(p1, tip, 0.25), vadd(tip, vmul(o, 0.05)), 0.12, 0.14, (0, 1, 0), "am")
    N = smooth([(1.25, 0, 2.3), (2.0, 0, 2.65), (2.3, 0, 3.5), (2.95, 0, 4.1)], 4)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    kette(d, "ne", N, [(0.92, 0.98), (0.78, 0.82), (0.68, 0.72), (0.62, 0.64)], ["Neck", "Neck", "Neck2", "Neck2"], "g", "b", "gd", 0.4, 0.44)
    k = dhead(d, (3.1, 0, 3.92), pitch(-10), 1.15, parent="Neck2", jaw_open=16, skull=(0.9, 0.84, 0.62), snout=(1.05, 0.54, 0.34),
              bridge=0.75, taper=0.78, brow=22, eye=1.15, eye_x=0.3, upper=4, lower=3, fang=1.4, top="gd", lip="gd", under="b", cheek=False)
    k.blade("sk", (0.1, 0, 0.56), (-0.6, 0, 1.12), 0.62, (0, 1, 0), 0.16, "gl")                      # Stirnklinge
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.3, 0.52), (-0.9, s * 0.45, 0.1), 1.3, 0.22, 3, 20, (0, -1, 0), "gdd", "gl", 0.55)
        k.blade(f"wa{sd}", (-0.05, s * 0.4, 0.15), (-0.75, s * 0.8, -0.15), 0.36, (0.2, 0, 1), 0.12, "gl")
        drake_leg(d, sd, s, (-1.35, 0.58, 1.95), (-1.2, 0.76, 0.95), (-1.3 + 0.3 * s, 0.8, -0.35), 0.8, bend=0.85, dark="gd", nail="gl", claw=0.3, scale="gd")
        drake_leg(d, sd, s, (0.7, 0.66, 2.2), (0.75, 0.82, 0.95), (0.95 - 0.35 * s, 0.84, -0.35), 0.74, names=("FrontUpper", "FrontLower", "FrontFoot"),
                  pre="v", front=True, dark="gd", nail="gl", claw=0.3)
    # Klingenflügel: gleichmässig gefächert, Haut bis zum Rumpf, Stahl ragt über den Rand
    S_, E_, W_ = (0.55, 0.7, 3.05), (-0.15, 1.6, 4.1), (0.55, 2.6, 5.2)
    tips = [(0.15, 4.5, 7.0), (-1.05, 5.2, 6.1), (-1.9, 5.0, 4.8), (-2.2, 3.9, 3.6)]
    bat_wing(d, S_, E_, W_, tips, (-0.85, 0.55, 2.7), bone=0.19, th=0.07, sag=0.16, inner_sag=0.16, membrane="bd", membrane2="bd", bone_role="gd",
             finger_role="gdd", claw="gl")
    for sd, s in SIDES:
        W = mirror(W_, s)
        nr = norm(cross(vsub(mirror(tips[0], s), W), vsub(mirror(tips[3], s), W)))
        for i, t in enumerate(tips):
            v = vsub(mirror(t, s), W)
            blade(d, f"fb{sd}{i}", vadd(W, vmul(v, 0.06)), vadd(W, vmul(v, 1.3)), 0.4, nr, 0.2, "gl", f"WingTip{sd}")
    T = smooth([(-1.65, 0, 1.85), (-2.7, 0, 1.2), (-3.9, 0, 1.05), (-4.9, 0, 1.7), (-5.2, 0, 2.7)], 5)
    j = schwanz(d, T, [(0.84, 0.82), (0.66, 0.64), (0.5, 0.48), (0.36, 0.36), (0.26, 0.26)], "g", "gd", 0.36, 0.44)
    e, v = T[5], norm(vsub(T[5], T[4]))                                          # Sichel: Blatt, dann gebogene Spitze
    w = norm(rotate_about(v, (0, 1, 0), 52))
    m = vadd(e, vmul(v, 0.75))
    plate(d, "tb", vadd(e, vmul(v, -0.1)), vadd(m, vmul(v, 0.12)), 0.46, 0.17, (0, 1, 0), "gl", j)
    blade(d, "tc", m, vadd(m, vmul(w, 1.35)), 0.5, (0, 1, 0), 0.17, "gl", j)
    n = norm(cross(v, (0, 1, 0)))
    n = n if n[0] < 0 else vmul(n, -1)
    plate(d, "td", vadd(e, vmul(n, 0.22)), vadd(m, vadd(vmul(n, 0.22), vmul(v, 0.16))), 0.12, 0.21, (0, 1, 0), "am", j)
    return finish(d, never=("fb", "fc", "kl", "ks", "t"))

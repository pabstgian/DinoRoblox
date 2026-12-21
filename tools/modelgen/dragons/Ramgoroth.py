"""Ramgoroth – Feuer-Insel, Legendary, Grösse 8. Schreitender Drachenkoloss mit Widderhörnern und riesigen Lavaflügeln.

Erkennungsmerkmal: zwei Hornschnecken mit glühenden Vulkanrissen seitlich am Schädel. Gewaltige Brust, hoher Bogenhals mit
Feuermähne, gesenkte Rammstirn, weit gespannte zerrissene Flügel, langer Schwanz mit Felshammer.
Gelenke zusätzlich: Neck2, WingL/R, WingTipL/R, Tail1..5.
"""
from dragons._bausteine import *

PAL = palette(
    (0.50, 0.42, 0.47),            # g   Basaltgrau
    light=(0.95, 0.38, 0.12),      # gl  Feuermähne, Flughaut
    dark=(0.33, 0.27, 0.33),       # gd  dunkler Basalt
    darker=(0.19, 0.15, 0.20),     # gdd
    belly=(0.98, 0.82, 0.56),      # b   Horn hell, Bauchplatten
    belly_dark=(0.80, 0.52, 0.28), # bd  Horn dunkel
    mouth=(0.98, 0.46, 0.30),
    eye=(1.0, 0.66, 0.10),         # am  Lava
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
    d = Dino("Ramgoroth", PAL, "Ceratopsian", 0.8)
    d.joint("Body", "Root", (-0.4, 0, 2.7))
    torso(d, [(-2.1, 0, 2.35), (-1.0, 0, 2.5), (0.45, 0, 2.95), (1.5, 0, 3.6)], [(1.4, 1.35), (1.3, 1.25), (2.15, 2.1), (1.25, 1.3)],
          belly="b", belly2="bd", shoulder="gd")
    for i, (x, z, s) in enumerate(((0.05, 3.9, 0.95), (-0.85, 3.3, 0.85), (-1.75, 2.98, 0.72))):       # Felszacken
        d.box(f"lp{i}", (s * 0.8, s * 0.6, 0.18), (x, 0, z - 0.1), "am", rot=pitch(18))
        blade(d, f"zk{i}", (x + 0.1, 0, z - 0.12), (x - s * 0.7, 0, z + s * 0.72), s * 0.85, (0, 1, 0), 0.3, "gdd")
    # Bogenhals mit Feuermähne
    N = smooth([(1.35, 0, 3.45), (2.05, 0, 4.6), (3.05, 0, 5.4), (4.05, 0, 5.35)], 4)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    J = ["Neck", "Neck", "Neck2", "Neck2"]
    kette(d, "ne", N, [(1.3, 1.35), (1.12, 1.15), (0.98, 1.0), (0.9, 0.92)], J, "g", "b")
    for i in range(4):
        t = norm(vsub(N[i + 1], N[i]))
        n = norm(cross(t, (0, 1, 0)))
        for q, (y, L) in enumerate(((0, 1.15), (0.34, 0.85), (-0.34, 0.85))[:3 if i else 1]):
            p = vadd(vlerp(N[i], N[i + 1], 0.55), vadd(vmul(n, 0.42 - 0.04 * i), (0, y, 0)))
            v = norm(vadd(vmul(n, 0.8), vadd(vmul(t, -0.85), (0, y * 1.1, 0))))
            blade(d, f"ma{i}{q}", p, vadd(p, vmul(v, L)), 0.5, cross(n, t), 0.18, "am" if q == 0 else "gl", J[i])
    k = dhead(d, (4.25, 0, 4.95), pitch(-16), 1.5, parent="Neck2", jaw_open=15, skull=(0.95, 0.9, 0.68), snout=(1.1, 0.6, 0.4),
              bridge=0.72, taper=0.84, brow=24, eye=1.05, eye_x=0.36, upper=4, lower=2, tooth=0.15, fang=1.3, jaw=(0.95, 0.22), top="gdd",
              lip="bd", under="b", cheek=False)
    k.blade("nh", (1.4, 0, 0.42), (1.3, 0, 0.86), 0.36, (0, 1, 0), 0.2, "b")      # Nasenhorn
    k.blade("bt", (0.85, 0, -0.24), (0.45, 0, -0.78), 0.44, (0, 1, 0), 0.16, "gl", jaw=True)
    # Hornschnecken: wachsen aus der Stirnseite, drehen sich neben dem Schädel nach vorne
    C = k.p((-0.42, 0, 0.3))
    n = 10
    for sd, s in SIDES:
        P = []
        for i in range(n + 1):
            t = i / n
            a = math.radians(46 + 407 * t)
            r = 1.08 * (1 - 0.62 * t)
            P.append((C[0] + r * math.cos(a), s * (0.52 + 0.72 * t), C[2] + r * math.sin(a)))
        P[0] = k.p((0.12, s * 0.27, 0.5))                       # Wurzel steckt in der Stirn
        P[1] = k.p((-0.16, s * 0.44, 0.93))
        for i in range(n):
            t = i / n
            w = 0.58 * (1 - 0.58 * t)
            a, b = P[i], P[i + 1]
            m = vlerp(a, b, 0.5)
            o = norm(vsub(m, (C[0], m[1], C[2])))
            d.beam(f"ho{sd}{i}", a, b, w, w, "b" if i % 2 == 0 else "bd", "Head", up=o, extend=w * 0.34)
            if 0 < i < 6:                                       # Riss aussen
                off = vmul((0, s, 0), w * 0.5)
                e = 0.13 * w * (1 if i % 2 else -1)
                d.beam(f"hx{sd}{i}", vadd(vadd(a, off), vmul(o, e)), vadd(vadd(b, off), vmul(o, -e)), 0.08, 0.12 * w + 0.05,
                       "am", "Head", up=o, extend=0.05)
        v = norm(vsub(P[n], P[n - 1]))
        d.spike(f"hs{sd}", 0.22, 0.42, vadd(P[n], vmul(v, -0.05)), v, "gdd", "Head")
        # schreitende Beine
        drake_leg(d, sd, s, (-1.75, 0.72, 2.3), (-1.65, 0.94, 1.15), (-1.8 + 0.55 * s, 1.0, -0.4), 1.0, bend=0.85, dark="gdd", nail="b", claw=0.28, scale="gd")
        drake_leg(d, sd, s, (0.75, 0.98, 2.6), (0.8 - 0.2 * s, 1.16, 1.2), (1.0 - 0.6 * s, 1.18, -0.4), 0.95, names=("FrontUpper", "FrontLower", "FrontFoot"),
                  pre="v", front=True, dark="gdd", nail="b", claw=0.28)
    # riesige Flügel: Felsknochen, zerrissene Lavahaut
    bat_wing(d, (0.45, 0.95, 3.8), (-0.45, 2.1, 5.6), (0.2, 3.7, 7.5), [(-0.7, 7.5, 7.7), (-2.2, 7.9, 5.7), (-3.1, 6.6, 4.0), (-3.0, 4.2, 3.0)],
             (-1.4, 0.75, 2.95), bone=0.29, sag=0.34, inner_sag=0.3, membrane="gl", membrane2="gl", bone_role="gd", finger_role="gdd",
             claw="b", th=0.08)
    # langer Schwanz mit Felshammer
    T = smooth([(-2.05, 0, 2.3), (-3.3, 0, 1.75), (-4.7, 0.3, 1.25), (-6.1, 0.9, 1.35), (-7.1, 1.4, 2.2)], 5)
    j = schwanz(d, T, [(1.12, 1.1), (0.9, 0.88), (0.7, 0.68), (0.52, 0.5), (0.4, 0.4)], "g", "gdd", 0.5, 0.6)
    v = norm(vsub(T[5], T[4]))
    e = vadd(T[5], vmul(v, 0.25))
    R1 = rot_x_to_dir(v)
    d.box("tk", (0.8, 0.74, 0.74), e, "gdd", j, rot=mmul(R1, roll(45)))
    d.box("tl", (0.3, 0.86, 0.86), e, "am", j, rot=mmul(R1, roll(45)))
    for i, q in enumerate(((0, 0, 1), (0, 1, 0), (0, -1, 0), (0, 0, -1))):
        o = mvec(R1, q)
        d.spike(f"tn{i}", 0.34, 0.6, vadd(e, vmul(o, 0.42)), vadd(o, vmul(v, 0.35)), "b", j)
    blade(d, "to", vadd(e, vmul(v, 0.3)), vadd(e, vmul(v, 1.05)), 0.5, (0, 1, 0), 0.24, "b", j)
    return finish(d, never=("ho", "ma"))

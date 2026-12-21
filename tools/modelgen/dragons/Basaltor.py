"""Basaltor – Feuer-Insel, Epic, Grösse 6. Breiter Drache, der geduckt lauert, Schultern tief, Ellbogen aussen.

Erkennungsmerkmal: drei sechseckige Basaltsäulen mit glühenden Köpfen hintereinander auf Rücken und Kreuz, kräftiger Unterkiefer mit
zwei Hauern. Kantige Plattenflügel mit hoch gezogenen Handgelenken, seitlich geschwungener Schwanz mit Basaltspitzen.
Gelenke: Neck, Neck2, Tail1..5, Col (Säulen), Wing/WingTip.
"""
from dragons._bausteine import *

PAL = palette(
    (0.42, 0.53, 0.66),            # g   Stahlblau-Grau
    light=(0.66, 0.76, 0.86),      # gl  helle Steinkante
    dark=(0.25, 0.30, 0.40),       # gd  Basalt
    darker=(0.14, 0.16, 0.22),     # gdd
    belly=(1.0, 0.72, 0.36),       # b   warmes Ocker
    belly_dark=(0.96, 0.46, 0.14), # bd  Glut-Orange (Flughaut)
    mouth=(0.95, 0.40, 0.30),
    eye=(1.0, 0.66, 0.12),         # am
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


def column(d, name, base, v, r, L, j):
    """Sechseckige Säule (3 gedrehte Quader), heller Kragen, glühender Kopf."""
    R0 = rot_to_dir(v)
    u = norm(v)
    w = 2 * r * math.tan(math.radians(30))
    for i in range(3):
        d.add(f"{name}s{i}", "box", (2 * r, w, L), vadd(base, vmul(u, L / 2)), mmul(R0, yaw(60 * i)), "gd", j)
        d.add(f"{name}k{i}", "box", (2 * r * 1.12, w * 1.12, 0.14), vadd(base, vmul(u, L - 0.12)), mmul(R0, yaw(60 * i)), "gl", j)
    d.add(f"{name}g", "box", (r * 1.35, r * 1.35, 0.12), vadd(base, vmul(u, L + 0.03)), R0, "am", j)


def build():
    d = Dino("Basaltor", PAL, "Ceratopsian", 0.88)
    d.joint("Body", "Root", (-0.4, 0, 1.8))
    torso(d, [(-2.1, 0, 1.95), (-1.0, 0, 1.75), (0.45, 0, 1.8), (1.45, 0, 2.25)], [(1.25, 1.1), (1.2, 1.0), (2.1, 1.55), (1.25, 1.1)],
          belly="b", belly2="bd", shoulder="gd")
    d.joint("Col", "Body", (-0.9, 0, 2.2))                                     # Säulen: Rückenmitte bis Kreuz
    for i, (x, z, r, L) in enumerate(((-0.65, 2.0, 0.37, 1.8), (-1.5, 1.95, 0.32, 1.5), (-2.25, 1.95, 0.27, 1.2))):
        column(d, f"c{i}", (x, 0, z), (-0.38, 0, 1), r, L, "Col")
    for sd, s in SIDES:
        for i, (a, b) in enumerate((((-0.35, 0.78, 1.95), (-0.95, 0.66, 1.6)), ((-1.2, 0.64, 1.95), (-1.7, 0.66, 1.65)))):
            d.beam(f"ri{sd}{i}", mirror(a, s), mirror(b, s), 0.12, 0.12, "am")
        # tief gestellte Beine, Ellbogen weit aussen
        drake_leg(d, sd, s, (0.65, 0.95, 1.95), (0.45, 1.75, 1.5), (1.25 + 0.3 * s, 1.75, -0.1), 0.84, names=("FrontUpper", "FrontLower", "FrontFoot"),
                  pre="v", front=True, claw=0.28, dark="gd")
        drake_leg(d, sd, s, (-1.75, 0.66, 1.9), (-1.5, 1.2, 1.15), (-1.8 + 0.25 * s, 1.3, -0.1), 0.8, bend=0.85, claw=0.28, dark="gd", scale="gl")
    # Plattenflügel: gerade Kanten, dicke Knochen, Handgelenke hoch
    bat_wing(d, (0.55, 0.85, 2.45), (-0.25, 1.95, 3.6), (0.65, 3.2, 4.9), [(-0.1, 5.6, 6.7), (-1.5, 6.2, 5.3), (-2.0, 5.4, 4.2), (-1.45, 3.6, 3.5)],
             (-0.35, 0.8, 2.3), bone=0.25, th=0.12, sag=0.05, inner_sag=0.05, membrane="gl", membrane2="gl", bone_role="gd", finger_role="am", claw="gl")
    T = smooth([(-2.1, 0, 1.9), (-3.2, 0.1, 1.35), (-4.5, 0.55, 0.8), (-5.7, 1.35, 0.75), (-6.4, 2.1, 1.25)], 5)
    j = schwanz(d, T, [(1.02, 0.94), (0.82, 0.76), (0.64, 0.6), (0.48, 0.46), (0.36, 0.36)], "g", "gdd", 0.4, 0.52)
    v = norm(vsub(T[5], T[4]))
    for i, (o, L) in enumerate((((0, 0, 0), 1.15), ((0.35, 0.3, 0.45), 0.8), ((-0.35, -0.3, 0.2), 0.7))):       # Basaltspitzen
        crystal(d, f"kc{i}", vadd(T[5], vmul(v, -0.1)), vadd(v, o), L, 0.3 - 0.03 * i, "gd", j, "am" if i == 0 else "gl")
    # Hals schräg nach oben, Kopf nach vorne gestreckt
    N = smooth([(1.35, 0, 2.2), (2.1, 0, 2.85), (3.0, 0, 3.1)], 3)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    kette(d, "ne", N, [(1.2, 1.05), (1.05, 0.94), (0.95, 0.86)], ["Neck", "Neck2", "Neck2"], "g", "b", "gdd", 0.4, 0.52, 0.24)
    k = dhead(d, (3.15, 0, 2.85), pitch(-4), 1.5, parent="Neck2", jaw_open=15, skull=(0.9, 0.94, 0.62), snout=(0.86, 0.62, 0.38), bridge=0.75,
              taper=0.88, nose="bump", brow=22, eye=1.05, eye_z=0.6, eye_x=0.28, upper=4, lower=0, tooth=0.14, fang=0.0, jaw=(1.04, 0.26), cheek=False, top="gd")
    Lj = (0.55 + 0.86) * 1.04
    k.box("sl", (0.26, 0.66, 0.26), (Lj - 0.08, 0, -0.17), "gl", jaw=True, r=pitch(12))             # Kinnschild
    k.blade("sb", (Lj - 0.3, 0, -0.28), (Lj - 0.75, 0, -0.6), 0.45, (0, 1, 0), 0.4, "gd", jaw=True)
    for sd, s in SIDES:
        horn(d, f"ha{sd}", k.p((Lj - 0.12, s * 0.29, 0.0), True), (0.12, 0.2 * s, 1), 0.55, 0.16, 1, 0, (0, 1, 0), "w", "w", "Jaw", 0.7)
        k.horn(f"ho{sd}", (-0.1, s * 0.36, 0.5), (-0.8, s * 0.65, 0.35), 1.2, 0.3, 3, 20, (0, -1, 0), "gdd", "gl", 0.55)
        k.horn(f"hq{sd}", (-0.15, s * 0.42, 0.12), (-0.8, s * 0.7, -0.05), 0.6, 0.22, 1, 0, (0, 1, 0), "gdd", "gl", 0.6)
    return finish(d, never=("c0", "c1", "c2"))

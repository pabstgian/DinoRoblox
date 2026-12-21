"""Spiralhorn – Feuer-Insel, Epic, Grösse 5. Schlanker Jagddrache im Absprung mit zwei Bohrhörnern.

Erkennungsmerkmal: zwei gedrehte, glühende Bohrer, die nach vorne oben zeigen. Tiefe Brust, sehr schmale Taille, Vorderbeine greifen in
die Luft, lange Schwingen mit drei Fingern, Schwanz endet im dritten Bohrer. Gelenke zusätzlich: DrillL/DrillR und DrillTail
(drehen um die eigene Achse), WingL/R, WingTipL/R, Neck2, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.86, 0.20, 0.14),            # g   Karminrot
    light=(1.0, 0.56, 0.16),       # gl  Orange
    dark=(0.58, 0.10, 0.12),       # gd  Dunkelrot
    darker=(0.17, 0.13, 0.17),     # gdd Kohle
    belly=(1.0, 0.88, 0.70),       # b   Creme
    belly_dark=(0.42, 0.32, 0.36), # bd  Bohrstahl
    mouth=(0.95, 0.45, 0.42),
    eye=(1.0, 0.80, 0.20),         # am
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


def drill(d, name, a, v, L, w, j, n=10):
    """Bohrhorn: gedrehte, dünner werdende Scheiben, dazwischen glühende Gänge."""
    v = norm(v)
    R0 = rot_to_dir(v)
    for i in range(n):
        t = i / n
        q = w * (1 - 0.78 * t)
        c = vadd(a, vmul(v, L * (t + 0.5 / n)))
        d.box(f"{name}{i}", (q, q, L / n * 1.02), c, "am" if i % 2 else "bd", j, rot=mmul(R0, yaw(24 * i)))
        if i % 2 == 0:
            d.box(f"{name}k{i}", (q * 1.42, q * 0.5, L / n * 0.72), c, "gl", j, rot=mmul(R0, yaw(24 * i + 20)))
    d.add(f"{name}t", "pyramid", (w * 0.22, w * 0.22, L * 0.14), vadd(a, vmul(v, L * 1.06)), R0, "am", j)


def build():
    d = Dino("Spiralhorn", PAL, "Sauropod", 0.67)
    d.joint("Body", "Root", (-0.2, 0, 2.5))
    torso(d, [(-1.6, 0, 2.05), (-0.65, 0, 2.4), (0.5, 0, 2.7), (1.3, 0, 3.35)], [(0.98, 1.0), (0.74, 0.76), (1.25, 1.55), (0.72, 0.82)], belly="b", shoulder="gd")
    for i, (x, z, h) in enumerate(((0.0, 3.2, 0.5), (-0.65, 2.78, 0.46), (-1.3, 2.62, 0.42))):
        blade(d, f"rz{i}", (x, 0, z - 0.1), (x - 0.5, 0, z + h * 0.7), 0.46, (0, 1, 0), 0.15, "gl" if i % 2 else "gdd")
    N = smooth([(1.2, 0, 3.2), (1.8, 0, 3.95), (2.0, 0, 4.75), (2.6, 0, 5.3)], 4)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    kette(d, "ne", N, [(0.74, 0.82), (0.62, 0.66), (0.54, 0.58), (0.5, 0.52)], ["Neck", "Neck", "Neck2", "Neck2"], "g", "b", "gl", 0.36, 0.38, 0.13)
    k = dhead(d, (2.75, 0, 5.15), pitch(-10), 1.05, parent="Neck2", jaw_open=15, skull=(0.88, 0.74, 0.6), snout=(1.1, 0.46, 0.32),
              bridge=0.7, taper=0.74, nose="bump", brow=18, eye=1.15, eye_x=0.28, upper=4, lower=2, tooth=0.12,
              jaw=(0.94, 0.17), lip="gd", top="gdd", cheek=False)
    for sd, s in SIDES:
        a = k.p((-0.02, s * 0.2, 0.55))
        v = norm((0.72, s * 0.34, 0.85))
        d.beam(f"hb{sd}", a, vadd(a, vmul(v, 0.3)), 0.4, 0.4, "gdd", "Head", extend=0.1)
        a = vadd(a, vmul(v, 0.28))
        d.joint(f"Drill{sd}", "Head", a)
        drill(d, f"dr{sd}", a, v, 2.2, 0.42, f"Drill{sd}", 9)
        k.blade(f"oh{sd}", (-0.2, s * 0.32, 0.36), (-0.85, s * 0.8, 0.35), 0.36, (0.4, 0, 1), 0.08, "gl")
        k.blade(f"oj{sd}", (-0.2, s * 0.32, 0.12), (-0.7, s * 0.7, 0.0), 0.28, (0.4, 0, 1), 0.08, "gdd")
        # Absprung: hinten abdrücken, vorne greifen
        drake_leg(d, sd, s, (-1.3, 0.5, 2.1), (-1.2 - 0.15 * s, 0.7, 1.15), (-1.95 - 0.3 * s, 0.74, -0.25), 0.72, bend=0.85, dark="gdd", claw=0.3, scale="gd")
        drake_leg(d, sd, s, (0.65, 0.56, 2.55), (1.0, 0.72, 1.75), (1.85, 0.72, 1.2 + 0.3 * s), 0.58, names=("FrontUpper", "FrontLower", "FrontFoot"),
                  pre="v", front=True, dark="gdd", claw=0.32)
    # lange schmale Schwingen mit drei Fingern
    bat_wing(d, (0.45, 0.5, 3.15), (-0.1, 1.55, 4.2), (0.45, 2.75, 5.2), [(-1.9, 5.7, 7.4), (-2.6, 5.4, 5.5), (-2.6, 3.8, 3.9)], (-0.8, 0.36, 2.6),
             bone=0.16, th=0.07, sag=0.24, inner_sag=0.25, membrane="gl", membrane2="gl", bone_role="g", finger_role="gdd", claw="w")
    T = smooth([(-1.6, 0, 2.0), (-2.7, 0, 1.5), (-3.9, 0.1, 1.5), (-4.9, 0.25, 2.2)], 4)
    schwanz(d, T, [(0.68, 0.68), (0.52, 0.52), (0.38, 0.38), (0.28, 0.28)], "g", "gdd", 0.34, 0.4)
    d.joint("DrillTail", "Tail4", T[4])
    drill(d, "dt", vadd(T[4], (0.05, 0, -0.03)), vsub(T[4], T[3]), 1.25, 0.38, "DrillTail", 6)
    return finish(d, never=("dr", "hb", "dt"))

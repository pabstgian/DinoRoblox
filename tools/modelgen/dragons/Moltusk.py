"""Moltusk – Feuer-Insel, Rare, Grösse 5. Drache mit hohen Schultern, abfallendem Rücken und zwei grossen Hauern.

Erkennungsmerkmal: zwei schlichte, nach vorne oben geschwungene Elfenbein-Hauer aus dem Oberkiefer, nur die Spitzen glühen.
Breite Segelflügel fast waagrecht ausgebreitet, Terrakotta mit glühend oranger Haut. Gelenke: Neck2, Tail1..5, Wing/WingTip.
"""
from dragons._bausteine import *

PAL = palette(
    (0.93, 0.43, 0.27),            # g   Terrakotta
    light=(1.0, 0.60, 0.16),       # gl  glühendes Orange (Schuppen, Flughaut)
    dark=(0.62, 0.21, 0.14),       # gd  Rostrot
    darker=(0.34, 0.12, 0.12),     # gdd
    belly=(1.0, 0.94, 0.78),       # b   Creme, Elfenbein
    belly_dark=(0.98, 0.82, 0.58), # bd  Bauchplatten
    mouth=(0.92, 0.42, 0.40),
    eye=(1.0, 0.66, 0.08),         # am  Lava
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
    d = Dino("Moltusk", PAL, "Ceratopsian", 0.7)
    d.joint("Body", "Root", (-0.4, 0, 2.5))
    torso(d, [(-1.75, 0, 1.95), (-0.85, 0, 2.3), (0.4, 0, 3.0), (1.15, 0, 3.7)], [(1.05, 1.0), (1.05, 1.05), (1.75, 1.85), (1.0, 1.05)],
          belly="bd", belly2="b")
    for i, (x, z, h) in enumerate(((0.25, 3.98, 0.62), (-0.5, 3.35, 0.56), (-1.2, 2.8, 0.48))):
        blade(d, f"za{i}", (x, 0, z - 0.12), (x - h, 0, z + h * 0.75), 0.66, (0, 1, 0), 0.26, "gdd")
    N = smooth([(1.05, 0, 3.55), (1.65, 0, 4.35), (2.45, 0, 4.85)], 3)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    kette(d, "ne", N, [(1.05, 1.1), (0.92, 0.94), (0.84, 0.84)], ["Neck", "Neck2", "Neck2"], "g", "b", "gdd", 0.44, 0.52)
    k = dhead(d, (2.6, 0, 4.62), pitch(-6), 1.4, parent="Neck2", jaw_open=14, skull=(0.95, 0.88, 0.66), snout=(1.02, 0.62, 0.4),
              bridge=0.72, taper=0.84, nose="bump", brow=20, eye=1.1, eye_x=0.3, eye_z=0.58, upper=3, lower=2, tooth=0.12, fang=0.0,
              jaw=(0.88, 0.2), cheek=False)
    k.horn("nh", (k.a["xe"] - 0.3, 0, 0.44), (-0.25, 0, 1), 0.42, 0.2, 1, role="gdd", tip_role="b")
    for sd, s in SIDES:
        k.horn(f"zo{sd}", (0.98, s * 0.27, 0.12), (0.3, 0.5 * s, -0.75), 1.65, 0.23, 4, 34, (0, -1, 0), "b", "am", 0.5)      # Hauer
        k.horn(f"ho{sd}", (-0.12, s * 0.3, 0.6), (-0.9, s * 0.42, 0.3), 1.35, 0.25, 3, 14, (0, -1, 0), "gdd", "b")
        k.blade(f"oh{sd}", (-0.18, s * 0.4, 0.34), (-0.8, s * 0.88, 0.2), 0.42, (0.3, 0, 1), 0.1, "gl")
        for i, (x, z) in enumerate(((0.2, 3.3), (-0.25, 2.85))):
            gem(d, f"sc{sd}{i}", (x, (0.88 - 0.1 * i) * s, z), (0, 0, 1), (0, 1, 0), 0.5, 0.1, "gl")
        drake_leg(d, sd, s, (-1.45, 0.56, 1.95), (-1.35, 0.76, 0.95), (-1.4 - 0.2 * s, 0.8, -0.35), 0.78, bend=0.85, claw=0.28)
        drake_leg(d, sd, s, (0.65, 0.76, 2.75), (0.62, 0.94, 1.2), (0.95 + 0.25 * s, 0.94, -0.35), 0.76, bend=1.35, names=("FrontUpper", "FrontLower", "FrontFoot"),
                  pre="v", front=True, claw=0.28)
    # breite Segelflügel, fast waagrecht
    bat_wing(d, (0.4, 0.78, 3.75), (-0.2, 2.1, 5.0), (0.5, 3.8, 5.75), [(-0.7, 7.1, 6.5), (-2.4, 6.6, 4.7), (-2.9, 4.3, 3.2)],
             (-1.15, 0.55, 2.55), bone=0.2, th=0.08, sag=0.26, inner_sag=0.2, claw="b")
    T = smooth([(-1.7, 0, 1.95), (-2.8, 0, 1.45), (-4.1, 0.15, 1.05), (-5.4, 0.5, 1.15), (-6.3, 0.85, 1.75)], 5)
    j = schwanz(d, T, [(0.86, 0.84), (0.68, 0.66), (0.52, 0.5), (0.38, 0.36), (0.26, 0.26)], "g", "gdd", 0.38, 0.46)
    v = norm(vsub(T[5], T[4]))
    blade(d, "tp", vadd(T[5], vmul(v, -0.1)), vadd(T[5], vmul(v, 1.0)), 0.34, (0, 1, 0), 0.14, "am", j)
    for sd, s in SIDES:                                                    # Elfenbeindornen am Schwanzende
        horn(d, f"sd{sd}", vadd(T[5], (0.0, 0.08 * s, 0.0)), (-0.55, 0.75 * s, 0.35), 0.75, 0.2, 1, 18, (0, -1, 0), "b", "w", j, 0.6)
    return finish(d, never=("hzo",))

"""Stokehorn – Feuer-Insel, Epic, Grösse 5. Kohledrache, der sich halb aufbäumt und den Ofen in seiner Brust zeigt.

Erkennungsmerkmal: Ofengitter mit Glut in der breiten Brust, Messinghörner im Stierbogen nach hinten. Steht auf den
Hinterbeinen, Vorderpranken erhoben, S-Hals, weite Eisenflügel mit glühender Haut, Schwanz mit Schürhaken-Spitze.
Gelenke zusätzlich: Neck2, Tail1..5, Wing/WingTip.
"""
from dragons._bausteine import *

PAL = palette(
    (0.36, 0.38, 0.52),            # g   Eisenblau-Kohle
    light=(1.0, 0.52, 0.12),       # gl  Glut-Flughaut
    dark=(0.24, 0.24, 0.35),       # gd  Kohle dunkel
    darker=(0.13, 0.12, 0.17),     # gdd
    belly=(1.0, 0.82, 0.42),       # b   Messing hell
    belly_dark=(0.88, 0.57, 0.18), # bd  Messing
    mouth=(0.90, 0.34, 0.28),
    teeth=(0.96, 0.96, 0.98),
    eye=(1.0, 0.62, 0.10),         # am  Glut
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
    d = Dino("Stokehorn", PAL, "Ceratopsian", 0.6)
    d.joint("Body", "Root", (-0.5, 0, 2.4))
    torso(d, [(-1.15, 0, 1.95), (-0.45, 0, 2.4), (0.5, 0, 3.2), (1.0, 0, 4.0)], [(1.15, 1.1), (1.05, 1.0), (1.75, 1.6), (0.95, 1.0)],
          belly="bd", shoulder="gd")
    # Ofen in der Brust: Glut hinter vier Stäben, Messingrahmen
    f = Frame((0.46, 0, 3.24), pitch(-38))                                     # X zeigt aus der Brust heraus
    d.box("of", (0.3, 1.12, 1.2), (0.86, 0, 0), "am", frame=f)
    for i in range(4):
        d.box(f"og{i}", (0.14, 0.12, 1.2), (1.03, -0.42 + 0.28 * i, 0), "gdd", frame=f)
    for i, z in enumerate((0.62, -0.62)):
        d.box(f"or{i}", (0.3, 1.36, 0.17), (0.93, 0, z), "b", frame=f)
    for sd, s in SIDES:
        d.box(f"os{sd}", (0.3, 0.17, 1.3), (0.93, 0.62 * s, 0), "bd", frame=f)
    for i, (x, z, h) in enumerate(((0.15, 3.95, 0.62), (-0.45, 3.3, 0.6), (-1.0, 2.72, 0.52))):     # Kohlezacken mit Glutfuge
        d.box(f"kg{i}", (0.5, 0.34, 0.2), (x, 0, z - 0.12), "am", rot=pitch(46))
        blade(d, f"kz{i}", (x, 0, z - 0.1), (x - 0.62, 0, z + h * 0.7), 0.72, (0, 1, 0), 0.24, "gdd")
    N = smooth([(0.9, 0, 3.8), (1.45, 0, 4.6), (1.5, 0, 5.35), (2.1, 0, 5.95)], 4)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    J = ["Neck", "Neck", "Neck2", "Neck2"]
    kette(d, "ne", N, [(0.98, 1.0), (0.84, 0.86), (0.74, 0.76), (0.7, 0.7)], J, "g", "bd", "gdd", 0.44, 0.5)
    k = dhead(d, (2.3, 0, 5.72), pitch(-10), 1.3, parent="Neck2", jaw_open=16, skull=(0.9, 0.86, 0.64), snout=(1.0, 0.56, 0.36),
              bridge=0.7, taper=0.8, nose="bump", brow=22, eye=1.1, eye_x=0.28, upper=4, lower=2, tooth=0.13, fang=1.2, cheek=False, lip="gdd")
    for sd, s in SIDES:                                                        # Stierbogen: erst zur Seite, dann nach hinten oben
        H = [k.p(q) for q in ((-0.08, s * 0.3, 0.56), (-0.2, s * 0.76, 0.62), (-0.66, s * 1.04, 0.7), (-1.2, s * 1.06, 0.9), (-1.6, s * 0.92, 1.24))]
        tube(d, f"hr{sd}", H, [(0.38, 0.38), (0.34, 0.34), (0.27, 0.27), (0.19, 0.19)], "b", "Head")
        d.beam(f"hb{sd}", vlerp(H[0], H[1], 0.62), vlerp(H[0], H[1], 0.92), 0.46, 0.46, "bd", "Head")
        v = norm(vsub(H[4], H[3]))
        d.spike(f"ht{sd}", 0.18, 0.5, vadd(H[4], vmul(v, -0.05)), v, "am", "Head")
        k.blade(f"oh{sd}", (-0.2, s * 0.4, 0.3), (-0.85, s * 0.85, 0.12), 0.34, (0.3, 0, 1), 0.1, "gd")
        # Hinterbeine tragen, Vorderpranken erhoben
        drake_leg(d, sd, s, (-0.95, 0.62, 2.0), (-0.8, 0.84, 1.05), (-0.75 + 0.3 * s, 0.88, -0.35), 0.86, bend=0.85, dark="gdd", scale="gd", claw=0.28)
        drake_leg(d, sd, s, (0.62, 0.86, 3.0), (0.85, 1.12, 2.25), (1.75, 1.1, 2.15 + 0.22 * s), 0.66, names=("FrontUpper", "FrontLower", "FrontFoot"),
                  pre="v", front=True, dark="gdd", claw=0.32)
    # weite Flügel: Eisenknochen mit Messingringen, glühende Haut
    S_, E_, W_ = (0.3, 0.72, 3.75), (-0.45, 1.75, 4.85), (0.05, 2.85, 6.1)
    bat_wing(d, S_, E_, W_, [(-0.65, 5.3, 7.6), (-1.75, 5.9, 5.8), (-2.35, 4.9, 4.1), (-2.15, 3.1, 3.1)], (-0.85, 0.5, 2.55),
             bone=0.2, th=0.07, sag=0.22, inner_sag=0.2, membrane="gl", membrane2="gl", bone_role="g", finger_role="gdd", claw="b")
    for sd, s in SIDES:
        for n, (a, b, t) in enumerate(((S_, E_, 0.55), (E_, W_, 0.5))):
            p, q = mirror(vlerp(a, b, t), s), mirror(vlerp(a, b, t + 0.14), s)
            d.beam(f"wr{sd}{n}", p, q, 0.4 - 0.06 * n, 0.4 - 0.06 * n, "bd", f"Wing{sd}")
    # langer Schwanz mit Schürhaken
    T = smooth([(-1.2, 0, 1.9), (-2.3, 0, 0.95), (-3.7, 0.15, 0.25), (-5.1, 0.5, 0.35), (-6.0, 0.8, 1.1)], 5)
    j = schwanz(d, T, [(0.92, 0.9), (0.72, 0.7), (0.55, 0.52), (0.4, 0.38), (0.28, 0.28)], "g", "gdd", 0.4, 0.46)
    v = norm(vsub(T[5], T[4]))
    n = norm(cross((0, 1, 0), v))
    d.beam("sh", T[5], vadd(T[5], vmul(v, 0.35)), 0.36, 0.36, "bd", j)
    e = vadd(T[5], vmul(v, 0.25))
    blade(d, "sp", e, vadd(e, vmul(v, 1.15)), 0.4, (0, 1, 0), 0.16, "am", j)
    blade(d, "sq", vadd(e, vmul(v, 0.1)), vadd(e, vadd(vmul(v, 0.05), vmul(n, 0.9))), 0.42, (0, 1, 0), 0.16, "am", j)
    return finish(d, never=("o", "hr"))

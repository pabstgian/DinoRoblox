"""Capriflam – Feuer-Insel, Rare, Grösse 4. Stolzer Bergdrache mit Lavaglas-Hörnern, ein Vorderbein erhoben.

Erkennungsmerkmal: eng nach hinten gebogene Säbelhörner aus Lavaglas und Ziegenbart; hohe Brust, langer Hals, grosse Flügel mit Rand aus
Flammenzungen.   Gelenke: Wing/WingTip L/R, Neck, Neck2, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.97, 0.70, 0.22),            # g   Gold
    light=(1.0, 0.45, 0.16),       # gl  Lavaglas orange
    dark=(0.78, 0.42, 0.14),       # gd  Bronze
    darker=(0.24, 0.17, 0.21),     # gdd Obsidian
    belly=(1.0, 0.94, 0.80),       # b   Creme (Bauch, Bart)
    belly_dark=(0.80, 0.18, 0.12), # bd  dunkelrotes Glas
    mouth=(0.95, 0.45, 0.42),
    eye=(1.0, 0.90, 0.30),         # am
)


def build():
    d = Dino("Capriflam", PAL, "Sprawler", 0.68)
    d.joint("Body", "Root", (-0.3, 0, 2.3))
    torso(d, [(-1.5, 0, 2.0), (-0.7, 0, 2.1), (0.55, 0, 2.6), (1.05, 0, 3.15)], [(1.1, 1.05), (0.88, 0.84), (1.35, 1.4), (0.92, 0.92)], n=5, belly="b",
          shoulder="g")
    # Hals stolz aufgerichtet
    N = smooth([(0.95, 0, 3.05), (1.6, 0, 3.6), (1.65, 0, 4.4), (2.0, 0, 5.0)], 4)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    J = ["Neck", "Neck", "Neck2", "Neck2"]
    W = (0.96, 0.78, 0.66, 0.6)
    tube(d, "ne", N, [(w * 0.94, w) for w in W], "g", J, up=(-1, 0, 0.4), extend=0.16)
    for i in range(4):
        a, b, w = N[i], N[i + 1], W[i]
        v = norm(vsub(b, a))
        o = cross((0, 1, 0), v)
        d.beam(f"nb{i}", vadd(a, vmul(o, w * 0.5)), vadd(b, vmul(o, w * 0.5)), w * 0.62, 0.13, "b", J[i], up=o)
        m = vadd(vlerp(a, b, 0.5), vmul(o, -w * 0.4))
        blade(d, f"nz{i}", m, vadd(m, vadd(vmul(o, -0.68), vmul(v, -0.3))), 0.5, (0, 1, 0), 0.15, "bd" if i % 2 else "gl", J[i])
    k = dhead(d, (2.25, 0, 4.88), pitch(-10), 1.05, parent="Neck2", jaw_open=13, skull=(0.9, 0.8, 0.66), snout=(1.0, 0.5, 0.34),
              bridge=0.75, taper=0.76, nose="bump", brow=16, eye=1.25, eye_x=0.28, upper=3, lower=1, tooth=0.13, jaw=(0.94, 0.19), cheek=False,
              lip="gd", top="gd")
    for i, (x, y, L) in enumerate(((1.0, 0, 0.95), (0.84, 0.13, 0.7), (0.84, -0.13, 0.7))):   # Bart
        k.blade(f"bt{i}", (x, y, -0.18), (x - 0.34, y * 1.7, -0.18 - L), 0.32, (1, 0, 0.2), 0.22, "b", jaw=True)
    for sd, s in SIDES:
        p, v = k.p((-0.05, s * 0.24, 0.6)), norm(k.dir((-0.35, s * 0.24, 1)))
        for i in range(5):                                     # Säbelhorn, Glas abwechselnd, enger Bogen nach hinten
            w = 0.42 * (1 - 0.13 * i)
            q = vadd(p, vmul(v, 0.46))
            d.beam(f"ho{sd}{i}", p, q, w * 0.8, w, "gl" if i % 2 == 0 else "bd", "Head", up=(1, 0, 0), extend=w * 0.4)
            p, v = q, norm(rotate_about(v, (0, -1, 0), 29))
        d.spike(f"hs{sd}", 0.18, 0.42, p, v, "am", "Head")
        k.blade(f"oh{sd}", (-0.16, s * 0.36, 0.36), (-0.75, s * 0.95, 0.25), 0.38, (0.5, 0, 1), 0.09, "gl")
    # Flammenflügel: hoch gestellt, am Hautrand lodern Flammenzungen
    S, sp, ch = (0.4, 0.5, 3.2), norm((-0.3, 0.66, 0.72)), norm((-0.8, 0.12, -0.52))
    at = lambda u, v: vadd(S, vadd(vmul(sp, u), vmul(ch, v)))
    W = at(2.3, -0.75)
    tips = [at(4.9, 0.3), at(4.0, 1.75), at(2.7, 2.35)]
    bat_wing(d, S, at(1.1, -0.7), W, tips, (-1.0, 0.4, 2.5), bone=0.19, th=0.08, sag=0.3, inner_sag=0.32, membrane="gl", membrane2="bd",
             bone_role="gd", finger_role="gdd", claw="b", pre="f")
    nr = norm(cross(sp, ch))
    for sd, s in SIDES:
        for i, (a, o, L, j) in enumerate(((vlerp(tips[0], tips[1], 0.5), W, 1.15, "WingTip"), (vlerp(tips[1], tips[2], 0.5), W, 1.15, "WingTip"),
                                          (at(1.55, 2.0), at(1.4, 0), 1.0, "Wing"))):
            u = norm(vsub(a, o))
            m = vlerp(a, o, 0.42 if i < 2 else 0.5)
            blade(d, f"fl{sd}{i}", mirror(m, s), mirror(vadd(m, vmul(u, L * 1.25)), s), 0.75, mirror(nr, s), 0.11, "bd" if i % 2 == 0 else "gl", j + sd)
            blade(d, f"fm{sd}{i}", mirror(m, s), mirror(vadd(m, vmul(u, L * 0.8)), s), 0.4, mirror(nr, s), 0.17, "am", j + sd)
    # Beine unter dem Körper; rechts vorne angehoben
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.35, 0.45, 1.95), (-1.1, 0.56, 0.95), (-1.25, 0.58, -0.2), 0.72, dark="gdd", nail="gdd", toes=2, claw=0.34)
    nm = ("FrontUpper", "FrontLower", "FrontFoot")
    drake_leg(d, "L", 1, (0.65, 0.5, 2.45), (0.75, 0.58, 1.2), (0.85, 0.58, -0.2), 0.66, nm, dark="gdd", nail="gdd", toes=2, claw=0.34, pre="v", front=True)
    drake_leg(d, "R", -1, (0.65, 0.5, 2.45), (1.6, 0.6, 1.95), (1.6, 0.6, 0.95), 0.66, nm, dark="gdd", nail="gdd", toes=2, claw=0.34, pre="v", front=True)
    # Schwanz: tief geschwungen, am Ende steile Glasklinge
    T = smooth([(-1.45, 0, 2.0), (-2.5, 0, 1.35), (-3.7, 0, 1.05), (-4.7, 0, 1.6), (-5.0, 0, 2.5)], 5)
    J = ["Tail1", "Tail2", "Tail3", "Tail4", "Tail4"]
    for i in range(4):
        d.joint(f"Tail{i + 1}", "Body" if i == 0 else f"Tail{i}", T[i])
    tube(d, "ta", T, [(w, w * 0.95) for w in (0.86, 0.68, 0.52, 0.4, 0.3)], "g", J)
    v = norm(vsub(T[-1], T[-2]))
    e = vadd(T[-1], vmul(v, 0.3))
    blade(d, "tk", e, vadd(e, vmul(v, 1.3)), 0.72, (0, 1, 0), 0.16, "gl", "Tail4")
    blade(d, "tj", e, vadd(e, vmul(v, -0.5)), 0.72, (0, 1, 0), 0.16, "bd", "Tail4")
    for i, (x, z, L, j) in enumerate(((0.35, 3.25, 0.6, "Body"), (-0.4, 2.72, 0.62, "Body"), (-1.15, 2.5, 0.6, "Body"), (-1.95, 2.05, 0.5, "Tail1"),
                                      (-2.85, 1.55, 0.42, "Tail2"))):
        blade(d, f"za{i}", (x + 0.12, 0, z - 0.2), (x - 0.35, 0, z + L), 0.52, (0, 1, 0), 0.15, "bd" if i % 2 else "gl", j)
    return finish(d, never=("ho", "hs", "f", "tk", "tj", "ta4"))

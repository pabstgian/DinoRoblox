"""Boreastor – Eis-Insel, Legendary, Grösse 7. Sturmdrache auf zwei Beinen, zum Abflug nach vorne geneigt.

Erkennungsmerkmal: Gewitterflügel mit leuchtenden Blitz-Fingern. Dazu eine glatte, nach hinten wehende Wolkenmähne im
Nacken, Blitzhörner, je eine kleine Trommel an der Schulter und ein Blitz als Schwanzspitze.
Gelenke: WingL/R, WingTipL/R, Neck, Neck2, HandL/R, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.36, 0.56, 0.90),            # g   Sturmblau
    light=(0.95, 0.97, 1.0),       # gl  Wolkenweiss
    dark=(0.36, 0.38, 0.88),       # gd  Indigo
    darker=(0.13, 0.15, 0.36),     # gdd Gewitternacht
    belly=(0.78, 0.89, 0.99),      # b   Wolkengrau-blau
    belly_dark=(0.16, 0.74, 0.72), # bd  Türkis (Trommeln)
    mouth=(0.92, 0.45, 0.62),
    eye=(1.0, 0.92, 0.22),         # am  Blitzgelb
)


def bolt(d, name, a, v, side, L, w, j, mid="am"):
    """Zickzack-Blitz aus drei Stücken."""
    v, side = norm(v), norm(side)
    n = norm(cross(v, side))
    side = cross(n, v)
    p = [a, vadd(a, vadd(vmul(v, L * 0.42), vmul(side, L * 0.13))), vadd(a, vadd(vmul(v, L * 0.5), vmul(side, -L * 0.1))), vadd(a, vmul(v, L))]
    plate(d, name + "0", p[0], p[1], w, w * 0.55, n, mid, j)
    plate(d, name + "1", p[1], p[2], w * 0.8, w * 0.56, n, "am", j)
    blade(d, name + "2", p[2], p[3], w * 1.1, n, w * 0.5, "am", j)


def plates(d, pre, sign, wide=1.14, thick=0.16):
    """Brust- und Kehlplatten breiter und dicker, damit sie die Kanten des Rumpfs schliessen (sign = Aussenseite in lokal z)."""
    for p in d.parts:
        if p.name[:2] == pre and p.name[2:].isdigit():
            p.size = (p.size[0] * 1.16, p.size[1] * wide, p.size[2] + thick)
            p.pos = vadd(p.pos, vmul((p.rot[0][2], p.rot[1][2], p.rot[2][2]), sign * 0.06))


def build():
    d = Dino("Boreastor", PAL, "BigTheropod", 0.7)
    d.joint("Body", "Root", (-0.2, 0, 2.9))
    torso(d, [(-0.95, 0, 2.55), (-0.15, 0, 2.9), (0.8, 0, 3.6), (1.45, 0, 4.4)], [(1.3, 1.25), (1.08, 1.05), (1.7, 1.6), (1.05, 1.1)], n=5, belly2="gl")
    # Hals und Kopf
    N = smooth([(1.3, 0, 4.25), (1.95, 0, 5.0), (2.15, 0, 5.85), (2.75, 0, 6.45)], 4)
    J = ["Neck", "Neck", "Neck2", "Neck2"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    for i, w in enumerate((1.05, 0.92, 0.84, 0.78)):
        a, b = N[i], N[i + 1]
        f = norm(cross((0, 1, 0), norm(vsub(b, a))))
        d.beam(f"ne{i}", a, b, w * 0.92, w, "g", J[i], up=(-1, 0, 0.6), extend=0.3 * w)
        d.beam(f"nb{i}", vadd(a, vmul(f, w * 0.53)), vadd(b, vmul(f, w * 0.53)), w * 0.6, 0.14, "b" if i % 2 else "gl", J[i], up=f)
    plates(d, "tb", -1)
    plates(d, "nb", 1)
    k = dhead(d, (2.85, 0, 6.2), pitch(-8), 1.42, parent="Neck2", jaw_open=20, skull=(0.95, 0.9, 0.66), snout=(1.08, 0.6, 0.35), bridge=0.68,
              taper=0.8, brow=22, eye=1.15, upper=4, lower=2, tooth=0.14, fang=1.4, lip="gdd", cheek=False)
    for sd, s in SIDES:                                       # Blitzhörner: dunkler Schaft, leuchtender Zickzack
        k.horn(f"ho{sd}", (-0.12, s * 0.3, 0.6), (-0.8, s * 0.45, 0.75), 0.75, 0.27, 2, 0, (0, -1, 0), "gdd", "gdd", taper=0.9)
        bolt(d, f"hb{sd}", k.p((-0.45, s * 0.48, 0.9)), k.dir((-0.75, s * 0.35, 0.8)), k.dir((0.7, 0, 0.7)), 1.75, 0.3, "Head")
        k.blade(f"kb{sd}", (0.2, s * 0.4, 0.05), (-0.6, s * 0.82, -0.22), 0.42, (0.2, s, 0.4), 0.12, "gl")
    # Wolkenmähne: drei gestaffelte Lagen nur im Nacken, Kehle und Brust bleiben frei
    for r, (t, q, L, w, m, j) in enumerate(((0.55, 0.55, 1.9, 1.15, 5, "Neck"), (1.7, 0.5, 1.6, 1.05, 5, "Neck"), (2.8, 0.45, 1.3, 0.95, 5, "Neck2"))):
        i = int(t)
        a = vlerp(N[i], N[i + 1], t - i)
        mane(d, f"wm{r}", a, vsub(N[i + 1], N[i]), (-1, 0, 0.4), q, L, m, w, ("gl",) if r % 2 == 0 else ("b",), j, back=1.15, th=0.2, arc=(5, 175), stretch=1.1)
    # Gewitterflügel ab der Schulter, hoch gespannt; Finger sind Blitze
    bat_wing(d, (0.75, 0.75, 4.2), (0.0, 2.15, 5.7), (0.75, 3.9, 6.9), [(0.3, 7.1, 8.6), (-1.0, 7.2, 6.4), (-1.9, 5.8, 4.5), (-2.2, 3.7, 3.5)],
             (-0.9, 0.55, 3.1), bone=0.24, sag=0.3, inner_sag=0.2, membrane="gd", membrane2="gd", bone_role="g", finger_role="am", claw="gl", th=0.07)
    for sd, s in SIDES:
        # Schultertrommel
        c = (1.0, 1.02 * s, 3.55)
        f = Frame(c, rot(yaw(18 * s), roll(-14 * s)))
        for i in range(4):                                    # Achteck-Kessel, helles Fell
            d.box(f"tr{sd}{i}", (0.98, 0.42, 0.4), (0, 0, 0), "bd", rot=pitch(45 * i), frame=f)
        for i in range(2):
            d.box(f"tf{sd}{i}", (0.7, 0.5, 0.29), (0, 0, 0), "gl", rot=pitch(90 * i + 45), frame=f)
        d.box(f"tg{sd}", (0.52, 0.51, 0.52), (0, 0, 0), "gl", frame=f)
        gem(d, f"ts{sd}", f.p((0, 0.27 * s, 0)), f.dir((0, 0, 1)), f.dir((0, 1, 0)), 0.42, 0.08, "am")
        # kurze Krallenarme
        S, E, W = mirror((1.05, 0.85, 3.25), s), mirror((0.85, 1.3, 2.55), s), mirror((1.6, 1.25, 2.25), s)
        ju, jl, jh = f"ArmUpper{sd}", f"ArmLower{sd}", f"Hand{sd}"
        d.joint(ju, "Body", S), d.joint(jl, ju, E), d.joint(jh, jl, W)
        d.beam(f"au{sd}", S, E, 0.52, 0.58, "g", ju, extend=0.2)
        d.beam(f"al{sd}", E, W, 0.4, 0.44, "g", jl, extend=0.2)
        d.box(f"ha{sd}", (0.4, 0.46, 0.3), vadd(W, (0.12, 0, -0.03)), "gd", jh, rot=pitch(20))
        for i in range(3):
            d.spike(f"fi{sd}{i}", 0.17, 0.48, vadd(W, (0.26, (i - 1) * 0.16, -0.08)), (1, (i - 1) * 0.3, -0.55), "gl", jh)
        drake_leg(d, sd, s, (-0.75, 0.72, 2.45), (-0.4, 0.95, 1.4), (-0.2, 1.0, 0.17), 1.05, foot=1.15, claw=0.28, nail="gl")
    # langer Schwanz als Gegengewicht, Blitz an der Spitze
    T = smooth([(-0.95, 0, 2.5), (-2.3, 0, 2.05), (-3.8, 0, 1.55), (-5.2, 0, 1.75), (-6.2, 0, 2.7)], 6)
    J = ["Tail1", "Tail1", "Tail2", "Tail3", "Tail3", "Tail4"]
    for i, a in enumerate((0, 2, 3, 5)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[a])
    W = (1.08, 0.9, 0.73, 0.58, 0.45, 0.33)
    tube(d, "ta", T, [(w, w) for w in W], "g", J)
    for i in range(6):
        x = norm(vsub(T[i + 1], T[i]))
        o = norm(cross(x, (0, 1, 0)))
        o = o if o[2] > 0 else vmul(o, -1)
        p = vadd(vlerp(T[i], T[i + 1], 0.6), vmul(o, W[i] * 0.4))
        blade(d, f"tz{i}", p, vadd(p, vadd(vmul(o, 0.75 - 0.06 * i), vmul(x, -0.5))), 0.56, (0, 1, 0), 0.16, "gd", J[i])
        if i < 1:
            d.beam(f"tu{i}", vadd(T[i], vmul(o, -W[i] * 0.5)), vadd(T[i + 1], vmul(o, -W[i] * 0.5)), W[i] * 0.6, 0.12, "b", J[i], up=o)
    for i, (x, z) in enumerate(((0.35, 4.2), (-0.35, 3.55), (-0.95, 3.1))):
        blade(d, f"rz{i}", (x + 0.1, 0, z - 0.2), (x - 0.65, 0, z + 0.55), 0.62, (0.2, 1, 0), 0.18, "gd")
    v = norm(vsub(T[6], T[5]))
    bolt(d, "tb", vadd(T[6], vmul(v, -0.15)), v, (0.7, 0, 0.7), 2.2, 0.5, "Tail4")
    return finish(d, never=("tr", "hb", "hho", "wfi", "tb", "wm2", "ne"))

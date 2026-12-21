"""Coralwyrm – Eis-Insel (Tiefsee), Epic, Grösse 5. Schneeweisser Seedrache mit rotem Korallengeweih.

Erkennungsmerkmal: hoch aufgerichteter Schwanenhals, verzweigtes Geweih aus roten Korallen, runde Fächerflügel wie
Seefächer, vier Flossenbeine und ein aufrechter Fächerschwanz. Weiss mit Korallenrot. Gelenke: Wing/WingTip,
FlipperFront, FlipperBack, Neck..Neck4, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.90, 0.95, 1.0),             # g   Schneeweiss
    light=(1.0, 0.58, 0.44),       # gl  helle Koralle (Flossenhaut)
    dark=(0.93, 0.28, 0.27),       # gd  Korallenrot
    darker=(0.52, 0.10, 0.20),     # gdd
    belly=(0.60, 0.86, 0.98),      # b   Eisblau (Bauch)
    belly_dark=(1.0, 0.80, 0.62),  # bd  Korallenspitzen
    mouth=(0.95, 0.42, 0.50),
    eye=(0.20, 0.92, 1.0),
)


def at(q, x, y, z):
    return vadd(q["c"], vadd(vmul(q["x"], x), vadd(vmul(q["y"], y), vmul(q["z"], z))))


def coral(d, name, p, v, L, w, j, side, twigs):
    """Korallenast: dicker Stamm in 3 Stücken, Seitenzweige mit hellen Knubbeln."""
    P = [p]
    v = norm(v)
    for i in range(3):
        P.append(vadd(P[-1], vmul(v, L / 3)))
        v = norm(vadd(v, (0.0, -0.05 * side, 0.22)))
    for i in range(3):
        q = w * (1 - 0.2 * i)
        d.beam(f"{name}{i}", P[i], P[i + 1], q, q, "gd", j, extend=q * 0.5)
    d.box(f"{name}k", (w * 0.86,) * 3, P[3], "bd", j, rot=mmul(yaw(45), pitch(35)))
    for i, (t, a) in enumerate(twigs):
        k = min(2, int(t * 3))
        a0 = vlerp(P[k], P[k + 1], t * 3 - k)
        dv = rotate_about(norm(vsub(P[k + 1], P[k])), (0, 1, 0), a)
        e = vadd(a0, vmul(norm(vadd(dv, (0, 0.35 * side, 0.1))), L * 0.34))
        d.beam(f"{name}z{i}", a0, e, w * 0.62, w * 0.62, "gd", j, extend=w * 0.2)
        d.box(f"{name}y{i}", (w * 0.7,) * 3, e, "bd", j, rot=mmul(yaw(45), pitch(35)))


def paddle(d, pre, sd, s, j, a, e, w, sweep):
    """Flossenbein: Arm und breites Blatt mit roter Vorderkante."""
    a, e = mirror(a, s), mirror(e, s)
    d.joint(j, "Body", a)
    m = vlerp(a, e, 0.45)
    d.beam(f"{pre}a{sd}", a, m, w, 0.44, "g", j, extend=0.3)
    t = vadd(vlerp(m, e, 0.45), (-sweep, 0, -0.02))
    d.beam(f"{pre}s{sd}", m, e, 0.26, 0.24, "gd", j, extend=0.15)
    tri(d, f"{pre}h{sd}", vadd(m, (0.1, 0, 0)), e, t, 0.14, "gl", j)
    tri(d, f"{pre}i{sd}", vlerp(a, m, 0.5), m, t, 0.14, "gl", j)


def build():
    d = Dino("Coralwyrm", PAL, "MarineReptile", 0.75)
    P = smooth([(-4.6, 0, 1.5), (-3.3, 0, 1.15), (-1.8, 0, 1.3), (-0.3, 0, 1.5), (0.95, 0, 1.9), (1.55, 0, 2.85), (1.6, 0, 3.95),
                (1.85, 0, 4.9), (2.35, 0, 5.45)], 14)
    W = [0.36, 0.54, 0.8, 1.2, 1.65, 1.92, 1.9, 1.55, 1.1, 0.88, 0.76, 0.7, 0.66, 0.62]
    S = serpent(d, P, lambda u: (W[min(13, int(u * 14))], W[min(13, int(u * 14))] * 0.88), body=(0.27, 0.6), tails=3, necks=4,
                ring=None, fin=None, belly="b", up=norm((-0.55, 0, 1)))
    for i in range(1, 14):                                     # durchgehender Flossenkamm
        q = S[i]
        h = (0.35, 0.45, 0.55, 0.65, 0.7, 0.7, 0.7, 0.75, 0.7, 0.65, 0.6, 0.5, 0.42)[i - 1]
        blade(d, f"ka{i}", at(q, 0.02, 0, q["h"] * 0.44), at(q, -q["L"] * 0.75, 0, q["h"] * 0.5 + h), q["L"] * 1.15, q["y"], 0.14,
              "gd" if i % 2 else "gl", q["j"])
    for m, (i, x, z, sz) in enumerate(((3, 0, 0.18, 0.42), (5, 0, 0.2, 0.62), (6, 0.1, 0.0, 0.4), (9, 0, 0.05, 0.4), (11, 0, 0, 0.32))):
        q = S[i]
        for sd, s in SIDES:                                    # rote Flecken
            gem(d, f"fl{m}{sd}", at(q, x, s * q["w"] * 0.505, z * q["h"]), q["x"], q["y"], sz, 0.08, "gd", q["j"])
    # Fächerschwanz, aufrecht
    t, v = P[0], norm(vsub(P[0], P[1]))
    ends = []
    for i, a in enumerate((70, 28, -14)):
        e = vadd(t, vmul(rotate_about(v, (0, 1, 0), a), (1.45, 1.7, 1.35)[i]))
        ends.append(e)
        d.beam(f"sf{i}", vadd(t, vmul(v, -0.15)), e, 0.18, 0.18, "gd", "Tail3")
        if i:
            m = vlerp(vlerp(ends[i - 1], e, 0.5), t, 0.18)
            tri(d, f"sg{i}", t, ends[i - 1], m, 0.1, "gl", "Tail3"), tri(d, f"sh{i}", t, m, e, 0.1, "gl", "Tail3")
    for sd, s in SIDES:
        paddle(d, "vf", sd, s, f"FlipperFront{sd}", (0.65, 0.75, 1.35), (0.5, 2.5, 0.35), 0.8, 1.0)
        paddle(d, "hf", sd, s, f"FlipperBack{sd}", (-1.45, 0.6, 1.1), (-1.9, 2.0, 0.3), 0.65, 0.85)
    # Fächerflügel: Strahlen aus einem Punkt, runder Rand wie ein Seefächer
    for sd, s in SIDES:
        a, h = mirror((0.1, 0.65, 2.2), s), mirror((-0.25, 1.5, 3.0), s)
        j1, j2 = f"Wing{sd}", f"WingTip{sd}"
        d.joint(j1, "Body", a), d.joint(j2, j1, h)
        d.beam(f"wa{sd}", a, h, 0.4, 0.42, "g", j1, extend=0.25)
        u1, u2 = norm(mirror((0.1, 0.62, 0.8), s)), norm(mirror((-1.0, 0.35, -0.15), s))
        E = []
        for i in range(5):
            b = math.radians(-8 + 29 * i)
            w = norm(vadd(vmul(u1, math.cos(b)), vmul(u2, math.sin(b))))
            E.append(vadd(h, vmul(w, (2.75, 2.9, 2.75, 2.4, 1.9)[i])))
            d.beam(f"ws{sd}{i}", h, E[i], 0.19 if i else 0.26, 0.19, "gd", j2, extend=0.1)
            d.box(f"wk{sd}{i}", (0.26,) * 3, E[i], "bd", j2, rot=mmul(yaw(45), pitch(35)))
        for i in range(4):
            m = vadd(h, vmul(vsub(vlerp(E[i], E[i + 1], 0.5), h), 0.97))
            tri(d, f"wh{sd}{i}", h, E[i], m, 0.09, "gl", j2), tri(d, f"wi{sd}{i}", h, m, E[i + 1], 0.09, "gl", j2)

    k = dhead(d, (2.4, 0, 5.3), pitch(-10), 1.2, parent=S[-1]["j"], jaw_open=14, skull=(0.95, 0.9, 0.68), snout=(0.95, 0.56, 0.34),
              bridge=0.75, taper=0.78, nose="bump", brow=14, eye=1.15, upper=3, lower=2, top="gd", lip="gd", cheek=False)
    for sd, s in SIDES:
        coral(d, f"ge{sd}", k.p((-0.12, s * 0.26, 0.6)), (-0.5, 0.62 * s, 1), 1.9, 0.27, "Head", s, ((0.3, 62), (0.6, -58), (0.8, 55)))
        k.blade(f"oh{sd}", (-0.12, s * 0.43, 0.35), (-0.65, s * 1.05, 0.35), 0.46, (0.35, 0, 1), 0.1, "gl")
        k.blade(f"ba{sd}", (0.9, s * 0.2, -0.16), (0.7, s * 0.34, -0.72), 0.2, (0.4, s, 0), 0.08, "gd", jaw=True)
    return finish(d, never=("ge", "ka", "wk", "ws"))

"""Iridrax – Kristall-Insel, Mythic, Grösse 8. Prunk-Wyvern mit zwei riesigen Augenschwingen.

Erkennungsmerkmal: zwei Drachenschwingen ab der Schulter, jede ein geschlossener Fächer aus langen Prachtfedern mit
leuchtenden Kristallaugen; am Ende des langen Drachenschwanzes ein kleiner Augenfächer. Kräftige Beine, S-Hals, Hörner.
Gelenke zusätzlich: Wing/WingTip, FanL1..6 / FanR1..6 (einzelne Prachtfedern, an WingTip), Tail1..4, TailFan.
"""
from dragons._bausteine import *

PAL = palette(
    (0.08, 0.54, 0.64),            # g   Pfauen-Türkis
    light=(0.40, 0.92, 0.88),      # gl  Kristall-Cyan
    dark=(0.46, 0.26, 0.78),       # gd  Violett
    darker=(0.17, 0.11, 0.38),     # gdd Nachtviolett
    belly=(0.80, 0.68, 0.98),      # b   Flieder
    belly_dark=(0.98, 0.46, 0.78), # bd  Rosa Kristall
    mouth=(0.95, 0.42, 0.62),
    eye=(1.0, 0.85, 0.30),
)


def leib(d, Q, n, hip, chest, bevel=0.8, **kw):
    """Körper aus Stützpunkten (x, y, z, Breite, Höhe) Schwanzspitze -> Kopf; hip/chest = Index von Hüfte und Halsansatz."""
    pts = [q[:3] for q in Q]
    acc = [0.0]
    for a, b in zip(pts, pts[1:]):
        acc.append(acc[-1] + vlen(vsub(b, a)))
    U = [a / acc[-1] for a in acc]

    def size(u):
        for i in range(len(Q) - 1):
            if u <= U[i + 1] or i == len(Q) - 2:
                f = min(1.0, max(0.0, (u - U[i]) / (U[i + 1] - U[i])))
                return tuple(Q[i][k] + (Q[i + 1][k] - Q[i][k]) * f for k in (3, 4))
    S = serpent(d, smooth(pts, n), size, body=(U[hip], U[chest]), **kw)
    for i, q in enumerate(S):                                    # Flanken runden
        if q["w"] > bevel:
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), kw.get("role", "g"), q["j"])
    return S


def ebene(o, u, v):
    """Flügel-Ebene: p(a, b) = o + a*u + b*v (u, v rechtwinklig gemacht), n = Normale."""
    u = norm(u)
    v = norm(vsub(v, vmul(u, dot(u, v))))
    return (lambda a, b: vadd(o, vadd(vmul(u, a), vmul(v, b)))), norm(cross(u, v))


def auge(d, name, c, v, n, r, j, layers=4):
    """Kristallauge: ineinander liegende Rauten, von beiden Seiten sichtbar (jede Lage etwas dicker)."""
    for i, (f, role) in enumerate(((1.0, "gdd"), (0.72, "gl"), (0.45, "bd"), (0.22, "am"))[:layers]):
        gem(d, f"{name}{'abcd'[i]}", vadd(c, vmul(v, -0.05 * i * r)), v, n, r * f, 0.1 + 0.09 * i, role, j)


def build():
    d = Dino("Iridrax", PAL, "Avian", 0.62)
    Q = [(-6.9, 0, 2.2, 0.2, 0.2), (-5.8, 0, 1.3, 0.34, 0.34), (-4.4, 0, 1.15, 0.5, 0.5), (-3.0, 0, 1.75, 0.74, 0.76), (-1.7, 0, 2.6, 1.08, 1.12),
         (-0.5, 0, 3.0, 1.0, 1.0), (0.75, 0, 3.65, 1.35, 1.5), (1.55, 0, 4.6, 0.9, 1.0), (1.35, 0, 5.7, 0.62, 0.68), (1.4, 0, 6.6, 0.54, 0.58), (2.15, 0, 7.15, 0.52, 0.54)]
    S = leib(d, Q, 13, 4, 7, tails=4, necks=3, ring=None, fin="gd", fin_h=0.45)
    k = dhead(d, vadd(Q[-1][:3], (0.0, 0, -0.16)), pitch(-4), 1.15, parent=S[-1]["j"], jaw_open=13, skull=(0.9, 0.74, 0.6), snout=(1.2, 0.44, 0.29),
              bridge=0.6, taper=0.66, nose="flat", brow=15, eye=1.2, upper=3, lower=2, fang=1.0, top="gd", lip="gd", under="b", cheek=False)
    for sd, s in SIDES:                                          # Spiralhörner nach hinten, Kristallohr
        k.horn(f"ho{sd}", (-0.15, s * 0.26, 0.55), (-0.8, s * 0.3, 0.65), 1.5, 0.21, 3, -20, (0, 1, 0), "gdd", "bd")
        k.blade(f"oh{sd}", (-0.2, s * 0.32, 0.3), (-0.95, s * 0.8, 0.25), 0.36, (0.4, 0, 1), 0.09, "bd")
    # Augenschwingen
    W = (0.0, 2.5, 5.7)
    p, n = ebene(W, (-0.42, 0.9, 0), (0.1, 0, 1))
    Sh, E, Ro = (0.6, 0.6, 4.2), (0.1, 1.45, 5.05), (-1.2, 0.45, 2.9)
    F = [(66, 5.5), (45, 5.7), (24, 5.5), (3, 5.0), (-18, 4.3), (-39, 3.6)]
    for sd, s in SIDES:
        a, b = d.joint(f"Wing{sd}", "Body", mirror(Sh, s)), d.joint(f"WingTip{sd}", f"Wing{sd}", mirror(W, s))
        nn = mirror(n, s)
        d.beam(f"wu{sd}", mirror(Sh, s), mirror(E, s), 0.46, 0.46, "g", a, extend=0.25)
        d.beam(f"wo{sd}", mirror(E, s), mirror(W, s), 0.38, 0.38, "g", a, extend=0.3)
        d.box(f"wk{sd}", (0.5, 0.5, 0.5), mirror(W, s), "gdd", b, rot=rot(roll(45), pitch(35)))
        for i, (deg, L) in enumerate(F):
            def q(r, da=0.0):
                w = math.radians(deg + da)
                return mirror(p(r * math.cos(w), r * math.sin(w)), s)
            j = d.joint(f"Fan{sd}{i + 1}", b, q(0.1))
            v = norm(vsub(q(1), q(0)))
            tri(d, f"fa{sd}{i}", q(0.05), q(L * 0.985, 11), q(L * 0.985, -11), 0.07, "gd" if i % 2 else "g", j)
            plate(d, f"fk{sd}{i}", q(0.3), q(L * 0.85), 0.2, 0.13, nn, "bd" if i % 2 else "gl", j)
            auge(d, f"ey{sd}{i}", q(L), v, nn, 1.75 * (L / 5.5) ** 0.5, j)
        # Haut zwischen Fächer und Flanke
        e = mirror(p(3.5 * math.cos(math.radians(-50)), 3.5 * math.sin(math.radians(-50))), s)
        for nm, x, y, z, r in (("a", mirror(W, s), e, mirror(E, s), "gl"), ("b", mirror(E, s), e, mirror(Ro, s), "gd"),
                               ("c", mirror(E, s), mirror(Ro, s), mirror(Sh, s), "gdd")):
            tri(d, f"wn{sd}{nm}", x, y, z, 0.07, r, a)
        drake_leg(d, sd, s, (-0.75, 0.6, 2.75), (-0.75, 0.8, 1.6), (-0.65, 0.85, 0.16), 1.0, dark="gd", nail="b", claw=0.36, foot=1.15)
    # Augenfächer am Schwanz
    e = Q[0][:3]
    v = norm(vsub(e, Q[1][:3]))
    d.joint("TailFan", S[0]["j"], e)
    m = (0, 1, 0)
    for i, (y, L) in enumerate(((0, 2.0), (0.85, 1.6), (-0.85, 1.6))):
        o = norm(vadd(v, vmul(cross(m, v), y)))
        blade(d, f"tf{i}", vadd(e, vmul(o, L)), vadd(e, vmul(o, -0.15)), 0.8, m, 0.09, "gd" if i else "g", "TailFan")
        auge(d, f"tg{i}", vadd(e, vmul(o, L)), o, m, 1.05, "TailFan", 3 if i else 4)
    return finish(d, never=("fa", "wn", "tf", "eyLa", "hho", "hsn", "sb", "tg"))

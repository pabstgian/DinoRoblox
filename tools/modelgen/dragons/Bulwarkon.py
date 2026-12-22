"""Bulwarkon – Hybrid Vulknight + Sootling, Legendary. Kleiner breiter Kämpfer, der wie eine Mauer nach vorne lehnt.

Erkennungsmerkmal: beide Flügel tragen vorne einen hohen Turmschild mit glühendem Kreuzmuster und Messingnieten. Runder Helm mit
Mittelgrat, Russschuppen mit Glutfugen, schwere Eisenkugel am Schwanz.
Gelenke: Neck, Neck2, Wing/WingTip (WingTip = Schild), ArmUpper/ArmLower, Leg*, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.31, 0.29, 0.37),            # g   Russschwarz
    light=(0.58, 0.60, 0.70),      # gl  Eisen
    dark=(0.76, 0.15, 0.13),       # gd  Glutrot (Flughaut)
    darker=(0.17, 0.15, 0.21),     # gdd Kohle
    belly=(1.0, 0.45, 0.12),       # b   Glutfuge
    belly_dark=(1.0, 0.76, 0.28),  # bd  Messing
    mouth=(0.95, 0.36, 0.30),
    eye=(1.0, 0.50, 0.08),         # am  Glut
)


def eyes(d, k, W, e=1.2, z=0.36, pw=0.13):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def leib(d, Q, n, hip, chest, bevel=1.0, round_role="g", **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), round_role, q["j"])
    return S


def ferse(d):
    """Ferse minimal schmaler: kein Flackern gegen den Lauf."""
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)


def build():
    d = Dino("Bulwarkon", PAL, "Raptor", 0.85)
    Q = [(-5.6, 0, 1.7, 0.42, 0.42), (-4.4, 0, 1.55, 0.62, 0.62), (-3.0, 0, 2.0, 1.05, 1.05), (-1.5, 0, 2.7, 1.8, 1.7), (-0.4, 0, 3.4, 1.9, 1.7),
         (0.7, 0, 4.3, 2.5, 2.1), (1.35, 0, 5.4, 1.35, 1.3), (1.6, 0, 6.4, 1.0, 1.05), (2.2, 0, 7.1, 0.92, 0.95)]
    S = leib(d, Q, 11, 3, 5, bevel=1.2, tails=3, necks=2, ring=None, fin="gl", fin_h=0.35, fin_every=2, belly="b")
    d.remove(lambda p: p.name in ("sf0a", "sf0b", "sf10a", "sf10b"))
    k = dhead(d, (2.3, 0, 6.85), pitch(-4), 1.62, parent=S[-1]["j"], jaw_open=13, skull=(0.98, 0.96, 0.7), snout=(0.9, 0.64, 0.4), bridge=0.6, taper=0.82,
              nose="bump", brow=20, eye=1.1, upper=3, lower=2, fang=1.3, cheek=False, top="gdd", lip="b", under="gl", jaw=(0.94, 0.22))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "hsktop"))
    eyes(d, k, 0.96, 1.25, 0.34, 0.12)
    # runder Helm mit Mittelgrat
    k.box("ha", (0.98, 1.06, 0.36), (0.06, 0, 0.7), "gl")
    k.box("hb", (0.86, 0.8, 0.62), (0.02, 0, 0.72), "gl")
    k.box("hc", (0.5, 1.02, 0.6), (0.0, 0, 0.66), "gl")
    k.box("hr", (0.2, 0.98, 0.16), (0.52, 0, 0.64), "bd")
    for i, (x, z, a, L) in enumerate(((0.52, 0.86, 62, 0.5), (0.24, 1.1, 24, 0.5), (-0.18, 1.12, -14, 0.52), (-0.5, 0.86, -56, 0.56))):
        k.box(f"hg{i}", (L, 0.2 + 0.03 * (i % 2), 0.34), (x, 0, z), "bd", r=pitch(-a if x > 0 else -a))
    for sd, s in SIDES:
        k.box(f"hw{sd}", (0.46, 0.12, 0.6), (-0.22, s * 0.52, 0.24), "gl", r=pitch(-12))
        k.box(f"hn{sd}", (0.17, 0.1, 0.17), (-0.22, s * 0.58, 0.32), "bd", r=pitch(45))
    # Schildflügel
    n0, up = norm((0.80, 0.60, 0.10)), (0, 0, 1)
    t = norm(cross(up, n0))
    t = t if t[1] > 0 else vmul(t, -1)
    h = norm(cross(n0, t))
    h = h if h[2] > 0 else vmul(h, -1)
    C = (2.35, 2.75, 3.05)
    Sh, E = (0.15, 1.1, 5.0), (-1.2, 2.7, 6.9)

    def P(a, b, c=0.0):
        """Punkt auf dem gewölbten Schild: a quer (-1.45..1.45), b hoch, c nach vorne."""
        q = max(0.0, abs(a) - 0.55)
        return vadd(C, vadd(vadd(vmul(t, a), vmul(h, b)), vmul(n0, c - 0.42 * q)))
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        M = lambda p: mirror(p, s)  # noqa: E731
        O1, O2 = P(1.4, 2.35), P(1.4, -0.7)
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(O1))
        d.beam(f"wa{sd}", M(vadd(Sh, (0.1, -0.3, -0.3))), M(E), 0.5, 0.5, "gdd", jw, extend=0.2)
        d.beam(f"wb{sd}", M(E), M(vlerp(O1, P(0.6, 2.4), 0.3)), 0.42, 0.42, "gdd", jw, extend=0.2)
        d.spike(f"wc{sd}", 0.3, 0.9, M(E), M((-0.5, 0.25, 1)), "bd", jw)
        G, R0 = (-2.6, 3.2, 3.9), (-1.7, 0.9, 3.2)
        for i, (A, B, D_) in enumerate(((E, O1, G), (G, O1, O2), (G, O2, R0), (E, G, Sh), (G, R0, Sh))):
            tri(d, f"wm{sd}{i}", M(A), M(B), M(D_), 0.1 + 0.01 * i, "gd", jw)
        d.beam(f"wd{sd}", M(E), M(G), 0.24, 0.24, "gdd", jw, extend=0.1)
        # Platte aus drei Bahnen
        for i, (a0, a1, b0, b1) in enumerate(((-1.4, -0.52, -2.45, 2.3), (-0.55, 0.55, -2.75, 2.75), (0.52, 1.4, -2.45, 2.3))):
            m0, m1 = vlerp(P(a0, b0), P(a1, b0), 0.5), vlerp(P(a0, b1), P(a1, b1), 0.5)
            nn = norm(cross(vsub(P(a1, 0), P(a0, 0)), h))
            nn = nn if dot(nn, n0) > 0 else vmul(nn, -1)
            wd = vlen(vsub(P(a1, 0), P(a0, 0)))
            plate(d, f"sp{sd}{i}", M(m0), M(m1), wd, 0.3 if i == 1 else 0.26, M(nn), "g", jt)
            for q, (b, z) in enumerate(((b0, -1), (b1, 1))):                                    # Messingkanten oben und unten
                d.beam(f"sk{sd}{i}{q}", M(P(a0, b)), M(P(a1, b)), 0.42, 0.28, "bd", jt, up=M(h), extend=0.06)
            o = vmul(nn, 0.17)
            if i == 1:                                                                          # Kreuzmuster
                for q, (x0, y0, x1, y1) in enumerate(((-0.5, -2.5, 0.5, 0.0), (0.5, -2.5, -0.5, 0.0), (-0.5, 0.0, 0.5, 2.5), (0.5, 0.0, -0.5, 2.5))):
                    plate(d, f"gx{sd}{q}", M(vadd(P(x0, y0), o)), M(vadd(P(x1, y1), o)), 0.2, 0.1 + 0.03 * (q % 2), M(nn), "am", jt)
            else:
                x0, x1 = (a0, a1) if i == 0 else (a1, a0)
                for q, (y0, y1) in enumerate(((-1.25, 0.0), (1.25, 0.0), (-1.25, -2.3), (1.25, 2.15))):
                    plate(d, f"gx{sd}{i}{q}", M(vadd(P(x0 * 0.95, y0), o)), M(vadd(P(x1, y1), o)), 0.18, 0.08 + 0.03 * (q % 2), M(nn), "am", jt)
        for i, a in enumerate((-1.42, 1.42)):
            d.beam(f"se{sd}{i}", M(P(a, -2.5)), M(P(a, 2.35)), 0.26, 0.4, "bd", jt, up=M(n0), extend=0.1)
        for i, b in enumerate((-2.5, 0.0, 2.5)):                                                # Nieten
            gem(d, f"sn{sd}{i}", M(P(0, b, 0.2)), M(h), M(n0), 0.52, 0.2, "bd", jt)
    # Beine breit gestellt, kurze Arme
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.1, 0.95, 2.6), (-1.05, 1.3, 1.5), (-0.8, 1.45, 0.18), 1.2, dark="gdd", toes=3, claw=0.3, nail="bd", scale="gl")
        a, b, c = (1.1, 1.05 * s, 3.75), (1.35, 1.3 * s, 2.85), (2.15, 1.0 * s, 2.75)
        d.joint(f"ArmUpper{sd}", "Body", a), d.joint(f"ArmLower{sd}", f"ArmUpper{sd}", b)
        d.beam(f"ar{sd}", a, b, 0.6, 0.66, "g", f"ArmUpper{sd}", extend=0.2)
        d.beam(f"as{sd}", b, c, 0.52, 0.5, "gl", f"ArmLower{sd}", extend=0.2)
        for t_ in (-1, 1):
            d.spike(f"ac{sd}{t_ + 1}", 0.2, 0.42, vadd(c, (0.1, 0.13 * t_, 0)), (1, 0.2 * t_, -0.4), "bd", f"ArmLower{sd}")
        d.box(f"sc{sd}", (1.2, 0.3, 1.0), (0.4, 1.32 * s, 4.75), "gl", rot=mmul(roll(-24 * s), pitch(-25)))
    ferse(d)
    # Eisenkugel mit Glutband
    c = vadd(Q[0][:3], (-0.75, 0, 0.0))
    d.joint("Ball", "Tail3", Q[0][:3])
    ball(d, "ek", c, 0.95, "gl", "Ball")
    d.box("eg", (0.24, 1.98, 1.2), c, "am", "Ball"), d.box("eh", (0.22, 1.2, 1.98), c, "am", "Ball")
    d.box("ei", (0.5, 0.62, 0.62), vadd(c, (0.98, 0, 0)), "bd", "Ball")
    return finish(d, neon=("am",), neon_names=("su",), never=("hau", "lfo", "vfo", "lfe", "ltk", "vtk", "sp", "wm", "wa", "wb", "sb", "gx", "lth", "lsh", "ek", "hha", "hhb"))

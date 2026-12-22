"""Charwool – Hybrid Sootling + Lambflare, Rare. Stämmiger Zweibeiner, der den Kopf zum Rammstoss senkt.

Erkennungsmerkmal: dicke schwarze Wollkapuze um Hals und Schultern, in den Fugen glimmt die Glut. Eng eingerollte Schneckenhörner,
vorne glühend, runde Flügel mit nur zwei Fingern, Wollquaste mit Glutkern am Schwanz.
Gelenke: Neck, Wing/WingTip, ArmUpper/ArmLower, Leg*, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.96, 0.42, 0.22),            # g   Ziegelorange
    light=(1.0, 0.70, 0.26),       # gl  Glutgelb (Flughaut)
    dark=(0.34, 0.30, 0.38),       # gd  Russwolle hell
    darker=(0.20, 0.17, 0.23),     # gdd Russwolle
    belly=(1.0, 0.86, 0.62),       # b   Sand
    belly_dark=(0.80, 0.24, 0.16), # bd  Dunkelrot
    mouth=(0.98, 0.42, 0.42),
    eye=(1.0, 0.66, 0.12),         # am  Glut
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


def build():
    d = Dino("Charwool", PAL, "Raptor", 0.4)
    Q = [(-5.0, 0, 3.7, 0.36, 0.36), (-4.2, 0, 2.75, 0.5, 0.5), (-3.0, 0, 2.5, 0.85, 0.85), (-1.7, 0, 2.8, 1.35, 1.4), (-0.6, 0, 3.05, 1.5, 1.5),
         (0.6, 0, 3.35, 1.7, 1.7), (1.8, 0, 3.4, 1.1, 1.2), (2.95, 0, 3.25, 0.95, 1.0)]
    S = leib(d, Q, 9, 3, 5, bevel=1.25, tails=3, necks=1, ring=None, fin=None)
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su8"))
    k = dhead(d, (3.1, 0, 2.95), pitch(-15), 1.55, parent="Neck", jaw_open=15, skull=(1.0, 0.98, 0.7), snout=(0.85, 0.66, 0.4), bridge=0.6, taper=0.82,
              nose="bump", brow=20, eye=1.25, upper=1, lower=0, fang=1.3, cheek=False, top="bd", lip="bd", under="b", jaw=(0.94, 0.22))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "hsktop"))
    eyes(d, k, 0.98, 1.45, 0.36, 0.12)
    # Schneckenhörner: eng eingerollt an den Schläfen, das vordere Stück glüht
    for sd, s in SIDES:
        # Aussenring aus sieben Stücken, die glühende Spitze sitzt innen
        pts = [k.p((-0.5 + r * math.cos(math.radians(a)), s * y, 0.5 + r * math.sin(math.radians(a))))
               for a, r, y in ((55, 0.6, 0.36), (100, 0.74, 0.74), (150, 0.78, 1.02), (200, 0.78, 1.12), (250, 0.76, 1.12), (300, 0.68, 1.06), (345, 0.52, 1.0), (405, 0.24, 1.0))]
        for i in range(7):
            w = 0.5 - 0.03 * i
            d.beam(f"sh{sd}{i}", pts[i], pts[i + 1], w * 1.15, w * 0.95, "am" if i == 6 else "b", "Head", up=(0, 0.02, 1), extend=0.2)
    # Wollkapuze: drei Ringe aus dicken Wollblöcken, versetzt wie Mauersteine, dazwischen Glut
    for r, (x, z, R, n, w) in enumerate(((0.15, 3.64, 1.32, 8, 0.92), (1.0, 3.7, 1.48, 8, 0.96), (1.72, 3.62, 1.14, 7, 0.84))):
        ax = pitch((4, 0, -4)[r])
        for i in range(n):
            a = 360 * (i + 0.5 * (r % 2)) / n + 90
            f = mmul(ax, roll(a))
            o = mvec(f, (0, 1, 0))
            t = 2 * R * math.tan(math.pi / n)
            d.box(f"wo{r}{i}", (w, 0.66, t * 0.98), vadd((x, 0, z), vmul(o, R + 0.13 * (i % 2))), "gdd" if (i + r) % 2 else "gd", "Body" if r < 2 else "Neck",
                  rot=mmul(f, yaw((9, 0, -9)[r])))
        for i in range(2):
            d.box(f"gl{r}{i}", (0.86, R * (1.05, 1.62, 1.15)[r], R * (1.05, 1.62, 1.15)[r]), (x, 0, z), "am", "Body" if r < 2 else "Neck", rot=mmul(ax, roll(45 * i)))
    # runde Flügel mit zwei Fingern
    nr = norm((0.66, 0.6, 0.2))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    u = fit((-0.1, 0.55, 1.0))
    v = cross(nr, u)
    v = v if v[0] < 0 else vmul(v, -1)
    Sh, W = (-0.35, 0.9, 4.1), (-0.7, 2.3, 5.4)
    A = [-14, 22, 58, 94, 130, 166]
    E_ = [vadd(W, vadd(vmul(u, 2.75 * math.cos(math.radians(a))), vmul(v, 2.75 * math.sin(math.radians(a))))) for a in A]
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        M = lambda p: mirror(p, s)  # noqa: E731
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(vadd(Sh, (0.05, -0.3, -0.35))), M(W), 0.42, 0.42, "gdd", jw, extend=0.2)
        for i in range(5):
            tri(d, f"wm{sd}{i}", M(W), M(E_[i]), M(E_[i + 1]), 0.09, "gl", jt)
        tri(d, f"wn{sd}", M(Sh), M(W), M(E_[5]), 0.12, "gl", jw)
        for i, e in enumerate((E_[0], E_[3])):
            e = vadd(W, vmul(vsub(e, W), 1.08))
            d.beam(f"wf{sd}{i}", M(W), M(e), 0.24, 0.24, "gdd", jt, extend=0.1)
        d.box(f"wk{sd}", (0.46,) * 3, M(W), "bd", jt, rot=rot(roll(45), pitch(35)))
    # kräftige Beine, kurze Arme
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.25, 0.72, 2.75), (-1.2, 0.95, 1.6), (-1.0, 1.05, 0.17), 1.0, dark="bd", toes=2, claw=0.34)
        a, b, c = (0.9, 0.95 * s, 2.6), (1.0, 1.25 * s, 1.9), (1.6, 1.15 * s, 1.75)
        d.joint(f"ArmUpper{sd}", "Body", a), d.joint(f"ArmLower{sd}", f"ArmUpper{sd}", b)
        d.beam(f"ar{sd}", a, b, 0.46, 0.5, "g", f"ArmUpper{sd}", extend=0.2)
        d.beam(f"as{sd}", b, c, 0.42, 0.4, "bd", f"ArmLower{sd}", extend=0.2)
        for t in (-1, 1):
            d.spike(f"ac{sd}{t + 1}", 0.17, 0.36, vadd(c, (0.08, 0.11 * t, 0)), (1, 0.2 * t, -0.35), "w", f"ArmLower{sd}")
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)
    # Wollquaste mit Glutkern
    c = vadd(Q[0][:3], (-0.1, 0, 0.45))
    d.box("qk", (0.95, 0.95, 0.95), c, "am", "Tail3", rot=pitch(20))
    for i, o in enumerate(((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1))):
        o = mvec(pitch(20), o)
        d.add(f"qw{i}", "box", (0.78, 0.78, 0.4), vadd(c, vmul(o, 0.56)), rot_to_dir(o), "gdd" if i < 4 else "gd", "Tail3")
    blade(d, "qf", vadd(c, (-0.05, 0, 0.6)), vadd(c, (-0.3, 0, 1.45)), 0.55, (0, 1, 0), 0.3, "am", "Tail3")
    return finish(d, never=("hau", "lfo", "vfo", "lfe", "ltk", "vtk", "wo", "wm", "wn", "sh", "sb", "lth", "lsh", "qw"))

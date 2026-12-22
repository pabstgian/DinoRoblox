"""Snowhoot – Hybrid Noctilune + Snowbun, Epic. Eulen-Drache, der aufrecht und rund im Schnee sitzt.

Erkennungsmerkmal: riesiges herzförmiges Gesicht mit zwei leuchtenden Mondaugen und Federohren. Runde Flügel aus breiten weissen
Federn mit blauen Punkten, dazu ein runder getupfter Schwanzfächer. Schnauze, Krallen und Schuppenbrust bleiben Drache.
Gelenke: Neck, Head (dreht sich), Ear L/R, Wing/WingTip, LegUpper/Foot, Tail1, Tail2 (Fächer).
"""
from dragons._bausteine import *

PAL = palette(
    (0.93, 0.96, 1.0),             # g   Schneeweiss
    light=(0.62, 0.84, 1.0),       # gl  Eisblau
    dark=(0.20, 0.50, 0.96),       # gd  Blau (Tupfen)
    darker=(0.13, 0.22, 0.56),     # gdd Nachtblau (Herzrand, Krallen)
    belly=(1.0, 1.0, 1.0),         # b   Reinweiss
    belly_dark=(0.80, 0.78, 1.0),  # bd  Flieder
    mouth=(0.98, 0.46, 0.62),
    eye=(1.0, 0.86, 0.26),         # am  Vollmond
)


def polar(nr):
    """Flügelebene der linken Seite mit Normale nr: f(o, Winkel, r), Winkel 0 = oben, 90 = nach aussen/hinten, 180 = unten."""
    nr = norm(nr)
    e1 = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
    e2 = cross(e1, nr)

    def f(o, a, r, up=0.0):
        a = math.radians(a)
        return vadd(vadd(o, vmul(nr, up)), vadd(vmul(e1, r * math.cos(a)), vmul(e2, r * math.sin(a))))
    return f, nr

def scheibe(d, name, c, n, r, th, role, j, k=4, spin=0.0):
    """Runde Scheibe mit Normale n aus k gedrehten Quadern (3 = Sechseck, 4 = Achteck)."""
    n = norm(n)
    up = norm(vsub((0, 0, 1), vmul(n, n[2]))) if abs(n[2]) < 0.95 else (1, 0, 0)
    R0 = cols(up, cross(n, up), n)
    for i in range(k):
        d.add(f"{name}{i}", "box", (r * 2, r * 2 * math.tan(math.pi / (2 * k)), th), c, mmul(R0, yaw(180 / k * i + spin)), role, j)


def build():
    d = Dino("Snowhoot", PAL, "Avian", 0.66)
    d.joint("Body", "Root", (-0.2, 0, 2.2))
    for i, (x, z, w, h) in enumerate(((-0.35, 0.6, 3.2, 0.9), (-0.35, 1.35, 4.15, 1.0), (-0.3, 2.3, 4.55, 1.15), (-0.2, 3.25, 4.1, 1.05), (-0.05, 4.1, 3.2, 0.95))):
        for q, (a, b, c) in enumerate(((1.0, 0.58, 1.0), (0.58, 1.0, 0.96), (0.83, 0.83, 1.05))):   # runder Leib aus fünf Ringen
            d.box(f"bk{i}{q}", (w * a, w * b, h * c), (x, 0, z), "g")
    d.joint("Neck", "Body", (0.05, 0, 4.4))
    d.box("nk", (1.8, 2.0, 0.9), (0.1, 0, 4.85), "g", "Neck")
    d.box("nl", (2.1, 2.3, 0.34), (0.1, 0, 4.72), "gl", "Neck")
    # Schuppenbrust: drei versetzte Reihen
    for r, (z, x, n, y) in enumerate(((4.0, 1.62, 3, 0.86), (3.1, 1.96, 4, 0.8), (2.2, 2.04, 3, 0.86))):
        for i in range(n):
            q = (i - (n - 1) / 2) * y
            a = vadd((x, q, z), (-0.14 * abs(q), 0, 0.3))
            blade(d, f"bf{r}{i}", a, vadd(a, (0.12, 0, -0.95)), 0.92, norm((1, 0.25 * q, 0.12)), 0.3 + 0.03 * (i % 2), ("gl", "gd", "gl")[r], "Body")
    # Kopf
    k = dhead(d, (0.0, 0, 5.15), pitch(-2), 1.35, parent="Neck", jaw_open=11, skull=(1.05, 1.62, 1.35), snout=(1.0, 0.66, 0.46), bridge=0, taper=0.74,
              nose="bump", brow=None, upper=2, lower=1, fang=1.3, cheek=False, top="gl", lip="gdd", under="b", pivot=(0.1, 0, 5.0))
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh") or p.name in ("hju", "hroof"))
    # Herzgesicht: zwei nach aussen gedrehte Hälften, je ein Kreis und ein Dreieck, dunkler Rand und helle Fläche
    x1, zc = k.a["x1"], 0.66
    for sd, s in SIDES:
        g = math.radians(21)
        n, t = (math.cos(g), s * math.sin(g), 0), (-math.sin(g), s * math.cos(g), 0)
        pt = lambda a, z, up: k.p(vadd((x1 + 0.16, 0, zc), vadd(vadd(vmul(t, a), (0, 0, z)), vmul(n, up))))  # noqa: E731
        N = k.dir(n)
        for e, (h, th, up, r) in enumerate(((1.0, 0.24, -0.06, "gdd"), (0.85, 0.24, 0.03, "b"))):
            z0 = 0.02 * e
            tri(d, f"hz{e}{sd}", pt(-0.02, -h * 1.12 + z0, up), pt(h, z0, up), pt(-0.02, h * 0.95, up), th * 1.35, r, "Head")
            scheibe(d, f"hy{e}{sd}", pt(0.5, 0.5, up), N, 1.35 * (0.707 if e == 0 else 0.6), th * 1.35 + 0.02, r, "Head", 4 if e == 0 else 3)
        scheibe(d, f"ha{sd}", pt(0.5, 0.42, 0.10), N, 0.62, 0.50, "am", "Head", 4)
        scheibe(d, f"hb{sd}", pt(0.46, 0.40, 0.13), N, 0.33, 0.54, "k", "Head", 3)
        d.box(f"hc{sd}", (0.58, 0.17, 0.17), pt(0.54, 0.54, 0.13), "w", "Head", cols(N, norm(k.dir(t)), k.dir((0, 0, 1))))
        # Lid wie eine Mondsichel, etwas böse
        plate(d, f"hl{sd}", pt(0.10, 0.62, 0.17), pt(0.98, 0.98, 0.17), 0.24, 0.5, N, "gd", "Head")
        # Federohren
        j = d.joint(f"Ear{sd}", "Head", k.p((0.25, s * 0.6, 1.25)))
        k2 = [k.p(p) for p in ((0.35, s * 0.56, 1.2), (-0.15, s * 1.25, 2.5), (0.2, s * 0.66, 1.2), (-0.05, s * 1.1, 2.2))]
        nn = k.dir((0.9, -0.2 * s, 0.35))
        blade(d, f"ea{sd}", k2[0], k2[1], 1.15, nn, 0.26, "g", j)
        blade(d, f"eb{sd}", vadd(k2[2], vmul(nn, 0.16)), vadd(k2[3], vmul(nn, 0.2)), 0.74, nn, 0.24, "gd", j)
    # Flügel: runder Fächer aus breiten Federn mit Punkten
    f, nr = polar((0.7, 0.62, 0.16))
    Sh, W = (-0.3, 1.5, 4.15), (-0.6, 2.4, 4.75)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        n = M(nr)
        up = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(vadd(Sh, (0.1, -0.5, -0.3))), M(W), 0.8, 0.8, "gl", jw, extend=0.2)
        for i in range(6):
            a, u = 14 + 28 * i, 0.05 * i
            j = jt if i < 4 else jw
            L = (3.5, 3.75, 3.85, 3.8, 3.6, 3.3, 2.9)[i]
            A = [f(W, a, L * q, u) for q in (0.0, 0.84, 0.99)]
            plate(d, f"wf{sd}{i}", M(A[0]), M(A[1]), 1.6, 0.14, n, ("b", "bd")[i % 2], j)
            plate(d, f"wg{sd}{i}", M(vlerp(A[1], A[2], -0.05)), M(A[2]), 1.0, 0.17, n, "gl", j)
            for q in ((0.70, 0.42) if i % 2 == 0 else (0.56,)):
                R0 = cols(norm(vsub(M(A[2]), M(A[0]))), cross(n, norm(vsub(M(A[2]), M(A[0])))), n)
                d.add(f"wp{sd}{i}{int(q * 100)}", "box", (0.48, 0.48, 0.32), M(f(W, a, L * q, u)), R0, "gd", j)
        d.box(f"wk{sd}", (0.72,) * 3, M(vadd(W, vmul(nr, 0.12))), "gd", jt, rot=rot(roll(45), pitch(35)))
        for i, (x, z, w) in enumerate(((-0.75, 3.3, 4.1), (-0.05, 2.5, 4.55), (-0.3, 1.4, 4.15))):   # Tupfen an den Flanken
            d.box(f"fd{sd}{i}", (0.5, 0.2, 0.5), (x, s * w / 2, z), "gd")
        # Füsse schauen unter dem Bauch hervor
        d.joint(f"LegUpper{sd}", "Body", (0.3, 0.95 * s, 1.5)), d.joint(f"Foot{sd}", f"LegUpper{sd}", (0.8, 1.05 * s, 0.6))
        d.box(f"lt{sd}", (1.5, 0.95, 1.4), (1.0, 1.25 * s, 1.0), "g", f"LegUpper{sd}", rot=pitch(18))
        d.box(f"lf{sd}", (1.3, 1.02, 0.44), (1.5, 1.15 * s, 0.26), "gl", f"Foot{sd}")
        for t in (-1, 0, 1):
            d.box(f"lz{sd}{t + 1}", (0.6, 0.3, 0.34), (2.25, (1.15 + 0.36 * t) * s, 0.2), "gl", f"Foot{sd}")
            d.spike(f"lc{sd}{t + 1}", 0.28, 0.6, (2.54, (1.15 + 0.36 * t) * s, 0.17), (1, 0, -0.18), "gdd", f"Foot{sd}")
    # Schwanz: kurzer Ansatz, runder Fächer mit Tupfen
    d.joint("Tail1", "Body", (-1.7, 0, 1.5)), d.joint("Tail2", "Tail1", (-2.7, 0, 1.55))
    d.beam("ta", (-1.9, 0, 1.6), (-3.4, 0, 1.45), 1.1, 1.1, "g", "Tail1", extend=0.2)
    e, b = (-3.3, 0, 1.6), norm((-0.82, 0, 0.57))
    n = norm((0.5, -0.8, 0.45))
    n = norm(vsub(n, vmul(b, dot(n, b))))
    c = cross(b, n)
    for i in range(5):
        a = math.radians(-64 + 32 * i)
        v = vadd(vmul(b, math.cos(a)), vmul(c, math.sin(a)))
        o = vadd(e, vmul(n, 0.05 * abs(i - 2)))
        plate(d, f"tf{i}", o, vadd(o, vmul(v, 2.1)), 1.22, 0.15, n, ("b", "bd")[i % 2], "Tail2")
        plate(d, f"tg{i}", vadd(o, vmul(v, 2.0)), vadd(o, vmul(v, 2.5)), 0.8, 0.17, n, "gl", "Tail2")
        d.add(f"tp{i}", "box", (0.44, 0.44, 0.25), vadd(o, vmul(v, 1.5)), cols(v, cross(n, v), n), "gd", "Tail2")
    for i, z in enumerate((3.9, 3.1)):                           # Rückenzacken
        blade(d, f"rz{i}", (-1.7 - 0.5 * i, 0, z), (-2.5 - 0.5 * i, 0, z + 0.75), 0.8, (0, 1, 0), 0.24, "gd")
    return finish(d, keep=152, never=("wf", "wg", "hz", "hy", "ha", "hb", "hc", "hl", "hsk", "hsn", "tf", "bk", "e", "lt", "lf"))

"""Zapmaw – Hybrid Cindermaw + Sparkdrake, Epic. Fast nur Maul: kurzer Leib, stämmige Beine, der Unterkiefer schleift fast am Boden.

Erkennungsmerkmal: Riesenmaul (Cindermaw) mit langen Zähnen, zwischen denen neongelbe Blitze springen. Gabelblitz-Hörner und Flügel
aus lauter Blitzen (Sparkdrake), der Schwanz ist ein Kabel mit Stecker und zwei Zinken.
Gelenke: Neck, Wing/WingTip, Leg*/Front*, Tail1..2, Plug (Stecker), Spark (Blitze im Maul, am Head).
"""
from dragons._bausteine import *

PAL = palette(
    (0.25, 0.24, 0.33),            # g   Schwarz
    light=(1.0, 0.93, 0.25),       # gl  Gelb
    dark=(0.42, 0.41, 0.54),       # gd  Anthrazit hell
    darker=(0.12, 0.11, 0.17),     # gdd Tiefschwarz
    belly=(1.0, 0.80, 0.10),       # b   Sattgelb
    belly_dark=(0.80, 0.84, 0.94), # bd  Metall
    mouth=(1.0, 0.46, 0.14),       # p   Glut (Cindermaw)
    mouth_dark=(0.52, 0.10, 0.12),
    teeth=(1.0, 0.99, 0.90),
    eye=(1.0, 0.96, 0.20),         # am  Neongelb
)


def leib(d, Q, n, hip, chest, bevel=1.0, frole="g", **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), frole, q["j"])
    return S


def eyes(d, k, W, e=1.2, z=0.36, pw=0.11):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.2 * e), (x + 0.065 - 0.1 * e, s * (y + 0.07 - 0.045 * e), z), "k")


def ebene(nr, u, w):
    """Flügelebene mit Normale nr (links). v(g) = Richtung: 0 Grad = u (hoch), 90 Grad = w (nach hinten), alles in der Ebene."""
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    u, w = fit(u), fit(w)
    w = norm(vsub(w, vmul(u, dot(u, w))))
    return lambda g: vadd(vmul(u, math.cos(math.radians(g))), vmul(w, math.sin(math.radians(g))))


def ferse(d):
    """Ferse minimal schmaler: kein Flackern gegen den Lauf."""
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)


def blitz(d, name, a, v, n, L, W, th, j, role="am", flip=1):
    """Blitz-Zeichen: zwei versetzte Zacken (4 Teile)."""
    side = vmul(norm(cross(n, v)), flip)
    at = lambda x, y: vadd(a, vadd(vmul(v, x * L), vmul(side, y * W)))  # noqa: E731
    tri(d, name + "a", at(0, -0.3), at(0.08, 0.42), at(0.62, 0.0), th, role, j)
    tri(d, name + "b", at(0.36, -0.42), at(0.5, 0.34), at(1.0, -0.12), th + 0.03, role, j)


def zick(d, name, P, w, role, j):
    """Zickzack-Strahl entlang P, wird dünner."""
    for i in range(len(P) - 1):
        q = w * (1 - 0.35 * i / max(1, len(P) - 2))
        d.beam(f"{name}{i}", P[i], P[i + 1], q, q, role, j, extend=q * 0.6)


def build():
    d = Dino("Zapmaw", PAL, "Ceratopsian", 0.6)
    Q = [(-4.3, 0, 3.75, 0.42, 0.42), (-3.8, 0, 2.95, 0.55, 0.55), (-2.8, 0, 2.55, 0.95, 0.95), (-1.8, 0, 2.55, 1.7, 1.7), (-0.8, 0, 2.7, 1.75, 1.7), (0.2, 0, 3.05, 2.1, 2.1),
         (0.95, 0, 3.55, 1.8, 1.8), (1.5, 0, 3.85, 1.7, 1.6)]
    S = leib(d, Q, 9, 3, 6, tails=2, necks=1, ring=None, fin=None, belly=None)
    W = 1.2
    k = dhead(d, (1.55, 0, 3.0), pitch(13), 2.45, parent=S[-1]["j"], jaw_open=42, skull=(0.86, W, 0.66), snout=(0.9, 0.96, 0.36), bridge=0.8, taper=0.9,
              nose="bump", brow=12, eye=1.15, upper=0, lower=0, jaw=(1.1, 0.26), top="gdd", lip="b", under="b", cheek=False)
    d.remove(lambda q: q.name in ("hroof", "hbrt", "hto", "hjb"))
    eyes(d, k, W, 1.25, 0.4, 0.155)
    xe = k.a["xe"]
    k.box("rf", (1.35, 0.85, 0.1), (xe - 0.76, 0, -0.03), "p")
    k.box("rk", (0.2, 0.8, 0.36), (0.13, 0, -0.19), "pd")
    k.box("zu", (0.95, 0.44, 0.1), (0.62, 0, 0.06), "p", jaw=True)
    # Zähne: oben und unten versetzt, unten riesige Hauer
    for sd, s in SIDES:
        for i, (x, L) in enumerate(((0.42, 0.36), (0.78, 0.44), (1.12, 0.36))):
            k.blade(f"zo{sd}{i}", (x, s * 0.47, 0.04), (x + 0.05, s * 0.5, -L), 0.27, (0, 1, 0.1 * s), 0.12, "w")
        for i, (x, L) in enumerate(((0.6, 0.36), (0.98, 0.4))):
            k.blade(f"zu{sd}{i}", (x, s * 0.42, -0.06), (x + 0.06, s * 0.49, L), 0.26, (0, 1, 0.1 * s), 0.12, "w", jaw=True)
        k.blade(f"zv{sd}", (xe - 0.05, s * 0.3, 0.05), (xe + 0.05, s * 0.32, -0.42), 0.27, (1, 0, 0.2), 0.12, "w")
        k.blade(f"zw{sd}", (xe + 0.08, s * 0.34, -0.06), (xe + 0.26, s * 0.46, 0.7), 0.3, (1, 0.6 * s, -0.3), 0.15, "w", jaw=True)
    # Blitze springen zwischen den Zähnen
    d.joint("Spark", "Head", k.p((0.6, 0, -0.3)))
    for i, (x, y, jx) in enumerate(((0.98, 0.5, 0.82), (0.98, -0.5, 0.82), (xe + 0.04, 0.0, xe + 0.06))):
        a, b = k.p((x, y, -0.18)), k.p((jx, y * 0.94, 0.1), True)
        m = vsub(b, a)
        o = (0.42, 0, 0.0) if y else (0.0, 0.42, 0)
        zick(d, f"zb{i}", [a, vadd(vadd(a, vmul(m, 0.4)), o), vadd(vadd(a, vmul(m, 0.55)), vmul(o, -0.8)), b], 0.17, "am", "Spark")
    # Gabelblitz-Hörner
    for sd, s in SIDES:
        P = [k.p(q) for q in ((-0.1, s * 0.4, 0.58), (-0.3, s * 0.62, 0.95), (-0.12, s * 0.66, 1.05), (-0.36, s * 0.86, 1.5))]
        zick(d, f"ho{sd}", P, 0.4, "am", "Head")
        d.spike(f"hp{sd}", 0.26, 0.75, P[3], norm(vsub(P[3], P[2])), "am", "Head")
        g = [P[1], k.p((-0.66, s * 0.72, 1.12))]
        zick(d, f"hg{sd}", g, 0.3, "am", "Head")
        d.spike(f"hr{sd}", 0.24, 0.7, g[1], norm(vadd(vsub(g[1], g[0]), (0, 0, 0.35))), "am", "Head")
    # Flügel aus Blitzen
    nr = norm((0.66, 0.6, 0.2))
    v = ebene(nr, (-0.2, 0.5, 1.0), (-1.0, 0.65, 0.0))
    A, E, H = (-0.2, 0.95, 3.95), (-0.75, 1.75, 4.75), (-0.6, 2.4, 5.6)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731,B023
        n = M(nr)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(A)), d.joint(jt, jw, M(H))
        d.beam(f"wa{sd}0", M(A), M(E), 0.46, 0.46, "gd", jw, extend=0.3)
        d.beam(f"wa{sd}1", M(E), M(H), 0.4, 0.4, "gd", jw, extend=0.25)
        G = ((2, H, 3.7), (34, H, 3.9), (66, H, 3.5), (96, vlerp(H, E, 0.9), 2.9))
        for i, (g, p, L) in enumerate(G):
            c = vadd(p, vmul(nr, 0.05 * i))
            blitz(d, f"wb{sd}{i}", M(c), M(v(g)), n, L, 1.25, 0.14, jt if i < 3 else jw, "am" if i % 2 == 0 else "b", s)
            if i:                                                 # schwarze Haut mit Zacken dahinter
                g0, p0, L0 = G[i - 1]
                q = vmul(nr, -0.06 - 0.02 * i)
                tri(d, f"wm{sd}{i}", M(vadd(p, q)), M(vadd(vadd(p0, vmul(v(g0), L0 * 0.72)), q)), M(vadd(vadd(p, vmul(v(g), L * 0.72)), q)), 0.08, "g", jt if i < 3 else jw)
        tri(d, f"wn{sd}", M(E), M(vadd(G[3][1], vmul(v(96), 2.0))), M((-1.5, 0.8, 3.5)), 0.08, "g", jw)
        tri(d, f"wo{sd}", M(E), M((-1.5, 0.8, 3.5)), M(A), 0.08, "g", jw)
    # stämmige Beine
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.9, 0.85, 2.3), (-1.9, 1.1, 1.3), (-1.95, 1.2, 0.17), 1.05, dark="gdd", nail="gl", claw=0.32, scale="b", toes=2)
        drake_leg(d, sd, s, (0.0, 1.0, 2.5), (0.0, 1.3, 1.35), (0.1, 1.42, 0.17), 1.0, ("FrontUpper", "FrontLower", "FrontFoot"), dark="gdd", nail="gl", claw=0.32,
                  scale="b", toes=2, pre="v", front=True)
    ferse(d)
    # Stecker
    e = Q[0][:3]
    u = norm(vsub(e, Q[1][:3]))
    u = norm(vadd(u, (0.1, 0, 0.3)))
    d.joint("Plug", S[0]["j"], e)
    d.beam("pa", vadd(e, vmul(u, -0.1)), vadd(e, vmul(u, 0.3)), 0.72, 0.72, "gd", "Plug")
    d.beam("pb", vadd(e, vmul(u, 0.25)), vadd(e, vmul(u, 1.15)), 1.3, 0.9, "b", "Plug")
    d.beam("pc", vadd(e, vmul(u, 0.85)), vadd(e, vmul(u, 1.25)), 1.42, 1.02, "gdd", "Plug")
    for sd, s in SIDES:
        a = vadd(e, vadd(vmul(u, 1.2), (0, 0.36 * s, 0)))
        d.beam(f"pz{sd}", a, vadd(a, vmul(u, 0.85)), 0.2, 0.42, "bd", "Plug")
    return finish(d, neon_names=("wb",), never=("ltk", "vtk", "hsk", "hsn", "hbr", "hjw", "wa", "wb", "wm", "wn", "wo", "zb", "hho", "hhp", "sb", "p", "hz"))

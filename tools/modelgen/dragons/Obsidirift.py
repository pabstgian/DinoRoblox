"""Obsidirift – Hybrid Obsidianth + Fissuron, Mythic. Bricht senkrecht aus einem Bodenriss, die Klauen stützen sich auf den Rand.

Erkennungsmerkmal: glühender Bodenriss aus schrägen Schollen, darin verschwindet der Leib. Zwei zackige Flügel aus Felssplittern mit
Magenta-Glut dazwischen, sechs Obsidiandornen als Krone nach hinten, Glutrisse am Leib (Fissuron), Obsidianhaut (Obsidianth).
Gelenke: Neck..Neck3, Wing/WingTip, ArmUpper/ArmLower/Hand, Tail1 (Leib im Riss), Rift (Schollen, bleiben am Boden).
"""
from dragons._bausteine import *

PAL = palette(
    (0.23, 0.20, 0.31),            # g   Obsidian
    light=(0.58, 0.52, 0.76),      # gl  Glanzkante
    dark=(0.36, 0.31, 0.48),       # gd  Obsidian hell
    darker=(0.11, 0.09, 0.16),     # gdd Tiefschwarz
    belly=(0.98, 0.42, 0.78),      # b   Rosaglut
    belly_dark=(0.66, 0.08, 0.46), # bd  dunkles Magenta
    mouth=(1.0, 0.32, 0.66),
    mouth_dark=(0.48, 0.03, 0.30),
    teeth=(1.0, 0.92, 0.98),
    eye=(1.0, 0.14, 0.66),         # am  Magenta-Glut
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


def splitter(d, name, a, v, n, L, W, j, bow=0.35):
    """Felssplitter: glühende Fläche hinten, davor zwei dunkle Facetten (6 Teile), Spitze schief gebrochen."""
    side = norm(cross(n, v))
    P = lambda x, y, q=0.0: vadd(a, vadd(vadd(vmul(v, x * L), vmul(side, y * W)), vmul(n, q)))  # noqa: E731
    tri(d, name + "g", P(-0.02, 0), P(0.42, 0.62), P(1.0, 0.0), 0.08, "am", j)
    tri(d, name + "a", P(0.0, -0.08, 0.05), P(bow, 0.46, 0.05), P(0.93, 0.0, 0.05), 0.12, "gd", j)
    tri(d, name + "b", P(0.0, -0.08, 0.05), P(bow + 0.12, -0.42, 0.05), P(0.93, 0.0, 0.05), 0.15, "gdd", j)


def build():
    d = Dino("Obsidirift", PAL, "Other", 0.7)
    Q = [(-0.75, 0, 0.1, 1.9, 1.9), (-0.75, 0, 1.3, 1.75, 1.7), (-0.7, 0, 2.8, 1.45, 1.35), (-0.15, 0, 4.4, 2.1, 2.0), (0.75, 0, 5.75, 1.6, 1.6), (1.1, 0, 7.1, 1.15, 1.2),
         (1.2, 0, 8.3, 0.98, 1.02), (2.1, 0, 9.15, 0.9, 0.92)]
    S = leib(d, Q, 11, 1, 4, tails=1, necks=3, ring=None, fin=None, belly="bd", up=(-1, 0, 0.45))
    for i, q in enumerate(S):
        blade(d, f"za{i}", q["at"](0.1, 0, q["h"] * 0.42), q["at"](-0.35, 0, q["h"] * 0.5 + 0.75), 0.75, q["y"], 0.24, "gl" if i % 2 == 0 else "gd", q["j"])
        if 2 <= i <= 6:                                          # Glutrisse an den Flanken
            e = 0.22 * (1 if i % 2 else -1)
            wd = q["w"] * (0.58 if q["w"] > 1.0 else 0.5) + 0.03
            for sd, s in SIDES:
                d.beam(f"ri{i}{sd}", q["at"](-q["L"] * 0.5, s * wd, -e), q["at"](q["L"] * 0.5, s * wd, e), 0.1, 0.16, "am", q["j"], up=q["y"], extend=0.06)
    k = dhead(d, (2.3, 0, 8.8), pitch(-10), 1.62, parent=S[-1]["j"], jaw_open=22, skull=(0.95, 0.92, 0.64), snout=(1.0, 0.62, 0.36), bridge=0.75, taper=0.8,
              nose="bump", brow=24, eye=1.2, upper=3, lower=2, fang=1.5, top="gd", lip="am", under="bd", cheek=False)
    d.remove(lambda q: q.name in ("hroof", "hju", "hsktop", "hbrt", "hto", "su0", "rb0", "za0a", "za0b", "hnosL", "hnosR"))
    k.box("zg", (0.8, 0.3, 0.08), (0.7, 0, 0.05), "p", jaw=True)
    eyes(d, k, 0.92, 1.25, 0.38, 0.1)
    # Krone: sechs Obsidiandornen nach hinten
    for i, (y, z, L) in enumerate(((0.2, 0.62, 2.0), (0.42, 0.5, 1.75), (0.5, 0.2, 1.35))):
        for sd, s in SIDES:
            v = norm((-1.0, s * (0.16 + 0.3 * i), 0.75 - 0.36 * i))
            k.blade(f"kd{i}{sd}", (-0.05, s * y, z), vadd((-0.05, s * y, z), vmul(v, L)), 0.46, (0.35, s * (0.9 - 0.2 * i), 0.45), 0.2, ("gl", "gd", "gl")[i])
            k.blade(f"ke{i}{sd}", (0.0, s * y * 0.94, z - 0.02), vadd((-0.05, s * y, z), vmul(v, L * 0.5)), 0.52, (0.35, s * (0.9 - 0.2 * i), 0.45), 0.3, "am")
    # Splitterflügel
    nr = norm((0.66, 0.62, 0.2))
    v = ebene(nr, (-0.2, 0.45, 1.0), (-1.0, 0.75, 0.0))
    A, E, W = (-0.55, 0.9, 5.3), (-1.35, 2.1, 6.4), (-1.1, 3.1, 7.7)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731,B023
        n = M(nr)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(A)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}0", M(A), M(E), 0.6, 0.6, "g", jw, extend=0.3)
        d.beam(f"wa{sd}1", M(E), M(W), 0.5, 0.5, "gd", jw, extend=0.25)
        G = ((-4, W, 4.9, 1.5), (24, W, 4.1, 1.5), (50, W, 4.9, 1.6), (77, W, 3.7, 1.5), (100, vlerp(W, E, 0.7), 4.0, 1.5), (122, vlerp(E, A, 0.2), 3.1, 1.3))
        for i, (g, p, L, wd) in enumerate(G):
            splitter(d, f"ws{sd}{i}", M(vadd(p, vmul(nr, 0.06 * i))), M(v(g)), n, L, wd * s, jt if i < 4 else jw)
        for i in range(5):                                       # Glutgrund schliesst die Fläche
            (g0, p0, L0, _), (g1, p1, L1, _) = G[i], G[i + 1]
            o = vmul(nr, -0.08 - 0.015 * i)
            tri(d, f"wg{sd}{i}", M(vadd(p1, o)), M(vadd(vadd(p0, vmul(v(g0), L0 * 0.5)), o)), M(vadd(vadd(p1, vmul(v(g1), L1 * 0.5)), o)), 0.08, "bd", jt if i < 3 else jw)
    # Arme stützen sich auf den Rand
    for sd, s in SIDES:
        H, K, F = (0.35, 1.0 * s, 4.75), (0.55, 2.15 * s, 3.05), (2.3, 2.1 * s, 1.35)
        ju, jl, jf = f"ArmUpper{sd}", f"ArmLower{sd}", f"Hand{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
        d.beam(f"at{sd}", H, K, 0.85, 1.0, "g", ju, up=(1, 0, 0), extend=0.45)
        d.beam(f"as{sd}", K, F, 0.68, 0.72, "g", jl, extend=0.3)
        gem(d, f"ag{sd}", vadd(vlerp(H, K, 0.25), (0.0, 0.42 * s, 0.25)), (0, 0, 1), (0, s, 0.5), 0.75, 0.3, "am", ju)
        d.box(f"af{sd}", (0.85, 0.95, 0.42), vadd(F, (0.2, 0, -0.05)), "gdd", jf, rot=pitch(-14))
        for i in (-1, 0, 1):
            a = vadd(F, (0.55, 0.3 * i, -0.12))
            b = vadd(a, (0.42, 0.1 * i, -0.18))
            d.beam(f"an{sd}{i + 1}", a, b, 0.27, 0.27, "gd", jf, extend=0.06)
            d.spike(f"ac{sd}{i + 1}", 0.26, 0.6, b, (0.75, 0.12 * i, -0.65), "w", jf)
    # Bodenriss: Glutkern, darüber nach aussen gekippte Schollen mit leuchtenden Spalten
    d.joint("Rift", "Root", (0, 0, 0))
    for i, (x, y, l, w, h, a) in enumerate(((-0.2, 0, 4.1, 3.3, 0.9, 0), (-0.2, 0, 3.2, 3.2, 1.0, 45), (3.1, 0.5, 3.4, 0.9, 0.34, 17), (-3.6, -0.5, 3.2, 0.9, 0.3, 14))):
        d.box(f"gl{i}", (l, w, h), (x, y, h / 2 + 0.03), "am", "Rift", rot=yaw(a))
    SL = ((40, 1.95, 2.3, 1.15), (76, 1.9, 1.9, 1.6), (110, 1.8, 2.2, 1.1), (145, 2.1, 2.0, 1.7), (215, 1.9, 2.3, 1.2), (250, 2.0, 1.9, 1.6), (285, 1.8, 2.2, 1.1), (320, 1.95, 2.1, 1.45))
    for i, (g, w, l, h) in enumerate(SL):                          # Keile: innen Bruchkante, aussen flach auslaufend
        a = math.radians(g)
        r = 1.75 + l / 2
        c = (-0.2 + math.cos(a) * (r + 0.15), math.sin(a) * (r - 0.15), h / 2)
        d.add(f"so{i}", "wedge", (l, w, h), c, yaw(g + (7 if i % 2 else -6)), "gd" if i % 2 else "g", "Rift")
    for i, (g, r, L, ro) in enumerate(((95, 1.95, 1.9, "gl"), (182, 2.2, 1.7, "b"), (266, 1.95, 1.9, "gl"))):       # stehende Splitter
        a = math.radians(g)
        o = (math.cos(a), math.sin(a), 0)
        p = (-0.2 + o[0] * r, o[1] * r, 0.3)
        blade(d, f"sk{i}", p, vadd(p, vmul(norm(vadd(vmul(o, 0.55), (0, 0, 1))), L)), 1.0, o, 0.4, ro, "Rift")
    for i, (x, y, a) in enumerate(((3.2, 0.5, 17), (-3.7, -0.5, 14))):   # der Riss läuft weiter: Ränder links und rechts
        for t in (-1, 1):
            o = mvec(yaw(a), (0.1 * t, 0.72 * t, 0))
            d.box(f"sr{i}{t + 1}", (3.0, 0.75, 0.62), (x + o[0], y + o[1], 0.22), "g" if t > 0 else "gd", "Rift", rot=mmul(yaw(a + 5 * t), roll(-24 * t)))
    return finish(d, neon_names=("hli",), never=("hsk", "hsn", "hbr", "hjw", "ws", "wa", "so", "gl", "sb", "hau", "at", "as", "hkd", "sr"))

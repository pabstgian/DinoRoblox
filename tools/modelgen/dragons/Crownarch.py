"""Crownarch – Hybrid Solkaiser + Crystarion, Secret. Weisser Kaiser mit Schwanenhals, die Brust weit nach vorne gewölbt.

Erkennungsmerkmal: sechs Schwingen, die von vorne zusammen eine Krone bilden: vorne Goldfedern (Solkaiser), dahinter lange
Kristallklingen (Crystarion), unten ein kleines Paar. Doppelkrone aus Goldreif und Kristallen, am Schwanz ein Reichsapfel.
Gelenke: Neck..Neck3, Wing/WingTip (Gold), Wing2/WingTip2 (Kristall), Wing3 (klein), Leg*/Front*, Tail1..4, Orb (Reichsapfel).
"""
from dragons._bausteine import *

PAL = palette(
    (0.98, 0.97, 1.0),             # g   Weiss
    light=(0.86, 0.72, 1.0),       # gl  heller Kristall
    dark=(0.60, 0.30, 0.92),       # gd  Amethyst
    darker=(0.30, 0.13, 0.52),     # gdd dunkler Amethyst
    belly=(1.0, 0.90, 0.52),       # b   Hellgold
    belly_dark=(1.0, 0.74, 0.18),  # bd  Gold
    mouth=(0.95, 0.42, 0.60),
    eye=(0.90, 0.36, 1.0),         # am  leuchtender Amethyst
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


def feder(d, name, a, v, n, L, W, th, j, r1, r2, body=0.66):
    """Schwungfeder: Streifen + Spitze (3 Teile)."""
    m = vadd(a, vmul(v, L * body))
    plate(d, name + "v", a, vadd(m, vmul(v, 0.02)), W, th, n, r1, j)
    blade(d, name + "t", m, vadd(a, vmul(v, L)), W, n, th, r2, j)


def klinge(d, name, a, v, n, L, W, th, j, r1, r2, belly=0.4):
    """Zweifarbige Kristallklinge: spitz an beiden Enden, breiteste Stelle bei belly (4 Teile)."""
    side = norm(cross(n, v))
    t, m = vadd(a, vmul(v, L)), vadd(a, vmul(v, L * belly))
    tri(d, name + "a", a, t, vadd(m, vmul(side, W / 2)), th, r1, j)
    tri(d, name + "b", a, t, vadd(m, vmul(side, -W / 2)), th, r2, j)


def ferse(d):
    """Ferse minimal schmaler: kein Flackern gegen den Lauf."""
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)


def build():
    d = Dino("Crownarch", PAL, "Sauropod", 0.53)
    Q = [(-6.6, 0, 4.0, 0.36, 0.36), (-6.3, 0, 2.6, 0.5, 0.5), (-4.9, 0, 1.85, 0.76, 0.76), (-3.2, 0, 2.6, 1.1, 1.1), (-1.8, 0, 3.5, 1.55, 1.65),
         (-0.3, 0, 3.95, 1.35, 1.35), (1.7, 0, 4.85, 2.3, 2.7), (3.3, 0, 6.05, 1.5, 1.65), (3.65, 0, 7.5, 1.06, 1.16), (3.0, 0, 8.9, 0.9, 0.96),
         (3.05, 0, 10.35, 0.84, 0.88), (4.15, 0, 11.0, 0.8, 0.84), (5.05, 0, 10.6, 0.78, 0.82)]
    S = leib(d, Q, 16, 4, 7, tails=4, necks=3, ring=None, fin=None, belly="bd")
    k = dhead(d, (5.1, 0, 10.05), pitch(-22), 1.8, parent=S[-1]["j"], jaw_open=13, skull=(0.95, 0.84, 0.64), snout=(1.05, 0.52, 0.34),
              bridge=0.65, taper=0.74, nose=None, brow=18, eye=1.15, upper=2, lower=1, fang=1.2, top="g", lip="bd", under="bd", cheek=False)
    d.remove(lambda q: q.name in ("hroof", "hbrt", "hsktop", "hju", "su0", "su1", "su2", "su3"))
    eyes(d, k, 0.84, 1.15, 0.36)
    # Doppelkrone: Goldreif mit Zacken, dahinter hohe Kristalle
    k.box("kr", (0.72, 0.96, 0.2), (0.02, 0, 0.7), "bd")
    for i, (x, y) in enumerate(((0.36, 0.0), (0.22, 0.42), (0.22, -0.42))):
        k.blade(f"kz{i}", (x, y, 0.76), (x + 0.04, y * 1.35, 1.2 if y else 1.42), 0.36, (1, y * 1.5, 0.1), 0.14, "bd")
    for i, (y, L, t) in enumerate(((0, 1.5, 0), (0.26, 1.15, 0.35), (-0.26, 1.15, -0.35))):
        v = k.dir(norm((-0.45, t, 1)))
        crystal(d, f"hkc{i}", k.p((-0.12 - 0.04 * abs(t), y, 0.74)), v, L * 1.72, 0.44, "gl" if i else "am", "Head", "gl" if i else "am")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.24, s * 0.36, 0.5), (-0.9, s * 0.45, 0.1), 1.35, 0.24, 3, 14, (0, 1, 0), "bd", "b")
    # drei Flügelpaare
    nr = norm((0.68, 0.58, 0.2))
    v = ebene(nr, (-0.15, 0.4, 1.0), (-1.0, 0.75, 0.0))
    P1 = ((1.35, 1.05, 5.75), (0.85, 2.2, 6.85), (0.9, 3.1, 8.0))
    P2 = ((0.35, 0.85, 5.3), (-0.5, 2.1, 6.7), (-0.5, 3.1, 8.2))
    for sd, s in SIDES:
        n = mirror(nr, s)
        M = lambda p: mirror(p, s)  # noqa: E731,B023
        for (A, E, W), a, b, bw, ro in ((P1, "Wing", "WingTip", 0.5, "g"), (P2, "Wing2", "WingTip2", 0.44, "gd")):
            jw, jt = a + sd, b + sd
            d.joint(jw, "Body", M(A)), d.joint(jt, jw, M(W))
            q = "wa" if a == "Wing" else "xa"
            d.beam(f"{q}{sd}0", M(A), M(E), bw * 1.15, bw * 1.15, ro, jw, extend=0.3)
            d.beam(f"{q}{sd}1", M(E), M(W), bw, bw, ro, jw, extend=0.2)
        A, E, W = P1
        d.box(f"wh{sd}", (0.62,) * 3, M(W), "am", f"WingTip{sd}", rot=rot(roll(45), pitch(35)))
        G = ((-12, W, 4.3), (14, W, 4.6), (40, W, 4.5), (66, W, 4.1), (90, vlerp(W, E, 0.5), 3.7), (112, vlerp(W, E, 1.0), 3.3))
        for i, (g, p, L) in enumerate(G):                        # Goldfedern
            c = vadd(p, vmul(nr, 0.12 + 0.045 * i))
            feder(d, f"wf{sd}{i}", M(c), M(v(g)), n, L, 1.12, 0.1, f"WingTip{sd}" if i < 4 else f"Wing{sd}", "bd", "b", 0.7)
        A, E, W = P2
        G = ((0, W, 6.7), (26, W, 7.1), (52, W, 6.8), (78, W, 6.1), (103, vlerp(W, E, 0.6), 5.2))
        for i, (g, p, L) in enumerate(G):                        # Kristallklingen
            c = vadd(p, vmul(nr, -0.05 - 0.05 * i))
            klinge(d, f"xk{sd}{i}", M(c), M(v(g)), n, L, 1.35, 0.12, f"WingTip2{sd}" if i < 4 else f"Wing2{sd}", "gl", "gd", 0.62)
        R0 = (0.15, 1.0, 4.55)                                   # kleines unteres Paar
        d.joint(f"Wing3{sd}", "Body", M(R0))
        for i, (g, L) in enumerate(((100, 3.9), (121, 3.7), (142, 3.0))):
            feder(d, f"yf{sd}{i}", M(vadd(R0, vmul(nr, 0.05 * i))), M(v(g)), n, L, 1.0, 0.1, f"Wing3{sd}", "g" if i != 1 else "bd", "gd", 0.66)
    # Beine: ruhiger Stand
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.75, 0.7, 3.3), (-1.75, 0.92, 1.9), (-1.8, 0.98, 0.17), 1.18, dark="bd", nail="gd", claw=0.32, scale="gd")
        drake_leg(d, sd, s, (1.5, 0.95, 4.05), (1.5, 1.05, 2.1), (1.75, 1.08, 0.16), 1.08, ("FrontUpper", "FrontLower", "FrontFoot"), dark="bd",
                  nail="gd", claw=0.32, pre="v", front=True)
        gem(d, f"sr{sd}", (1.65, 1.34 * s, 5.0), (0, 0, 1), (0, s, 0.1), 1.0, 0.16, "bd")
        gem(d, f"ss{sd}", (1.65, 1.39 * s, 5.0), (0, 0, 1), (0, s, 0.1), 0.62, 0.16, "am")
    ferse(d)
    # Kragen mit Amethyst
    q = next(q for q in S if q["j"] == "Neck")
    d.add("kg", "box", (0.36, q["w"] * 1.24, q["h"] * 1.18), q["c"], cols(q["x"], q["y"], q["z"]), "bd", "Neck")
    g = q["at"](0.0, 0, -q["h"] * 0.66)
    gem(d, "ks", g, q["x"], vmul(q["z"], -1), 1.15, 0.24, "bd", "Neck")
    gem(d, "kt", vadd(g, vmul(q["z"], -0.09)), q["x"], vmul(q["z"], -1), 0.76, 0.24, "am", "Neck")
    # Reichsapfel mit Kristallkreuz
    e = vadd(Q[0][:3], (0.05, 0, 0.6))
    d.joint("Orb", S[0]["j"], Q[0][:3])
    ball(d, "oa", e, 0.78, "bd", "Orb")
    d.box("ob", (1.62, 1.62, 0.22), e, "gd", "Orb", rot=yaw(22))
    d.box("oc", (0.4, 0.4, 1.5), vadd(e, (0, 0, 1.4)), "am", "Orb")
    d.box("od", (1.15, 0.36, 0.38), vadd(e, (0, 0, 1.55)), "am", "Orb")
    return finish(d, keep=158, never=("hsk", "hsn", "hbr", "hjw", "lfo", "wa", "xa", "wf", "xk", "sb", "oa", "oc", "kg", "ks", "kt", "sr", "ss", "hau", "hkr", "hkz", "lth", "ltk", "lsh", "lfe", "vth", "vtk", "vsh"))

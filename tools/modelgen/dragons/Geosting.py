"""Geosting – Hybrid Quartzling + Splintail, Rare. Kleiner breiter Krabbler, Kopf tief, Schwanz im hohen Bogen über dem Rücken.

Erkennungsmerkmal: am Schwanz (Splintail) sitzt statt eines Stachels eine aufgebrochene Geode voller violetter Kristalle.
Mintgrün mit Violett (Quartzling), zwei schräg hochgestellte Kristallscheiben als Flügel, kleine Zangenhörner nach vorne.
Gelenke: Neck, Wing/WingTip, Leg*/Front*, Tail1..4, Geode, GeodeLid (obere Hälfte, kann aufklappen).
"""
from dragons._bausteine import *

PAL = palette(
    (0.50, 0.93, 0.76),            # g   Mint
    light=(0.82, 1.0, 0.92),       # gl  Mint hell
    dark=(0.18, 0.64, 0.58),       # gd  Jade
    darker=(0.09, 0.32, 0.38),     # gdd dunkle Jade
    belly=(0.93, 0.84, 1.0),       # b   Flieder
    belly_dark=(0.66, 0.38, 0.96), # bd  Violett
    mouth=(0.95, 0.42, 0.64),
    eye=(0.90, 0.48, 1.0),         # am  Leuchtviolett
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


def schale(d, name, c, x, z, j, r=1.0):
    """Halbe Geode: Steinschale (z = nach aussen), Rand aus hellem Achat, violette Druse, Kristalle."""
    x, z = norm(x), norm(z)
    y = cross(z, x)
    P = lambda a, b, q: vadd(c, vadd(vmul(x, a), vadd(vmul(y, b), vmul(z, q))))  # noqa: E731
    R0 = cols(x, y, z)
    d.add(name + "a", "box", (r * 1.9, r * 1.35, r * 0.62), P(0, 0, r * 0.31), R0, "gd", j)
    d.add(name + "b", "box", (r * 1.35, r * 1.9, r * 0.6), P(0, 0, r * 0.3), R0, "gd", j)
    d.add(name + "c", "box", (r * 1.3, r * 1.3, r * 0.92), P(0, 0, r * 0.47), R0, "g", j)
    d.add(name + "e", "box", (r * 1.62, r * 1.12, 0.1), P(0, 0, -0.03), R0, "b", j)
    d.add(name + "f", "box", (r * 1.12, r * 1.62, 0.12), P(0, 0, -0.03), R0, "b", j)
    d.add(name + "g", "box", (r * 1.2, r * 1.2, 0.18), P(0, 0, -0.05), R0, "bd", j)
    for i, (a, b, L, w) in enumerate(((0.32, 0, 0.85, 0.34), (0.05, 0.36, 0.7, 0.3), (0.05, -0.36, 0.7, 0.3), (-0.28, 0, 0.55, 0.26))):
        v = norm(vadd(vmul(z, -1), vadd(vmul(x, a * 0.9), vmul(y, b * 0.8))))
        crystal(d, f"{name}k{i}", P(a * r, b * r, 0.0), v, L, w, "am" if i % 2 == 0 else "bd", j, "am")


def build():
    d = Dino("Geosting", PAL, "Sprawler", 0.46)
    Q = [(-1.35, 0, 5.3, 0.46, 0.46), (-2.6, 0, 5.25, 0.5, 0.5), (-3.7, 0, 4.4, 0.58, 0.58), (-4.0, 0, 3.0, 0.68, 0.68), (-3.2, 0, 1.75, 0.9, 0.85), (-1.8, 0, 1.25, 1.75, 1.05), (-0.5, 0, 1.15, 1.6, 0.98),
         (0.8, 0, 1.25, 2.05, 1.2), (1.75, 0, 1.6, 1.25, 1.0), (2.4, 0, 1.95, 1.05, 0.9)]
    S = leib(d, Q, 13, 5, 8, tails=4, necks=1, ring=None, fin=None, belly="b")
    d.remove(lambda q: q.name in ("su0", "su1", "su2", "su3", "su4"))
    for i, q in enumerate(S):
        if i in (1, 3, 5):
            next(p for p in d.parts if p.name == f"sb{i}").role = "gd"
    W = 0.98
    k = dhead(d, (2.55, 0, 1.6), pitch(-3), 1.42, parent=S[-1]["j"], jaw_open=15, skull=(0.9, W, 0.66), snout=(0.85, 0.62, 0.34), bridge=0.7, taper=0.8, nose="flat",
              brow=16, eye=1.2, upper=2, lower=1, fang=1.3, top="gd", lip="gd", under="b", cheek=False)
    d.remove(lambda q: q.name in ("hroof", "hbrt", "hju", "su12", "hsktop"))
    eyes(d, k, W, 1.3, 0.4, 0.15)
    for sd, s in SIDES:                                          # Zangenhörner: Bogen nach vorne innen
        P = [k.p(q) for q in ((0.0, s * 0.36, 0.6), (0.18, s * 0.62, 0.92), (0.6, s * 0.62, 1.12))]
        tube(d, f"hz{sd}", P, [(0.3, 0.3), (0.24, 0.24)], "bd", "Head")
        d.spike(f"hy{sd}", 0.22, 0.62, P[2], (1, -0.55 * s, 0.1), "am", "Head")
    # Rückenkristalle
    for i, (x, z, L, t) in enumerate(((0.75, 1.8, 1.0, -0.35), (-0.45, 1.6, 0.85, -0.4), (-1.6, 1.7, 0.95, -0.45))):
        crystal(d, f"rk{i}", (x, 0, z - 0.1), (t, 0, 1), L, 0.36, "bd", "Body", "am")
    # Kristallscheiben-Flügel: lange Sechsecke, je zwei Farbfelder, dunkle Mittelrippe
    nr = norm((0.68, 0.6, 0.15))
    v = ebene(nr, (-0.3, 0.75, 1.0), (-1.0, 0.6, -0.1))
    A = (0.45, 0.9, 1.8)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731,B023
        u, w = v(24), v(114)
        at = lambda a, b, q=0.0: M(vadd(A, vadd(vadd(vmul(u, a), vmul(w, b)), vmul(nr, q))))  # noqa: E731,B023
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(A)), d.joint(jt, jw, at(1.0, 0))
        d.beam(f"wa{sd}", at(-0.25, 0), at(1.2, 0), 0.34, 0.34, "gd", jw)
        P = [(0.7, 0.0), (1.9, -0.75), (4.4, -0.95), (5.7, -0.3), (5.6, 0.5), (4.2, 1.1), (1.9, 0.75)]
        C = (3.4, 0.0)
        for i in range(7):
            a, b = P[i], P[(i + 1) % 7]
            tri(d, f"wt{sd}{i}", at(*C), at(*a), at(*b), 0.1 + 0.07 * (i % 2), ("b", "gl")[i % 2] if i != 6 else "b", jt)
        d.beam(f"wr{sd}0", at(1.0, 0), at(5.4, 0.1), 0.16, 0.22, "bd", jt, up=M(nr))
        for i, (a, b) in enumerate((((2.6, 0), (4.3, -0.8)), ((2.9, 0), (4.1, 0.95)))):
            d.beam(f"wr{sd}{i + 1}", at(*a), at(*b), 0.12, 0.2, "bd", jt, up=M(nr))
    # kurze gespreizte Beine
    for sd, s in SIDES:
        for x, fx, nm, pre in ((-1.6, -2.1, ("LegUpper", "LegLower", "Foot"), "l"), (0.75, 1.3, ("FrontUpper", "FrontLower", "FrontFoot"), "v")):
            H, K, F = (x, 0.8 * s, 1.15), ((x + fx) / 2, 1.85 * s, 1.35), (fx, 2.2 * s, 0.17)
            ju, jl, jf = (n + sd for n in nm)
            d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
            d.beam(f"{pre}t{sd}", H, K, 0.78, 0.74, "g", ju, extend=0.35)
            d.beam(f"{pre}s{sd}", K, F, 0.56, 0.56, "g", jl, up=(1, 0, 0), extend=0.3)
            d.box(f"{pre}f{sd}", (0.85, 0.78, 0.3), vadd(F, (0.1, 0.05 * s, 0)), "gd", jf)
            for i in (-1, 1):
                d.spike(f"{pre}c{sd}{i + 1}", 0.24, 0.42, vadd(F, (0.48, (0.05 + 0.0) * s + 0.24 * i, -0.02)), (1, 0.15 * i, -0.2), "bd", jf)
            gem(d, f"{pre}g{sd}", vadd(K, (0, 0.02 * s, 0.34)), (1, 0, 0), (0, 0.3 * s, 1), 0.5, 0.2, "bd", jl)
    # Geode: zwei Schalen, wie ein offenes Maul nach vorne
    e = Q[0][:3]
    d.joint("Geode", S[0]["j"], e), d.joint("GeodeLid", "Geode", vadd(e, (0.1, 0, 0.1)))
    a, b = math.radians(-24), math.radians(38)
    x1, x2 = (math.cos(a), 0, math.sin(a)), (math.cos(b), 0, math.sin(b))
    schale(d, "ga", vadd(vadd(e, vmul(x1, 1.05)), (0, 0, -0.1)), x1, (math.sin(a), 0, -math.cos(a)), "Geode")
    schale(d, "gb", vadd(vadd(e, vmul(x2, 1.05)), (0, 0, 0.1)), x2, (-math.sin(b), 0, math.cos(b)), "GeodeLid")
    return finish(d, never=("hsk", "hsn", "hbr", "hjw", "hau", "w", "g", "sb", "l", "v"))

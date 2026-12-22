"""Solarlong – Hybrid Solkaiser + Jadelong (Tempel), Secret, Grösse 10. Kaiser der Morgenröte, steigt in einer grossen Spirale auf.

Erkennungsmerkmal: elfenbeinweisser Langdrache mit goldenem Bauch und zinnoberrotem Kamm, in jeder Vorderklaue eine kleine Sonne,
zwei gewaltige Sonnenfächer am Hals, vierendiges Goldgeweih mit einer Sonne dazwischen, am Schwanz ein Sonnenrad mit acht Flammen.
Gelenke: Neck..Neck3, Wing/WingTip (Fächer), FrontUpper/FrontLower, LegUpper/LegLower, SunL/R (Sonnen), Crown, Wheel, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.97, 0.88),             # g   Elfenbein
    light=(1.0, 0.88, 0.44),       # gl  Hellgold
    dark=(1.0, 0.72, 0.16),        # gd  Gold
    darker=(0.62, 0.10, 0.10),     # gdd Dunkelrot
    belly=(1.0, 0.76, 0.24),       # b   Goldbauch
    belly_dark=(0.93, 0.22, 0.12), # bd  Zinnober
    mouth=(0.92, 0.26, 0.22),
    eye=(1.0, 0.92, 0.40),         # am  Sonnenlicht
)


def prof(*st):
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def eyes(d, k, W, e=1.2, z=0.36):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.065 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def sonne(d, name, c, j, r, rays=6, L=0.6, nrm=(1, 0, 0)):
    """Kleine Sonne: leuchtender Kern und Strahlenkranz."""
    d.box(name + "a", (r * 1.5,) * 3, c, "am", j), d.box(name + "b", (r * 1.5,) * 3, c, "am", j, rot=rot(roll(45), pitch(45)))
    X = norm(nrm)
    Y = norm(cross((0, 0, 1), X))
    for i in range(rays):                                        # gedrehte Quadrate ergeben den Zackenkranz
        q = (r + L) * 2 ** 0.5 * (1 - 0.06 * i)
        d.add(f"{name}r{i}", "box", (0.12 + 0.05 * i, q, q), c, mmul(cols(X, Y, cross(X, Y)), roll(45 + 90 / rays * i)), ("bd", "gd", "gl")[i], j)


def build():
    d = Dino("Solarlong", PAL, "Sprawler", 0.6)
    P = smooth([(-6.9, -1.7, 3.5), (-5.6, -1.6, 2.1), (-3.4, -1.9, 1.2), (-0.9, -2.6, 0.8), (1.5, -1.9, 1.2), (2.4, 0.1, 2.0), (1.3, 2.0, 2.9), (-1.0, 2.5, 3.8), (-2.8, 1.2, 4.7),
                (-2.7, -0.8, 5.7), (-0.9, -1.4, 6.6), (0.5, -0.3, 7.5), (0.7, 0, 8.8), (0.85, 0, 10.0), (1.6, 0, 10.8)], 23)
    S = serpent(d, P, prof((0, 0.4, 0.4), (0.25, 1.1, 1.1), (0.5, 1.55, 1.55), (0.72, 1.55, 1.55), (0.86, 1.12, 1.15), (1, 0.96, 0.98)), body=(0.45, 0.72), tails=4, necks=3, ring=None,
                fin="bd", fin_h=0.65, fin_every=2, belly="b", extend=0.4)
    for i in range(4, 17, 4):                                    # Goldbänder
        q = S[i]
        d.add(f"gb{i}", "box", (0.26, q["w"] * 1.12, q["h"] * 1.1), q["c"], cols(q["x"], q["y"], q["z"]), "gd", q["j"])
    d.remove(lambda p: p.name[:2] == "su" and p.name[2:].isdigit() and 11 <= int(p.name[2:]) <= 16)
    for i, q in enumerate(S):                                    # Goldschuppen aussen auf der grossen Windung
        if i in (6, 9, 11, 13):
            gem(d, f"gs{i}", q["at"](0, -q["w"] * 0.52, 0), q["x"], q["y"], 1.05, 0.14, "gd", q["j"])
    # Kopf mit Geweih, Barteln, Mähne
    k = dhead(d, vadd(P[-1], (0.15, 0, -0.15)), pitch(-3), 1.9, parent=S[-1]["j"], jaw_open=19, skull=(0.95, 0.98, 0.7), snout=(0.95, 0.68, 0.38), bridge=0.68, taper=0.9,
              nose="bump", brow=16, eye=1.3, upper=3, lower=0, tooth=0.13, fang=1.5, cheek=False, top="gd", lip="bd", under="b")
    d.remove(lambda p: p.name in ("hroof", "hju", "hbrt", "hnosL", "hnosR", "su0", "su1", "su2", "su3"))
    eyes(d, k, 0.98, 1.3, 0.38)
    xe = k.a["xe"]
    for sd, s in SIDES:
        antler(d, f"ge{sd}", k.p((-0.12, s * 0.3, 0.7)), (-0.5, 0.5 * s, 0.9), 2.6, 0.27, "gd", "gl", side=s, twigs=2)
        a = k.p((xe - 0.22, s * 0.34, 0.2))
        whisker(d, f"ba{sd}", smooth([a, vadd(a, (0.35, 0.8 * s, 0.25)), vadd(a, (-0.6, 1.5 * s, -0.5))], 2), 0.16, "bd")
    mane(d, "mh", k.p((-0.3, 0, 0.36)), k.dir((1, 0, 0)), (0, 0, 1), 0.6, 1.45, 5, 0.85, ("bd", "gd"), "Head", back=0.9, arc=(-25, 205), th=0.12)
    c = k.p((-0.55, 0, 1.75))
    d.joint("Crown", "Head", k.p((-0.2, 0, 0.7)))
    d.beam("cs", k.p((-0.2, 0, 0.65)), c, 0.18, 0.18, "gd", "Crown")
    sonne(d, "cr", c, "Crown", 0.36, 3, 0.4)
    # Sonnenfächer am Hals
    nr = norm((0.7, 0.55, 0.16))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    u, w = fit((0.0, 0.3, 1.0)), fit((-1.0, 0.9, 0.0))
    q = next(q for q in S if q["j"] == "Neck2")
    A = (q["c"][0] - 0.1, 0.3, q["c"][2] + 0.35)
    W = vadd(A, (-0.55, 1.45, 0.35))
    G = [-30 + 30 * i for i in range(7)]
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt, n = f"Wing{sd}", f"WingTip{sd}", M(nr)
        d.joint(jw, q["j"], M(A)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(A), M(W), 0.5, 0.5, "gd", jw, extend=0.3)
        T = []
        for i, g in enumerate(G):
            a = math.radians(g)
            v = vadd(vmul(u, math.cos(a)), vmul(w, math.sin(a)))
            L = (3.0, 3.5, 3.8, 3.9, 3.8, 3.5, 3.0)[i]
            T.append(vadd(W, vmul(v, L * 0.82)))
            if i % 2 == 0:
                d.beam(f"wr{sd}{i}", M(W), M(vadd(W, vmul(v, L * 0.84))), 0.2, 0.24, "gd", jt, up=n)
            blade(d, f"wt{sd}{i}", M(vadd(W, vmul(v, L * 0.74))), M(vadd(W, vmul(v, L * 1.32))), 0.95, n, 0.2, "bd" if i % 2 else "am", jt)
        for i in range(6):
            tri(d, f"wm{sd}{i}", M(W), M(T[i]), M(T[i + 1]), 0.1 + 0.02 * (i % 2), "g" if i % 2 else "gl", jt)
        y = norm(cross((0, 0, 1), n))
        for i in range(1):
            d.add(f"wh{sd}{i}", "box", (0.62, 0.95, 0.95), M(W), mmul(cols(n, y, cross(n, y)), roll(45 * i)), "am", jt)
    # vier Beine mit goldenen Klauen, vorne je eine Sonne
    fi = [i for i, q in enumerate(S) if q["c"][0] > -0.3 and q["c"][2] > 6][0]
    for i, nm, pre in ((7, ("LegUpper", "LegLower"), "l"), (fi, ("FrontUpper", "FrontLower"), "v")):
        q = S[i]
        for sd, s in SIDES:
            H = q["at"](0, s * q["w"] * 0.42, -0.15)
            o = vmul(q["y"], s)
            if pre == "v":
                H = vadd(q["c"], (0.2, 0.45 * s, -0.2))
                Q, F = vadd(H, (0.7, 1.05 * s, -0.85)), (q["c"][0] + 2.7, 1.7 * s, q["c"][2] - 0.55)
            else:
                Q, F = vadd(H, vadd(vmul(o, 0.75), (0, 0, -0.1))), vadd(H, vadd(vmul(o, 1.0), vadd(vmul(q["x"], 0.6), (0, 0, -0.75))))
            j1, j2 = nm[0] + sd, nm[1] + sd
            d.joint(j1, q["j"], H), d.joint(j2, j1, Q)
            d.beam(f"{pre}a{sd}", H, Q, 0.62, 0.68, "g", j1, extend=0.3), d.beam(f"{pre}b{sd}", Q, F, 0.46, 0.48, "g", j2, extend=0.2)
            v = norm(vsub(F, Q))
            d.beam(f"{pre}h{sd}", vadd(F, vmul(v, -0.15)), vadd(F, vmul(v, 0.3)), 0.62, 0.42, "gd", j2)
            y = norm(cross((0, 0, 1), v))
            for t in range(3):
                d.spike(f"{pre}c{sd}{t}", 0.24, 0.62, vadd(F, vadd(vmul(v, 0.22), vmul(y, (t - 1) * 0.22))), vadd(v, vadd(vmul(y, (t - 1) * 0.5), (0, 0, -0.2))), "gd", j2)
            if pre == "v":
                c = vadd(F, vadd(vmul(v, 0.85), (0, 0, 0.15)))
                d.joint(f"Sun{sd}", j2, c)
                sonne(d, f"so{sd}", c, f"Sun{sd}", 0.5, 3, 0.55, nrm=(0.8, -0.45, 0.1))
    # Sonnenrad mit acht Flammen
    c, nw = vadd(P[0], (-0.35, 0.15, 1.35)), norm((0.6, -0.8, 0.1))
    d.joint("Wheel", S[0]["j"], P[0])
    e2 = norm(vsub((0, 0, 1), vmul(nw, dot((0, 0, 1), nw))))
    e1 = cross(e2, nw)
    pt = lambda a, r: vadd(c, vadd(vmul(e1, r * math.cos(math.radians(a))), vmul(e2, r * math.sin(math.radians(a)))))  # noqa: E731
    for i in range(8):
        d.beam(f"ra{i}", pt(45 * i - 22.5, 1.05), pt(45 * i + 22.5, 1.05), 0.32, 0.34, "gd", "Wheel", up=nw, extend=0.1)
        blade(d, f"rf{i}", pt(45 * i, 1.0), pt(45 * i + 14, 2.05 if i % 2 == 0 else 1.75), 0.66, nw, 0.22, "bd" if i % 2 else "am", "Wheel")
        if i in (0, 2):
            d.beam(f"rs{i}", pt(45 * i, 1.0), pt(45 * i + 180, 1.0), 0.16, 0.16 + 0.02 * i, "gd", "Wheel", up=nw)
    d.beam("rn", vadd(c, vmul(nw, -0.25)), vadd(c, vmul(nw, 0.25)), 0.62, 0.62, "am", "Wheel")
    return finish(d, first=("hut", "hlt", "hno", "gb"), never=("cs", "cr", "rs", "rn", "wa", "va", "vb", "vh", "hsk", "av", "aw", "au", "wm", "wr", "wt", "sb", "so", "ra", "rf", "ge", "mh"))

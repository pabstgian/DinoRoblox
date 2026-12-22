"""Cometstride – Hybrid Skystrider + Cometail, Legendary. Pferde-Drache im Galoppsprung, Hals gewölbt, Vorderleib hoch.

Erkennungsmerkmal: Mähne und Schweif aus pinkem Kometenlicht, wehen weit nach hinten. Schlanke, nach hinten gestrichene
Federflügel, zwei flache Sternhörner, Sternflecken am Leib (Skystrider), Lichtschweif (Cometail).
Gelenke: Neck..Neck3, Mane (Stirnlocke), Wing/WingTip, Leg*/Front*, Tail1..2, Comet, Comet2 (Lichtschweif).
"""
from dragons._bausteine import *

PAL = palette(
    (0.08, 0.62, 0.68),            # g   Dunkeltürkis
    light=(0.40, 0.90, 0.90),      # gl  Federn hell
    dark=(0.05, 0.42, 0.56),       # gd  Petrol
    darker=(0.04, 0.16, 0.30),     # gdd Nacht
    belly=(0.80, 0.98, 0.97),      # b   Eishauch
    belly_dark=(1.0, 0.68, 0.86),  # bd  Rosalicht
    mouth=(1.0, 0.45, 0.66),
    eye=(1.0, 0.36, 0.72),         # am  Kometenpink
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


def bein(d, sd, s, H, K, A, F, w, names, pre, fd, main="g", dark="gd", nail="w", shin=None, fs=1.0, claws=2, thigh=1.6):
    """Laufbein: Hüfte, Knie, Ferse, Ballen; fd = Richtung der Zehen, fs = Grösse der Pfote."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    up, fd = (0, 0.05, 1), norm(fd)
    m = vlerp(H, K, 0.6)
    d.beam(f"{pre}th{sd}", vadd(H, vmul(norm(vsub(H, K)), w * 0.35)), m, w * 0.95, w * thigh, main, ju, up=up, extend=w * 0.1)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.4), K, w * 0.76, w * 1.0, main, ju, up=up, extend=w * 0.3)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.58, w * 0.66, shin or main, jl, up=up, extend=w * 0.3)
    d.beam(f"{pre}fe{sd}", A, F, w * 0.5, w * 0.5, dark, jf, up=up, extend=w * 0.26)
    b = vadd(F, vmul(fd, w * 0.6 * fs))
    d.beam(f"{pre}fo{sd}", vadd(F, vmul(fd, -w * 0.18)), b, w * 0.8 * fs, w * 0.36 * fs, dark, jf, up=up)
    for t in range(claws):
        q = -1 + 2 * t / (claws - 1)
        d.spike(f"{pre}cl{sd}{t}", w * 0.26 * fs, w * 0.6 * fs, vadd(b, (0, q * w * 0.27 * fs, -0.02)), vadd(fd, (0, q * 0.16, -0.12)), nail, jf)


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


def stern(d, name, c, n, up, r, th, role, j):
    """Flacher fünfzackiger Stern aus fünf Klingen."""
    n = norm(n)
    u = norm(vsub(up, vmul(n, dot(up, n))))
    w = cross(n, u)
    for i in range(5):
        a = math.radians(72 * i)
        v = vadd(vmul(u, math.cos(a)), vmul(w, math.sin(a)))
        blade(d, f"{name}{i}", vadd(c, vmul(v, r * 0.02)), vadd(c, vmul(v, r)), r * 0.62, n, th + 0.012 * i, role, j)


def build():
    d = Dino("Cometstride", PAL, "Ceratopsian", 0.6)
    Q = [(-4.5, 0, 4.0, 0.5, 0.5), (-3.6, 0, 3.75, 0.8, 0.8), (-2.4, 0, 3.5, 1.35, 1.5), (-0.8, 0, 3.85, 1.1, 1.1), (1.0, 0, 4.75, 1.45, 1.8),
         (2.0, 0, 5.9, 1.0, 1.25), (2.4, 0, 7.1, 0.82, 0.98), (3.05, 0, 8.05, 0.72, 0.84), (4.0, 0, 8.2, 0.66, 0.74)]
    S = leib(d, Q, 13, 2, 5, tails=2, necks=3, ring=None, fin=None, belly="b")
    k = dhead(d, (4.2, 0, 7.85), pitch(-16), 1.36, parent=S[-1]["j"], jaw_open=13, skull=(0.95, 0.8, 0.62), snout=(1.15, 0.5, 0.33), bridge=0.75,
              taper=0.76, nose="bump", brow=18, eye=1.15, upper=2, lower=1, fang=1.1, top="gd", lip="b", under="b", cheek=False)
    d.remove(lambda q: q.name in ("hroof", "hbrt", "hju", "su0"))
    eyes(d, k, 0.8, 1.25, 0.36)
    for sd, s in SIDES:                                          # Sternhörner: kurzer Stiel, flacher Stern
        a = k.p((-0.12, s * 0.3, 0.58))
        c = vadd(a, vmul(norm((-0.35, 0.62 * s, 0.95)), 1.35))
        d.beam(f"hs{sd}", a, c, 0.22, 0.22, "b", "Head", extend=0.1)
        stern(d, f"ht{sd}", c, (0.8, 0.55 * s, 0.1), (0, 0.35 * s, 1), 0.82, 0.16, "b", "Head")
    # Mähne aus Kometenlicht: lange Locken vom Hals nach hinten
    N = [q for q in S if q["j"][:4] == "Neck"]
    for i, q in enumerate(N):
        for t in range(2):
            a = q["at"](q["L"] * (0.25 - 0.5 * t), 0, q["h"] * 0.36)
            v = norm(vadd(vmul(q["z"], 0.75), (-1.0, 0, 0.12 - 0.1 * t)))
            blade(d, f"ma{i}{t}", a, vadd(a, vmul(v, 3.1 - 0.7 * t - 0.12 * i)), 1.05, (0, 1, 0), 0.3 - 0.06 * t, "am" if t == 0 else "bd", q["j"])
    d.joint("Mane", "Head", k.p((0.0, 0, 0.6)))
    for i, (x, v, L) in enumerate(((0.15, (-0.9, 0, 0.55), 2.0), (-0.15, (-1, 0, 0.2), 2.4))):
        a = k.p((x, 0, 0.56))
        blade(d, f"mb{i}", a, vadd(a, vmul(norm(v), L)), 0.7, (0, 1, 0), 0.34 + 0.05 * i, "bd" if i == 0 else "am", "Mane")
    # Schlanke Federflügel, nach hinten gestrichen
    u0, w0 = (-0.55, 0.62, 0.75), (-1.0, 0.05, -0.12)
    nr = norm(cross(u0, w0))
    nr = nr if nr[1] > 0 else vmul(nr, -1)
    v = ebene(nr, u0, w0)
    A, E, W = (0.75, 0.68, 5.55), (0.05, 1.6, 6.6), (-0.35, 2.75, 7.75)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731,B023
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(A)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}0", M(A), M(E), 0.5, 0.5, "g", jw, extend=0.3)
        d.beam(f"wa{sd}1", M(E), M(W), 0.42, 0.42, "g", jw, extend=0.25)
        G = ((4, W, 5.2), (19, W, 5.4), (34, vlerp(W, E, 0.2), 5.0), (48, vlerp(W, E, 0.55), 4.5), (62, vlerp(W, E, 0.95), 3.9), (76, vlerp(E, A, 0.45), 3.3))
        for i, (g, p, L) in enumerate(G):
            c = vadd(p, vmul(nr, 0.06 * i - dot(vsub(p, W), nr)))
            j = jt if i < 3 else jw
            feder(d, f"wf{sd}{i}", M(c), M(v(g)), M(nr), L, 0.95, 0.1, j, "gl" if i % 2 else "g", "b", 0.68)
            if i < 4:
                plate(d, f"wk{sd}{i}", M(vadd(c, vmul(v(g), 0.2))), M(vadd(c, vmul(v(g), L * 0.5))), 0.26, 0.17, M(nr), "am", j)
    # Beine: Sprung. Hinten Abdruck, vorne eins gestreckt und eins angewinkelt
    HL, FL = ("LegUpper", "LegLower", "Foot"), ("FrontUpper", "FrontLower", "FrontFoot")
    kw = dict(dark="gd", nail="b", fs=1.15)
    bein(d, "L", 1, (-2.3, 0.6, 3.2), (-2.35, 0.75, 1.95), (-3.85, 0.75, 1.35), (-4.15, 0.75, 0.3), 0.82, HL, "l", (0.55, 0, -0.75), **kw)
    bein(d, "R", -1, (-2.3, 0.6, 3.2), (-2.85, 0.75, 2.05), (-4.55, 0.75, 1.75), (-5.35, 0.75, 1.05), 0.82, HL, "l", (-0.35, 0, -0.9), **kw)
    bein(d, "R", -1, (1.05, 0.64, 4.4), (2.5, 0.8, 4.15), (3.9, 0.8, 3.65), (4.7, 0.8, 3.55), 0.74, FL, "v", (1, 0, -0.3), **kw)
    bein(d, "L", 1, (1.05, 0.64, 4.4), (2.35, 0.8, 3.7), (1.95, 0.8, 2.45), (1.35, 0.8, 2.1), 0.74, FL, "v", (-0.3, 0, -0.95), **kw)
    for sd, s in SIDES:                                          # Sternflecken
        for i, (x, y, z, r) in enumerate(((1.0, 0.86, 5.0, 0.5), (-2.35, 0.8, 3.8, 0.42))):
            for t in range(2):
                d.box(f"st{sd}{i}{t}", (r * (2.0 if t else 0.42), 0.12 + 0.03 * t, r * (0.42 if t else 2.0)), (x, y * s, z), "b", rot=pitch(20))
    # Lichtschweif: fünf wehende Bänder, laufen spitz aus
    e = Q[0][:3]
    d.joint("Comet", S[0]["j"], e), d.joint("Comet2", "Comet", vadd(e, (-2.2, 0, 0.6)))
    d.box("ce", (0.72,) * 3, e, "am", "Comet", rot=rot(roll(45), pitch(35)))
    for i, (y, z, L, w, r) in enumerate(((0.0, 1.2, 8.4, 1.05, "am"), (0.5, 0.65, 7.4, 0.9, "bd"), (-0.5, 0.65, 7.4, 0.9, "bd"), (0.3, -0.2, 6.2, 0.8, "am"), (-0.3, -0.2, 6.2, 0.8, "am"))):
        P = smooth([vadd(e, (0.1, y * 0.3, 0)), vadd(e, (-L * 0.3, y * 1.4, z * 0.4 + 0.45)), vadd(e, (-L * 0.65, y * 2.4, z * 1.1)), vadd(e, (-L, y * 3.0, z * 1.6 + 0.9))], 4)
        for t in range(3):
            plate(d, f"cs{i}{t}", vlerp(P[t], P[t + 1], -0.04), vlerp(P[t], P[t + 1], 1.04), w * (0.8 + 0.2 * (t == 1)), 0.22 - 0.03 * t, (0, 1, 0), r, "Comet" if t < 2 else "Comet2")
        blade(d, f"cu{i}", P[3], P[4], w * 0.8, (0, 1, 0), 0.14, "b" if r == "bd" else "bd", "Comet2")
    return finish(d, neon_names=("ma", "mb", "cs", "cu", "wk"), never=("hsk", "hsn", "hbr", "hjw", "wf", "wa", "ma", "mb", "cs", "cu", "ht", "hhs", "hs", "hau", "sb", "lth", "ltk", "lsh", "lfe", "vth", "vtk", "vsh", "vfe"))

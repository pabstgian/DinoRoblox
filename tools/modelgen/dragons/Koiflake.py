"""Koiflake – Hybrid Jadefin + Snowbun (Tempel + Eis), Rare, Grösse 3. Schneekoi-Drache, schwimmt als sanftes U durch die Luft.

Erkennungsmerkmal: weisser Leib mit grossen klaren Koi-Flecken in Himmelblau und Lachsrosa. Vier Flossenflügel aus breiten
Eisblütenblättern (vorne je drei, hinten je zwei), zwei kurze Flossenkämme am Kopf, der Schwanz endet als grosse Schneeflocke.
Gelenke: Neck, Neck2, Wing/WingTip (vorne), Wing2L/R (hinten), FlipperFront, LegUpper, Tail1..3, Flake (Schneeflocke).
"""
from dragons._bausteine import *

PAL = palette(
    (0.98, 0.98, 1.0),             # g   Schneeweiss
    light=(0.66, 0.90, 1.0),       # gl  Eis
    dark=(0.24, 0.66, 0.98),       # gd  Himmelblau
    darker=(0.12, 0.30, 0.60),     # gdd Tiefblau
    belly=(1.0, 0.86, 0.80),       # b   zartes Lachs
    belly_dark=(1.0, 0.46, 0.40),  # bd  Lachsrosa
    mouth=(0.95, 0.42, 0.52),
    eye=(1.0, 0.80, 0.20),         # am  Goldauge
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


def petal(d, name, a, v, nr, L, W, r1, r2, j, rib=None, cut=0.52, th=0.1):
    """Eisblütenblatt: schmal am Ansatz, breit in der Mitte, spitz am Ende."""
    m = vadd(a, vmul(v, L * cut))
    blade(d, name + "i", vadd(m, vmul(v, 0.01)), vadd(a, vmul(v, -0.2)), W, nr, th, r1, j)
    blade(d, name + "o", m, vadd(a, vmul(v, L)), W, nr, th + 0.02, r2, j)
    if rib:
        d.beam(name + "r", a, vadd(a, vmul(v, L * 0.8)), 0.13, th + 0.12, rib, j, up=nr)
    return m


def build():
    d = Dino("Koiflake", PAL, "MarineReptile", 0.46)
    P = smooth([(-4.75, 0, 4.7), (-4.3, 0, 3.5), (-3.1, 0, 2.5), (-1.4, 0, 2.0), (0.4, 0, 2.05), (1.8, 0, 2.75), (2.5, 0, 3.9), (3.0, 0, 5.0)], 12)
    S = serpent(d, P, prof((0, 0.34, 0.34), (0.3, 0.78, 0.8), (0.5, 1.12, 1.16), (0.66, 1.3, 1.36), (0.84, 0.86, 0.92), (1, 0.7, 0.76)),
                body=(0.34, 0.7), tails=3, necks=2, ring=None, fin=None, belly="b", extend=0.4)
    # Koi-Flecken: grosse Schalen über Rücken und Flanke, links und rechts versetzt
    for n, (i, s, r) in enumerate(((2, 1, "gd"), (3, -1, "gd"), (4, -1, "gd"), (4, 1, "bd"), (5, 1, "bd"), (6, -1, "bd"), (7, -1, "bd"),
                                   (7, 1, "gd"), (9, -1, "gd"), (10, 1, "bd"))):
        q = S[i]
        y = max(S[i + e]["w"] for e in (-1, 0, 1)) / 2 + 0.03 + 0.012 * (n % 2)      # Aussenseite steht über allen Nachbarstücken
        d.add(f"ko{n}", "box", (q["L"] * (1.16 + 0.04 * (n % 2)), q["w"] * 0.57, q["h"] * 0.74 + 0.04 * (n % 3) + 0.02), q["at"](0, s * (y - q["w"] * 0.285), q["h"] * 0.18), cols(q["x"], q["y"], q["z"]), r, q["j"])
    for i, L in ((6, 0.95),):       # Rückenflosse
        q = S[i]
        blade(d, f"rf{i}", q["at"](0.2, 0, q["h"] * 0.45), q["at"](-0.45, 0, q["h"] * 0.55 + L), 0.8, (0, 1, 0), 0.13, "gl", q["j"])
    k = dhead(d, (3.1, 0, 4.85), pitch(-4), 1.3, parent=S[-1]["j"], jaw_open=16, skull=(0.92, 0.86, 0.68), snout=(0.92, 0.56, 0.34), bridge=0.75, taper=0.78,
              nose="bump", brow=12, eye=1.3, upper=1, lower=0, tooth=0.11, fang=1.3, cheek=False, top="bd", lip="bd", under="b")
    d.remove(lambda p: p.name in ("hroof", "hju", "su0", "su1", "su2", "su3", "su4", "hbrt", "hnosL", "hnosR"))
    eyes(d, k, 0.86, 1.3, 0.36)
    xe = k.a["xe"]
    for sd, s in SIDES:                                          # zwei kurze Flossenkämme, kleine Barteln
        k.blade(f"fk{sd}", (-0.05, s * 0.3, 0.62), (-0.55, s * 0.55, 1.45), 0.75, (0.2, s, -0.2), 0.14, "gd")
        a = k.p((xe - 0.25, s * 0.24, 0.12))
        d.beam(f"ba{sd}", a, vadd(a, (-0.35, 0.5 * s, -0.28)), 0.1, 0.1, "bd", "Head")
    # Flossenflügel
    nr = norm((0.68, 0.58, 0.2))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    u, w = fit((-0.1, 0.45, 1.0)), fit((-1.0, 0.75, -0.1))
    D = lambda g: vadd(vmul(u, math.cos(math.radians(g))), vmul(w, math.sin(math.radians(g))))  # noqa: E731
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        A, W, n = (0.75, 0.5, 2.9), (0.6, 1.2, 3.75), M(nr)
        jw, jt, jb = f"Wing{sd}", f"WingTip{sd}", f"Wing2{sd}"
        d.joint(jw, "Body", M(A)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(A), M(W), 0.36, 0.36, "gd", jw, extend=0.3)
        low = None
        for i, (g, L) in enumerate(((8, 3.5), (46, 3.7), (86, 3.0))):
            low = petal(d, f"wp{sd}{i}", M(vadd(W, vmul(nr, 0.05 * i))), M(D(g)), n, L, 1.75, "gl" if i != 1 else "g", "g" if i != 1 else "gl", jt, rib="gd")
        tri(d, f"wm{sd}", M(W), low, M((-0.35, 0.5, 2.7)), 0.08, "gl", jw), tri(d, f"wn{sd}", M(W), M((-0.35, 0.5, 2.7)), M(A), 0.08, "gl", jw)
        B, V = (-2.5, 0.32, 2.75), (-2.65, 0.8, 3.2)
        d.joint(jb, "Body", M(B))
        d.beam(f"xa{sd}", M(B), M(V), 0.26, 0.26, "gd", jb, extend=0.25)
        for i, (g, L) in enumerate(((35, 2.4), (78, 2.2))):
            petal(d, f"xp{sd}{i}", M(vadd(V, vmul(nr, 0.05 * i))), M(D(g)), n, L, 1.25, "gl" if i else "g", "g" if i else "gl", jb)
        for nm, pre, H, K, F in (("FlipperFront", "v", (0.95, 0.5, 1.95), (0.8, 0.78, 1.25), (1.4, 0.8, 0.9)),
                                 ("LegUpper", "l", (-1.9, 0.4, 1.9), (-1.95, 0.66, 1.2), (-2.55, 0.68, 0.85))):
            H, K, F = M(H), M(K), M(F)
            j = nm + sd
            d.joint(j, "Body", H)
            d.beam(f"{pre}a{sd}", H, K, 0.44, 0.52, "g", j, up=(1, 0, 0), extend=0.2)
            d.beam(f"{pre}b{sd}", K, F, 0.32, 0.32, "gd", j, extend=0.2)
            for t in range(2):
                d.spike(f"{pre}c{sd}{t}", 0.2, 0.46, vadd(F, (-0.05, (t - 0.5) * 0.18, 0)), norm((0.8, (t - 0.5) * 0.5, -0.6)), "gdd", j)
    # Schneeflocke
    c, nf = vadd(P[0], (-0.1, 0, 1.3)), norm((0.68, -0.72, 0.1))
    d.joint("Flake", S[0]["j"], P[0])
    e2 = norm(vsub((0, 0, 1), vmul(nf, dot((0, 0, 1), nf))))
    e1 = cross(e2, nf)
    for i in range(6):
        a = math.radians(30 + 60 * i)
        o = vadd(vmul(e1, math.cos(a)), vmul(e2, math.sin(a)))
        d.beam(f"sf{i}", c, vadd(c, vmul(o, 1.5)), 0.22, 0.2, "gd", "Flake", up=nf)
        blade(d, f"sg{i}", vadd(c, vmul(o, 0.85)), vadd(c, vmul(o, 1.75)), 0.9, nf, 0.26, "gl", "Flake")
    gem(d, "sm", c, e2, nf, 0.95, 0.36, "bd", "Flake")
    return finish(d, never=("wp", "xp", "wm", "wn", "sb", "ko", "sf"))

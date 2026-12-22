"""Portcullice – Hybrid Blackgate + Crevator, Legendary. Liegt quer im Weg wie ein Riegel, Arme breit aufgestützt.

Erkennungsmerkmal: das Maul ist ein Fallgitter aus Eiszapfen vor einem glühend blauen Rachen. Flügel aus Eisengittern mit Eisfüllung,
zwei nach unten gebogene Eisenhörner, am Schwanz ein Vorhängeschloss mit Schlüsselloch.
Gelenke: Neck, Wing/WingTip, Leg*/Front*, Tail1..4, Lock (Schloss).
"""
from dragons._bausteine import *

PAL = palette(
    (0.52, 0.42, 0.82),            # g   Schieferviolett
    light=(0.68, 0.63, 0.90),      # gl  helles Violett
    dark=(0.33, 0.28, 0.54),       # gd  dunkles Violett
    darker=(0.20, 0.20, 0.30),     # gdd Eisen
    belly=(0.76, 0.96, 1.0),       # b   Eis
    belly_dark=(1.0, 0.72, 0.24),  # bd  Messing
    mouth=(0.30, 0.50, 0.95),
    mouth_dark=(0.12, 0.22, 0.60),
    eye=(0.25, 0.85, 1.0),         # am  blaue Glut
)


def leib(d, Q, n, hip, chest, bevel=1.0, **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), "g", q["j"])
    return S


def eyes(d, k, W, e=1.2, z=0.36, pre="h"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:len(pre) + 2] in tuple(pre + q for q in ("so", "ey", "pu", "sh")))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.065 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def pranke(d, sd, s, names, pre, H, K, F, w, toes=4):
    """Breit aufgestütztes Bein: Oberarm nach aussen, Unterarm steil, grosse Pranke mit Eiskrallen."""
    H, K, F = (mirror(p, s) for p in (H, K, F))
    a, b, c = (f"{n}{sd}" for n in names)
    d.joint(a, "Body", H), d.joint(b, a, K), d.joint(c, b, F)
    d.beam(f"{pre}th{sd}", H, K, w * 1.05, w * 1.15, "g", a, extend=w * 0.3)
    d.box(f"{pre}kn{sd}", (w * 1.1, w * 0.95, w * 0.95), K, "gl", b, rot=roll(45 * s))
    d.beam(f"{pre}sh{sd}", K, F, w * 0.82, w * 0.86, "g", b, up=(1, 0, 0), extend=w * 0.1)
    d.beam(f"{pre}ri{sd}", vlerp(K, F, 0.5), vlerp(K, F, 0.74), w * 1.0, w * 1.04, "gdd", b, up=(1, 0, 0))
    d.box(f"{pre}fo{sd}", (w * 1.25, w * 1.2, w * 0.45), vadd(F, (w * 0.25, 0, 0)), "gd", c)
    for t in range(toes):
        q = -1 + 2 * t / (toes - 1)
        p = vadd(F, (w * 0.82, q * w * 0.44, -0.02))
        d.spike(f"{pre}cl{sd}{t}", w * 0.3, w * 0.75, p, (1, q * 0.3, -0.2), "b", c)


def build():
    d = Dino("Portcullice", PAL, "Sprawler", 0.78)
    Q = [(-8.2, 0, 2.6, 0.45, 0.45), (-7.0, 0, 1.35, 0.7, 0.66), (-5.2, 0, 0.6, 1.05, 0.95), (-3.5, 0, 0.85, 1.7, 1.4), (-2.2, 0, 1.15, 2.2, 1.8), (-0.7, 0, 1.35, 2.1, 1.75),
         (1.0, 0, 1.85, 2.8, 2.4), (2.2, 0, 2.4, 1.9, 1.8), (3.0, 0, 2.7, 1.5, 1.5)]
    S = leib(d, Q, 12, 4, 7, tails=4, necks=1, ring=None, fin=None, belly=None)
    k = dhead(d, (3.05, 0, 2.5), pitch(-2), 2.0, parent=S[-1]["j"], jaw_open=24, skull=(0.95, 1.05, 0.64), snout=(0.95, 0.88, 0.42),
              bridge=0.7, taper=0.95, nose="bump", brow=26, eye=1.05, upper=0, lower=0, jaw=(0.97, 0.2), top="gd", lip="gdd", under="gdd", cheek=False)
    d.remove(lambda p: p.name in ("hroof", "hbrt", "hju"))
    eyes(d, k, 1.05, 1.15, 0.38)
    xe, L = k.a["xe"], k.a["chin"][0]
    # Fallgitter: Eiszapfen hängen aus dem Oberkiefer, Eisenschiene oben und quer, dahinter Glut
    k.box("ra", (0.95, 0.66, 0.5), (0.55, 0, -0.2), "am")
    k.box("sv", (0.16, 0.94, 0.2), (xe - 0.03, 0, 0.02), "gdd")
    k.box("sq", (0.09, 0.92, 0.1), (xe - 0.05, 0, -0.27), "gdd")
    for i in range(5):
        y = -0.36 + 0.18 * i
        k.box(f"za{i}", (0.13, 0.12, 0.3), (xe - 0.05, y, -0.2), "b")
        k.blade(f"zb{i}", (xe - 0.05, y, -0.34), (xe - 0.05, y, -0.74 - 0.12 * (i % 2)), 0.13, (0, 1, 0), 0.12, "b")
    for sd, s in SIDES:
        for i in range(3):
            x = xe - 0.32 - 0.24 * i
            k.blade(f"zs{sd}{i}", (x, s * 0.42, 0.04), (x, s * 0.42, -0.6 + 0.12 * i), 0.16, (0, 1, 0), 0.12, "b")
        k.box(f"sl{sd}", (0.9, 0.07, 0.13), (xe - 0.5, s * 0.44, 0.03), "gdd")
        for i in (0, 1):
            k.blade(f"zu{sd}{i}", (L - 0.1 - 0.3 * i, s * 0.34, -0.05), (L - 0.06 - 0.3 * i, s * 0.35, 0.3 - 0.08 * i), 0.2, (0, 1, 0), 0.14, "w", jaw=True)
        # nach unten gebogene Eisenhörner
        H = smooth([k.p(q) for q in ((-0.1, 0.42 * s, 0.5), (-0.32, 0.95 * s, 0.62), (-0.12, 1.32 * s, 0.2), (0.3, 1.32 * s, -0.25))], 4)
        tube(d, f"ho{sd}", H, [(0.62, 0.62), (0.54, 0.54), (0.44, 0.44), (0.3, 0.3)], "gdd", "Head")
        d.spike(f"hs{sd}", 0.3, 0.7, H[4], vsub(H[4], H[3]), "b", "Head")
    # Eisenbänder und Eiszacken am Rücken
    for i in (3, 5):
        q = S[i + 1]
        d.add(f"eb{i}", "box", (0.4, q["w"] * 1.22, q["h"] * 1.1), q["c"], cols(q["x"], q["y"], q["z"]), "gdd", q["j"])
    for i, (x, z, w) in enumerate(((0.9, 3.15, 1.1), (-0.5, 2.35, 0.9), (-2.0, 2.1, 0.8), (-3.4, 1.6, 0.7))):
        blade(d, f"rz{i}", (x + 0.3, 0, z - 0.15), (x - 0.5, 0, z + w), 0.9, (0, 1, 0), 0.3, "b")
    for sd, s in SIDES:
        d.box(f"sb{sd}", (1.7, 1.25, 1.5), (0.95, 1.5 * s, 2.5), "g", rot=mmul(roll(-28 * s), pitch(-15)))
        d.box(f"sp{sd}", (1.3, 0.34, 1.2), (0.95, 1.98 * s, 2.95), "gl", rot=mmul(roll(-28 * s), pitch(-15)))
        gem(d, f"sn{sd}", (1.0, 2.2 * s, 3.02), (1, 0, 0), norm((0, s * 0.88, 0.47)), 0.5, 0.2, "bd")
        pranke(d, sd, s, ("FrontUpper", "FrontLower", "FrontFoot"), "v", (1.0, 1.6, 2.4), (1.2, 3.4, 2.35), (2.1, 3.95, 0.24), 1.1)
        pranke(d, sd, s, ("LegUpper", "LegLower", "Foot"), "l", (-2.3, 1.0, 1.2), (-1.6, 2.45, 1.6), (-2.3, 2.85, 0.22), 0.95, 3)
    # Gitterflügel
    Sh = (-0.1, 1.15, 3.0)
    u = norm((-0.1, 0.74, 0.67))
    v = norm((-0.83, 0.11, -0.5))
    n = norm(cross(u, v))
    P = lambda a, b, h=0.0: vadd(Sh, vadd(vadd(vmul(u, a), vmul(v, b)), vmul(n, h)))  # noqa: E731
    X = (1.5, 2.9, 4.3, 5.7, 7.1)
    T = (3.0, 3.5, 3.6, 3.3, 2.5)
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        nn = mirror(n, s)
        d.joint(jw, "Body", mirror(Sh, s)), d.joint(jt, jw, mirror(P(2.9, 0), s))
        d.beam(f"wa{sd}", mirror(Sh, s), mirror(P(2.9, 0), s), 0.52, 0.52, "g", jw, up=nn, extend=0.4)
        d.beam(f"wb{sd}", mirror(P(2.9, 0), s), mirror(P(7.1, 0), s), 0.42, 0.42, "g", jt, up=nn, extend=0.4)
        d.spike(f"wd{sd}", 0.4, 1.0, mirror(P(7.2, 0), s), mirror(u, s), "b", jt)
        for i, (a, t) in enumerate(zip(X, T)):                   # Gitterstäbe mit Eisspitzen
            j = jw if i < 1 else jt
            d.beam(f"wg{sd}{i}", mirror(P(a, 0), s), mirror(P(a, t), s), 0.26, 0.3, "gdd", j, up=nn)
            blade(d, f"wh{sd}{i}", mirror(P(a, t - 0.02), s), mirror(P(a, t + 1.0), s), 0.5, nn, 0.24, "gdd" if i % 2 else "b", j)
            if i < 4:                                            # Eisfüllung
                b, q = X[i + 1], (t + T[i + 1]) / 2 - 0.25
                plate(d, f"wi{sd}{i}", mirror(P((a + b) / 2, 0.05), s), mirror(P((a + b) / 2, q), s), b - a, 0.12, nn, "b", jt)
        tri(d, f"wj{sd}", mirror(P(0.1, 0), s), mirror(P(1.5, 0), s), mirror(P(1.5, 2.7), s), 0.12, "b", jw)
        for i, b in enumerate((1.05, 2.2)):                      # Querstäbe
            d.beam(f"wq{sd}{i}", mirror(P(1.2 + 0.1 * i, b), s), mirror(P(7.35, b), s), 0.24, 0.36, "gdd", jt, up=nn)
    # Vorhängeschloss am Schwanz
    e = vadd(Q[0][:3], (-0.1, 0, 0.1))
    d.joint("Lock", S[0]["j"], e)
    for i, (a, b) in enumerate((((-0.5, 0, 0.0), (-0.5, 0, 0.75)), ((0.5, 0, 0.0), (0.5, 0, 0.75)), ((-0.62, 0, 0.0), (0.62, 0, 0.0)))):
        d.beam(f"sa{i}", vadd(e, a), vadd(e, b), 0.26, 0.26, "gdd", "Lock", up=(0, 1, 0))
    c = vadd(e, (0, 0, 1.45))
    d.box("sc", (1.7, 0.7, 1.35), c, "bd", "Lock")
    d.box("sd", (1.8, 0.62, 0.3), vadd(c, (0, 0, -0.45)), "gdd", "Lock")
    d.box("se", (0.42, 0.84, 0.42), vadd(c, (0, 0, 0.22)), "k", "Lock", rot=pitch(45))
    d.box("sf", (0.24, 0.84, 0.6), vadd(c, (0, 0, -0.08)), "k", "Lock")
    return finish(d, neon_names=("hra",), never=("w", "hz", "hs", "ho", "hho", "sb", "sc", "sa", "vth", "vsh", "lth", "lsh"))

"""Excalibrax – Hybrid Crystarion + Vulknight, Secret. Ritterkaiser auf vier Beinen, eine Klaue zum Schwur erhoben.

Erkennungsmerkmal: Schwingen aus zwölf Kristallschwertern (je sechs, mit Goldgriff und Rubinkern), dazwischen rubinrote Haut.
Silberrüstung am Drachenleib, Helmkrone mit rotem Federbusch, der Schwanz endet als grosses Kristallschwert.
Gelenke: Neck..Neck3, Wing/WingTip, Leg*/Front*, Tail1..4, Sword (Schwanzschwert), Plume (Federbusch).
"""
from dragons._bausteine import *

PAL = palette(
    (0.84, 0.87, 0.96),            # g   Silber
    light=(0.97, 0.98, 1.0),       # gl  poliertes Silber
    dark=(0.86, 0.07, 0.20),       # gd  Rubinrot
    darker=(0.46, 0.03, 0.14),     # gdd dunkler Rubin
    belly=(0.66, 0.93, 1.0),       # b   Kristallklinge
    belly_dark=(1.0, 0.77, 0.26),  # bd  Gold
    mouth=(0.95, 0.34, 0.42),
    eye=(1.0, 0.24, 0.34),         # am  leuchtender Rubin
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
    for i, q in enumerate(S):
        if q["w"] > bevel:
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), "g", q["j"])
    return S


def schwert(d, name, a, v, nrm, L, W, j, th=0.16, core=True):
    """Kristallschwert: Goldknauf mit Parierstange, Klinge, Spitze, Rubinkern. a = Mitte der Parierstange."""
    v = norm(v)
    side = norm(cross(nrm, v))
    m = vadd(a, vmul(v, L * 0.74))
    d.beam(name + "p", vadd(a, vmul(side, -W * 0.8)), vadd(a, vmul(side, W * 0.8)), th * 2.6, th * 2.6, "bd", j, up=nrm)
    plate(d, name + "k", a, vadd(m, vmul(v, 0.02)), W, th, nrm, "b", j)
    blade(d, name + "s", m, vadd(a, vmul(v, L)), W, nrm, th, "b", j)
    if core:
        plate(d, name + "r", a, vadd(a, vmul(v, L * 0.62)), W * 0.26, th * 1.85, nrm, "am", j)
    return m


def eyes(d, k, W, e=1.2, z=0.36):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.065 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def build():
    d = Dino("Excalibrax", PAL, "Sauropod", 0.53)
    Q = [(-7.2, 0, 3.1, 0.34, 0.34), (-6.2, 0, 1.9, 0.5, 0.5), (-4.6, 0, 1.75, 0.74, 0.74), (-3.0, 0, 2.7, 1.1, 1.1), (-1.6, 0, 3.55, 1.5, 1.6),
         (-0.2, 0, 3.85, 1.3, 1.25), (1.3, 0, 4.4, 1.95, 2.2), (2.4, 0, 5.5, 1.3, 1.45), (2.5, 0, 6.9, 0.95, 1.05), (2.15, 0, 8.2, 0.82, 0.88), (2.9, 0, 9.15, 0.76, 0.8)]
    S = leib(d, Q, 14, 4, 7, tails=4, necks=3, ring=None, fin="gd", fin_h=0.55, fin_every=2, belly="gd")
    for i, q in enumerate(S):                                    # Rüstungsschienen: poliert und matt im Wechsel
        if i % 2 and q["w"] <= 1.0:
            next(p for p in d.parts if p.name == f"sb{i}").role = "gl"
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.2)), pitch(2), 1.75, parent=S[-1]["j"], jaw_open=14, skull=(0.95, 0.84, 0.64), snout=(1.05, 0.52, 0.34),
              bridge=0.65, taper=0.74, nose="bump", brow=20, eye=1.15, upper=2, lower=1, fang=1.4, top="gl", lip="bd", under="gd", cheek=False)
    d.remove(lambda q: q.name in ("hroof", "hbrt", "hsktop", "hju") or q.name[:3] == "hno" or q.name in ("sf0a", "sf0b", "sf12a", "sf12b"))
    eyes(d, k, 0.84, 1.15, 0.36)
    # Helmkrone: Goldreif mit Zacken, Wangenklappen, Hörner, roter Federbusch
    k.box("kr", (0.78, 0.96, 0.17), (0.0, 0, 0.7), "bd")
    for i, (x, y) in enumerate(((0.36, 0.0), (0.2, 0.42), (0.2, -0.42))):
        k.blade(f"kz{i}", (x, y, 0.74), (x + 0.02, y * 1.3, 1.24 if y else 1.4), 0.32, (1, y * 1.5, 0.1), 0.13, "bd")
    for sd, s in SIDES:
        k.blade(f"wk{sd}", (-0.2, s * 0.46, 0.35), (0.45, s * 0.48, -0.2), 0.46, (0, 1, 0), 0.12, "gl")
        k.horn(f"ho{sd}", (-0.22, s * 0.36, 0.56), (-0.9, s * 0.5, 0.25), 1.55, 0.25, 3, 18, (0, 1, 0), "g", "bd")
    d.joint("Plume", "Head", k.p((-0.05, 0, 0.8)))
    for i, (x, z, a, L) in enumerate(((0.12, 0.76, 78, 1.05), (-0.08, 0.76, 104, 1.45), (-0.24, 0.74, 130, 1.65), (-0.36, 0.66, 156, 1.6))):
        v = (math.cos(math.radians(a)), 0, math.sin(math.radians(a)))
        k.blade(f"fb{i}", (x, 0, z), (x + v[0] * L, 0, z + v[2] * L), 0.56, (0, 1, 0), 0.22 + 0.03 * (i % 2), "gd" if i % 2 == 0 else "am")
    for p in d.parts:
        if p.name[:3] == "hfb":
            p.joint = "Plume"
    # Schwingen aus je sechs Schwertern
    Sh, E, W = (0.85, 0.9, 5.3), (0.05, 2.3, 6.7), (0.3, 3.7, 8.3)
    nr = norm((0.68, 0.58, 0.2))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    u, w = fit((-0.15, 0.4, 1.0)), fit((-1.0, 0.75, 0.0))
    G = ((4, W, 5.4), (30, W, 5.9), (56, W, 5.8), (82, W, 5.3), (103, vlerp(W, E, 0.45), 4.7), (122, vlerp(W, E, 0.95), 4.2))
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        a, e, h = (mirror(p, s) for p in (Sh, E, W))
        n = mirror(nr, s)
        d.joint(jw, "Body", a), d.joint(jt, jw, h)
        d.beam(f"wa{sd}", a, e, 0.56, 0.56, "g", jw, extend=0.3)
        d.beam(f"wb{sd}", e, h, 0.44, 0.44, "g", jw, extend=0.2)
        d.box(f"wh{sd}", (0.6,) * 3, h, "am", jt, rot=rot(roll(45), pitch(35)))
        ends, base = [], []
        for i, (g, p, L) in enumerate(G):
            g = math.radians(g)
            v = vadd(vmul(u, math.cos(g)), vmul(w, math.sin(g)))
            c = vadd(vadd(p, vmul(v, 1.0 if i < 4 else 0.4)), vmul(nr, 0.05 * i))
            j = jt if i < 4 else jw
            schwert(d, f"ws{sd}{i}", mirror(c, s), mirror(v, s), n, L, 0.78, j)
            base.append(p), ends.append(vadd(c, vmul(v, L * 0.62)))
        for i in range(5):                                       # Rubinhaut zwischen den Klingen
            tri(d, f"wm{sd}{i}", mirror(base[i + 1], s), mirror(ends[i], s), mirror(ends[i + 1], s), 0.07, "gd" if i % 2 == 0 else "gdd", jt if i < 3 else jw)
        R0 = mirror((-0.9, 0.6, 4.5), s)
        tri(d, f"wn{sd}", mirror(base[5], s), mirror(ends[5], s), R0, 0.07, "gdd", jw)
        tri(d, f"wo{sd}", e, R0, a, 0.07, "gd", jw)
    # Beine; linke Vorderklaue erhoben
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.5, 0.66, 3.35), (-1.5, 0.86, 1.9), (-1.6, 0.92, 0.17), 1.05, dark="gd", nail="bd", claw=0.34, scale="gd", toes=3)
        d.box(f"sp{sd}", (1.25, 0.34, 1.0), (1.2, 1.02 * s, 4.75), "gl", rot=mmul(roll(-22 * s), pitch(-20)))      # Schulterplatte
        gem(d, f"sr{sd}", (1.2, 1.24 * s, 4.75), (0, 0, 1), (0, s, 0.2), 0.62, 0.14, "am")
    FN = ("FrontUpper", "FrontLower", "FrontFoot")
    drake_leg(d, "R", -1, (1.2, 0.86, 3.7), (1.2, 1.0, 2.05), (1.3, 1.0, 0.16), 0.95, FN, dark="gd", nail="bd", claw=0.34, pre="v", front=True)
    A_, B_, C_, D_ = (1.35, 0.86, 3.9), (2.45, 1.25, 3.05), (3.65, 1.4, 3.85), (4.05, 1.45, 4.3)
    d.joint("FrontUpperL", "Body", A_), d.joint("FrontLowerL", "FrontUpperL", B_), d.joint("FrontFootL", "FrontLowerL", C_)
    d.beam("vthL", vadd(A_, (-0.2, 0, 0.2)), B_, 0.9, 1.1, "g", "FrontUpperL", extend=0.1)
    d.beam("vshL", B_, C_, 0.62, 0.68, "g", "FrontLowerL", extend=0.3)
    d.beam("vfoL", C_, D_, 0.76, 0.42, "gd", "FrontFootL", extend=0.15)
    for t in range(3):
        q = t - 1
        b = vadd(D_, (0.02, 0.26 * q, 0.02))
        e = vadd(b, (0.32, 0.14 * q, 0.26))
        d.beam(f"vtoL{t}", b, e, 0.25, 0.25, "gd", "FrontFootL", extend=0.06)
        d.spike(f"vclL{t}", 0.26, 0.5, e, (0.9, 0.12 * q, -0.3), "bd", "FrontFootL")
    for p in d.parts:                                            # Ferse minimal schmaler: kein Flackern gegen den Lauf
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)
    # Kragen mit Rubin
    q = next(q for q in S if q["j"] == "Neck")
    d.add("kg", "box", (0.34, q["w"] * 1.26, q["h"] * 1.2), q["c"], cols(q["x"], q["y"], q["z"]), "bd", "Neck")
    g = q["at"](0.05, 0, -q["h"] * 0.66)
    gem(d, "ks", g, q["x"], vmul(q["z"], -1), 1.1, 0.22, "bd", "Neck")
    gem(d, "kt", vadd(g, vmul(q["z"], -0.08)), q["x"], vmul(q["z"], -1), 0.74, 0.22, "am", "Neck")
    # Schwanz: grosses Kristallschwert
    e = Q[0][:3]
    v = norm(vsub(e, Q[1][:3]))
    d.joint("Sword", S[0]["j"], e)
    d.box("zg", (0.56,) * 3, e, "am", "Sword", rot=rot(roll(45), pitch(35)))
    schwert(d, "zs", vadd(e, vmul(v, 0.35)), v, (0, 1, 0), 3.6, 0.95, "Sword", th=0.24)
    return finish(d, neon_names=("ksw",), never=("ws", "wm", "wn", "wo", "zs", "zg", "fb", "hfb", "hkr", "hkz", "vth", "vtk", "vsh", "vfo", "lth", "ltk", "lsh", "lfe", "sb", "kg", "ks", "kt", "sp"))

"""Guillokhan – Hybrid Cornukhan + Bladeback (Feuer), Mythic, Grösse 9. Kriegsdrache aus Äxten, Hals zum Schlag zurückgezogen.

Erkennungsmerkmal: ein Kamm aus immer grösseren Axtblättern läuft vom Nacken bis zum Schwanz und endet in einem riesigen Fallbeil.
Die Flügel sind je vier Streitäxte mit scharlachroter Haut dazwischen, die zwei Hörner bilden zusammen eine Doppelaxt.
Gelenke: Neck..Neck3, Wing/WingTip, Leg*/Front*, Tail1..4, Blade (Fallbeil).
"""
from dragons._bausteine import *

PAL = palette(
    (0.40, 0.45, 0.55),            # g   Gunmetal
    light=(0.92, 0.94, 1.0),       # gl  Schneide
    dark=(0.92, 0.13, 0.12),       # gd  Scharlachrot
    darker=(0.21, 0.23, 0.31),     # gdd dunkles Gunmetal
    belly=(0.70, 0.08, 0.11),      # b   Blutrot (Haut, Bauch)
    belly_dark=(1.0, 0.75, 0.22),  # bd  Gold
    mouth=(0.98, 0.42, 0.34),
    eye=(1.0, 0.66, 0.14),         # am  Glut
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


def eyes(d, k, W, e=1.2, z=0.36):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.065 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def ferse(d):
    """Ferse minimal schmaler als der Lauf: kein Flackern."""
    for p in d.parts:
        if p.name[1:3] == "fe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)


def keil(d, name, D, a, b, th, role, j="Body", mat=None):
    """Ein Keil: rechter Winkel bei D, Katheten a und b (Vektoren)."""
    x, z = norm(a), norm(b)
    d.add(name, "wedge", (vlen(a), th, vlen(b)), vadd(D, vmul(vadd(a, b), 0.5)), cols(x, cross(z, x), z), role, j, LOD_CORE, mat)


def axt(d, name, a, v, nrm, W, H, j, th=0.2, role="gdd", inner=0.42, edge="gl", lite=False):
    """Axtblatt: a = Mitte der Wurzel, v = Richtung zur Schneide, W = Breite der Schneide, H = Höhe. 6 Teile, Schneide gewölbt."""
    v = norm(v)
    q = norm(cross(nrm, v))
    w = W * inner
    h = H * 0.78
    plate(d, name + "m", a, vadd(a, vmul(v, h)), w, th, nrm, role, j)
    for e, s in (("l", 1), ("r", -1)):
        D = vadd(vadd(a, vmul(v, h)), vmul(q, s * w / 2))
        keil(d, name + e, D, vmul(q, s * (W - w) / 2), vmul(v, -h), th, role, j)
    if lite:
        e = vadd(a, vmul(v, H * 0.86))
        plate(d, name + "s", vadd(e, vmul(q, -W * 0.54)), vadd(e, vmul(q, W * 0.54)), H * 0.3, th * 1.3, nrm, edge, j)
        return
    # gewölbte Schneide aus drei Streifen
    P = [vadd(a, vadd(vmul(v, y * H), vmul(q, x * W))) for x, y in ((-0.56, 0.7), (-0.24, 0.93), (0.24, 0.93), (0.56, 0.7))]
    for i in range(3):
        plate(d, f"{name}s{i}", vlerp(P[i], P[i + 1], -0.03), vlerp(P[i], P[i + 1], 1.03), H * 0.26, th * (1.3 + 0.06 * (i % 2)), nrm, edge, j)


def build():
    d = Dino("Guillokhan", PAL, "Sauropod", 0.55)
    Q = [(-8.3, 0, 7.6, 0.5, 0.5), (-7.2, 0, 7.1, 0.56, 0.56), (-6.8, 0, 5.4, 0.68, 0.68), (-6.0, 0, 3.6, 0.86, 0.86), (-3.6, 0, 2.9, 1.15, 1.2), (-1.8, 0, 3.5, 1.7, 1.75), (-0.3, 0, 3.6, 1.4, 1.35),
         (1.3, 0, 4.0, 2.05, 2.2), (2.7, 0, 4.9, 1.45, 1.5), (2.5, 0, 6.2, 1.08, 1.12), (1.5, 0, 7.3, 0.94, 0.98), (1.5, 0, 8.5, 0.86, 0.9), (2.5, 0, 9.1, 0.84, 0.86)]
    S = leib(d, Q, 18, 5, 8, bevel=1.35, tails=4, necks=3, ring=None, fin=None, belly="b", up=(-0.3, 0, 1))
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.25)), pitch(-8), 1.75, parent=S[-1]["j"], jaw_open=20, skull=(0.95, 0.86, 0.62), snout=(1.0, 0.56, 0.34), bridge=0.65,
              taper=0.76, nose="bump", brow=24, eye=1.15, upper=3, lower=2, tooth=0.15, fang=1.3, cheek=False, top="gd", lip="bd", under="b")
    d.remove(lambda p: p.name in ("hbrt", "hroof", "hju", "su0", "su1", "su2", "su3", "su4", "su5", "sr17"))
    eyes(d, k, 0.86, 1.2, 0.36)
    # Doppelaxt-Hörner
    k.box("kb", (0.62, 0.98, 0.24), (-0.1, 0, 0.7), "bd")
    for sd, s in SIDES:
        a, v = k.p((-0.12, s * 0.42, 0.78)), k.dir((-0.62, s * 0.8, 0.5))
        n = norm(cross(v, k.dir((-0.35, 0, 1))))
        axt(d, f"ha{sd}", a, v, n, 2.0, 1.5, "Head", th=0.2, role="gdd")
    # Flügel aus je vier Streitäxten
    Sh, E, W = (1.1, 0.95, 4.9), (0.2, 2.3, 6.4), (0.1, 3.5, 7.9)
    nr = norm((0.68, 0.58, 0.2))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    u, w = fit((-0.15, 0.4, 1.0)), fit((-1.0, 0.75, 0.0))
    G = ((2, W, 5.6, 2.5), (37, W, 5.7, 2.5), (72, W, 5.4, 2.4), (104, vlerp(W, E, 0.55), 4.6, 2.2))
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        a, e, h = (mirror(p, s) for p in (Sh, E, W))
        n = mirror(nr, s)
        d.joint(jw, "Body", a), d.joint(jt, jw, h)
        d.beam(f"wa{sd}", a, e, 0.6, 0.6, "g", jw, extend=0.3)
        d.beam(f"wb{sd}", e, h, 0.48, 0.48, "g", jw, extend=0.25)
        d.box(f"wh{sd}", (0.66,) * 3, h, "bd", jt, rot=rot(roll(45), pitch(35)))
        ends = []
        for i, (g, p, L, B) in enumerate(G):
            g = math.radians(g)
            v = vadd(vmul(u, math.cos(g)), vmul(w, math.sin(g)))
            p = vadd(p, vmul(nr, 0.05 * i))
            j = jt if i < 3 else jw
            f = lambda x: mirror(vadd(p, vmul(v, x)), s)  # noqa: E731,B023
            d.beam(f"wg{sd}{i}", f(0), f(L * 0.72), 0.26, 0.3, "bd", j, up=n)                # Stiel
            axt(d, f"wx{sd}{i}", f(L * 0.56), mirror(v, s), n, B, L * 0.44, j, th=0.2, role="g" if i % 2 == 0 else "gdd", inner=0.36)
            ends.append(vadd(p, vmul(v, L * 0.66)))
        for i in range(3):
            tri(d, f"wm{sd}{i}", h, mirror(ends[i], s), mirror(ends[i + 1], s), 0.09, "gd" if i % 2 == 0 else "b", jt if i < 2 else jw)
        R0 = mirror((-1.0, 0.7, 4.4), s)
        tri(d, f"wn{sd}", e, mirror(ends[3], s), R0, 0.09, "gd", jw), tri(d, f"wo{sd}", e, R0, a, 0.09, "b", jw)
        tri(d, f"wq{sd}", h, mirror(ends[3], s), e, 0.09, "b", jw)
    # Kamm: Axtblätter werden nach hinten immer grösser
    for m, (i, W0, H) in enumerate(((15, 0.8, 0.62), (13, 0.95, 0.75), (8, 1.2, 0.95), (7, 1.4, 1.15), (6, 1.6, 1.35), (4, 1.9, 1.6), (2, 2.2, 1.85))):
        q = S[i]
        axt(d, f"rk{m}", q["at"](0, 0.01, q["h"] * 0.4), q["z"], q["y"], W0, H, q["j"], th=0.2 + 0.03 * (m % 2), role="gd" if m % 2 == 0 else "gdd", lite=m < 4)
    # Beine: breit und kampfbereit
    FN = ("FrontUpper", "FrontLower", "FrontFoot")
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.75, 0.8, 3.3), (-1.75, 1.05, 1.85), (-1.9, 1.15, 0.17), 1.1, dark="gdd", nail="bd", claw=0.36, toes=2, scale="gd")
        drake_leg(d, sd, s, (1.35, 0.98, 3.7), (1.4, 1.25, 2.0), (2.0 if s > 0 else 1.35, 1.35, 0.16), 1.02, FN, dark="gdd", nail="bd", claw=0.36, toes=2, pre="v", front=True)
        d.box(f"sp{sd}", (1.35, 0.34, 1.1), (1.3, 1.08 * s, 4.45), "gd", rot=mmul(roll(-22 * s), pitch(-20)))      # Schulterplatte
        gem(d, f"sr{sd}", (1.3, 1.3 * s, 4.45), (0, 0, 1), (0, s, 0.2), 0.7, 0.14, "bd")
    ferse(d)
    # Fallbeil: hängt am Schwanzende, schräge Schneide
    e = Q[0][:3]
    d.joint("Blade", S[0]["j"], e)
    c = vadd(e, (-1.5, 0, 0.1))
    d.beam("fb", vadd(c, (-1.7, 0, 0)), vadd(c, (1.7, 0, 0)), 0.7, 0.5, "bd", "Blade")
    for i, x in enumerate((-1.7, 1.7)):
        d.box(f"fk{i}", (0.36, 0.62, 4.3), vadd(c, (x, 0, -1.75)), "gdd", "Blade")
    x0, x1, z0, z1, zt = -1.4, 1.4, -2.0, -3.3, -0.2           # Klinge hängt nach unten, schräg geschnitten
    P = lambda x, z: vadd(c, (x, 0, z))  # noqa: E731
    d.box("fp", (x1 - x0, 0.26, zt - z0), P((x0 + x1) / 2, (z0 + zt) / 2), "g", "Blade")
    keil(d, "fq", P(x0, z0), (x1 - x0, 0, 0), (0, 0, z1 - z0), 0.26, "g", "Blade")
    v = norm((x1 - x0, 0, z0 - z1))
    plate(d, "fs", vadd(P(x0, z1), vmul(v, 0.0)), vadd(P(x1, z0), vmul(v, 0.0)), 0.95, 0.36, (0, 1, 0), "gl", "Blade")
    gem(d, "fg", P(-0.1, -1.25), (0, 0, 1), (0, 1, 0), 1.1, 0.4, "gd", "Blade")
    # Goldkragen
    q = next(q for q in S if q["j"] == "Neck")
    d.add("kg", "box", (0.34, q["w"] * 1.24, q["h"] * 1.2), q["c"], cols(q["x"], q["y"], q["z"]), "bd", "Neck")
    return finish(d, first=("lcl", "vcl"), never=("lto", "vto", "lfo", "vfo", "hsk", "hsn", "hbr", "hbw", "hjw", "hau", "hkb", "wx", "wg", "wm", "wn", "wo", "wq", "wa", "wb", "rk", "fp", "fq", "fs", "fb", "sb", "ha", "lt", "ls", "lf", "vth", "vtk", "vsh", "vfo", "sp"))

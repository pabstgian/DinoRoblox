"""Sawstinger – Hybrid Bladeback + Splintail (Feuer + Kristall), Epic, Grösse 5. Lauernder Vierbeiner mit Sägeblatt-Schwanz.

Erkennungsmerkmal: der Schwanz biegt sich hoch über den Kopf und trägt ein grosses rundes Sägeblatt mit leuchtender Nabe. Kopf tief,
Hinterteil hoch; zwei harte Klingenflügel stehen wie eine offene Schere, zwei Zangenhörner greifen nach vorne.
Gelenke: Neck, Neck2, Wing/WingTip, Leg*/Front*, Tail1..5, Saw (Sägeblatt, dreht um seine Fläche).
"""
from dragons._bausteine import *

PAL = palette(
    (0.52, 0.58, 0.68),            # g   Stahlgrau
    light=(0.93, 0.95, 1.0),       # gl  polierter Stahl
    dark=(0.86, 0.12, 0.52),       # gd  Magenta
    darker=(0.24, 0.26, 0.36),     # gdd dunkler Stahl
    belly=(0.96, 0.62, 0.84),      # b   helles Pink
    belly_dark=(0.70, 0.76, 0.85), # bd  Klinge
    mouth=(1.0, 0.45, 0.62),
    eye=(1.0, 0.36, 0.78),         # am  Leuchtmagenta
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


def build():
    d = Dino("Sawstinger", PAL, "Sprawler", 0.62)
    Q = [(1.5, 0, 8.55, 0.5, 0.5), (0.2, 0, 9.35, 0.58, 0.58), (-1.8, 0, 9.3, 0.66, 0.66), (-3.6, 0, 8.0, 0.76, 0.76), (-4.0, 0, 6.1, 0.9, 0.9), (-3.0, 0, 4.7, 1.2, 1.2),
         (-1.7, 0, 4.15, 1.55, 1.6), (-0.2, 0, 3.35, 1.2, 1.15), (1.3, 0, 2.75, 1.65, 1.6), (2.5, 0, 2.55, 1.05, 1.1), (3.5, 0, 2.75, 0.85, 0.88)]
    S = leib(d, Q, 15, 6, 8, tails=5, necks=2, ring=None, fin=None, belly=None, up=(1, 0, 0.4), loop=True)
    for i, q in enumerate(S):                                  # Magenta-Fugen am Schwanz, wie bei einem Kabel
        if q["j"][:4] == "Tail" and i % 2 == 0 and i != 4:
            d.add(f"tr{i}", "box", (0.22, q["w"] * 1.24, q["h"] * 1.24), vadd(q["c"], vmul(q["x"], q["L"] / 2)), cols(q["x"], q["y"], q["z"]), "gd", q["j"])
    k = dhead(d, (3.6, 0, 2.5), pitch(3), 1.52, parent=S[-1]["j"], jaw_open=17, skull=(0.95, 0.84, 0.58), snout=(1.05, 0.54, 0.32), bridge=0.65, taper=0.74,
              nose="bump", brow=22, eye=1.15, upper=3, lower=2, tooth=0.14, fang=1.3, cheek=False, top="gdd", lip="gd", under="b")
    d.remove(lambda p: p.name in ("hbrt", "hroof"))
    eyes(d, k, 0.84, 1.2, 0.34)
    for sd, s in SIDES:                                        # Zangen: seitlich heraus, dann nach vorne und innen
        P = [k.p(p) for p in ((-0.15, s * 0.36, 0.5), (0.15, s * 0.95, 0.95), (0.95, s * 1.25, 1.25), (1.75, s * 1.0, 1.3), (2.3, s * 0.45, 1.2))]
        for i, w in enumerate((0.42, 0.38, 0.32)):
            d.beam(f"za{sd}{i}", P[i], P[i + 1], w, w, "gdd" if i == 0 else "gl", "Head", extend=0.12)
        blade(d, f"zb{sd}", P[3], P[4], 0.34, (0, 0.2, 1), 0.3, "gd", "Head")
    for q in S:                                                # helle Bauch- und Kehlplatten
        if q["c"][0] > 0.6 and q["c"][2] < 4:
            t = cross(q["x"], (0, 1, 0))
            d.add(f"bp{round(q['u'] * 100)}", "box", (q["L"] * 0.94, q["w"] * 0.7, 0.2), vadd(q["c"], vmul(t, q["h"] / 2 * (1 if t[2] < 0 else -1))),
                  cols(q["x"], (0, 1, 0), cross(q["x"], (0, 1, 0))), "b", q["j"])
    # Sägezähne auf dem Rücken (Bladeback)
    for i, (x, z, h) in enumerate(((-2.3, 4.85, 0.95), (-1.35, 4.65, 1.0), (-0.45, 4.05, 0.85), (2.3, 3.0, 0.6))):
        a = (x, 0, z)
        j = "Neck" if i == 3 else "Body"
        keil(d, f"rz{i}", vadd(a, (0.5, 0, -0.3)), (-1.0, 0, 0.2), (0.2, 0, h + 0.3), 0.24, "gd" if i % 2 else "gl", j)
    # Klingenflügel: Klinge mit gerader Rückseite, geschliffener Schneide, Schraube am Drehpunkt
    nr = norm((0.66, 0.6, 0.2))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    u = fit((-0.35, 0.62, 1.0))
    v = fit((-1.0, 0.6, -0.35))
    S0 = (1.0, 0.72, 3.5)

    def P(a, b, s, h=0.0):
        return mirror(vadd(S0, vadd(vmul(u, a), vadd(vmul(v, b), vmul(nr, h)))), s)
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        n = mirror(nr, s)
        d.joint(jw, "Body", P(0, 0, s)), d.joint(jt, jw, P(3.4, 0.4, s))
        d.beam(f"wa{sd}", P(-0.3, 0.1, s), P(2.0, 0.1, s), 0.52, 0.52, "gdd", jw, up=n)
        R = ((0.7, 0.1, 1.5), (3.4, 0.0, 2.35), (5.8, 0.15, 1.75), (7.6, 0.6, 0.0))     # a, Rücken, Breite
        for i in range(3):
            (a0, b0, w0), (a1, b1, w1) = R[i], R[i + 1]
            j = jw if i == 0 else jt
            A, B, C, D = P(a0, b0, s), P(a1, b1, s), P(a1, b1 + w1, s), P(a0, b0 + w0, s)
            tri(d, f"wk{sd}{i}", A, B, D, 0.2, "bd", j)
            if w1:
                tri(d, f"wl{sd}{i}", B, C, D, 0.2, "bd", j)
            e0, e1 = P(a0, b0 + w0 - 0.12, s), P(a1, b1 + w1 - (0.12 if w1 else 0), s)
            plate(d, f"we{sd}{i}", vlerp(e0, e1, -0.02), vlerp(e0, e1, 1.02), 0.5, 0.27 + 0.02 * i, n, "gl", j)     # Schneide
            d.beam(f"wr{sd}{i}", P(a0, b0, s), P(a1, b1, s), 0.3, 0.27, "am", j, up=n, extend=0.06)
        tri(d, f"wh{sd}0", P(0.8, 0.5, s), P(1.6, 1.95, s), mirror((-1.5, 0.6, 4.2), s), 0.12, "gd", jw)
        tri(d, f"wh{sd}1", P(0.8, 0.5, s), mirror((-1.5, 0.6, 4.2), s), mirror((0.5, 0.6, 3.4), s), 0.12, "gd", jw)
        for i, g in enumerate((0, 45)):                        # Schraube
            a = math.radians(g)
            o = vmul(vadd(vmul(u, math.cos(a)), vmul(v, math.sin(a))), 0.4)
            plate(d, f"wv{sd}{i}", vsub(P(0.7, 0.35, s), mirror(o, s)), vadd(P(0.7, 0.35, s), mirror(o, s)), 0.8, 0.8 + 0.03 * i, n, "gl", jw)
        plate(d, f"ww{sd}", P(0.4, 0.15, s), P(1.0, 0.55, s), 0.16, 0.96, n, "gdd", jw)
    # Beine: hinten hoch und kräftig, vorne tief gespreizt
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.75, 0.8, 4.0), (-1.7, 1.05, 2.4), (-1.75, 1.1, 0.17), 1.05, dark="gdd", nail="gd", claw=0.4, scale="gd", toes=2)
        drake_leg(d, sd, s, (1.35, 0.95, 2.6), (1.2, 1.55, 1.5), (2.0, 1.65, 0.15), 0.9, ("FrontUpper", "FrontLower", "FrontFoot"), dark="gdd", nail="gd", claw=0.4, toes=2,
                  pre="v", front=True)
    ferse(d)
    # Sägeblatt
    c = (2.55, 0, 7.75)
    n = norm((0.52, -0.85, 0.1))
    e1 = norm(cross(n, (0, 0, 1)))
    e2 = cross(n, e1)
    d.joint("Saw", S[0]["j"], c)
    d.beam("sg", Q[0][:3], c, 0.46, 0.5, "gdd", S[0]["j"], extend=0.3)
    o = lambda a, r, h=0.0: vadd(c, vadd(vmul(vadd(vmul(e1, math.cos(math.radians(a))), vmul(e2, math.sin(math.radians(a)))), r), vmul(n, h)))  # noqa: E731
    r = 1.6
    for i in range(4):
        plate(d, f"sd{i}", o(45 * i, -r), o(45 * i, r), 2 * r * math.tan(math.pi / 8), 0.2 + 0.004 * i, n, "gl", "Saw")
    for i in range(12):
        a = 30 * i
        p, x = o(a, r * 0.9), vsub(o(a + 30, r * 0.9), o(a, r * 0.9))
        keil(d, f"sz{i}", p, x, vmul(norm(cross(x, n)), r * 0.42), 0.18, "bd", "Saw")
    for i in range(2):
        plate(d, f"sn{i}", o(45 * i, -0.72), o(45 * i, 0.72), 1.44 if i else 1.44, 0.3 + 0.02 * i, n, "am", "Saw")
        plate(d, f"sm{i}", o(45 * i, -0.4), o(45 * i, 0.4), 0.8, 0.62 + 0.02 * i, n, "gdd", "Saw")
    return finish(d, first=("lcl", "vcl"), never=("lto", "vto", "lfo", "vfo", "hsk", "hsn", "hbr", "hbw", "hjw", "hau", "sd", "sz", "wk", "wl", "we", "sb", "wa", "sg", "zb", "za"))

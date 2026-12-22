"""Imperimaw – Hybrid Infernarch + Snapwing (Feuer), Secret, Grösse 10. Tyrannen-Kaiser auf zwei dicken Beinen.

Erkennungsmerkmal: der grösste Kiefer von allen, weit offen, mit breitem Unterkiefer und zwei Reihen Goldzähnen. Goldkrone schief
auf dem Kopf, Flammenohren, winzige Arme, zwei kurze breite Flügel mit goldenen Spitzen, dicker Schwanz mit Flammenkamm.
Gelenke: Neck, Neck2, Crown, EarL/R, Arm*, Leg*, Wing/WingTip, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.80, 0.07, 0.26),            # g   Purpurrot
    light=(1.0, 0.50, 0.10),       # gl  Flammenorange
    dark=(0.52, 0.04, 0.24),       # gd  dunkler Purpur
    darker=(0.25, 0.03, 0.16),     # gdd
    belly=(1.0, 0.76, 0.22),       # b   Gold
    belly_dark=(0.88, 0.54, 0.12), # bd  dunkles Gold
    mouth=(1.0, 0.42, 0.46), mouth_dark=(0.42, 0.03, 0.14),
    teeth=(1.0, 0.86, 0.36),       # w   Goldzähne
    eye=(1.0, 0.95, 0.42),         # am  Sonnengelb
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


def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")


def polar(nr):
    """Flügelebene der linken Seite mit Normale nr: f(o, Winkel, r), Winkel 0 = oben, 90 = nach aussen/hinten, 180 = unten."""
    nr = norm(nr)
    e1 = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
    e2 = cross(e1, nr)

    def f(o, a, r, up=0.0):
        a = math.radians(a)
        return vadd(vadd(o, vmul(nr, up)), vadd(vmul(e1, r * math.cos(a)), vmul(e2, r * math.sin(a))))
    return f, nr


def okta(d, name, c, w, h, role, j, up=(0, 0, 1), th=0.03, spin=0.0):
    """Achteck-Trommel aus 2 gekreuzten Quadern; th = Höhenunterschied (gegen Flackern)."""
    R0 = rot_to_dir(up)
    for i in range(2):
        d.add(f"{name}{i}", "box", (w * 0.924, w * 0.924, h - th * i), c, mmul(R0, yaw(spin + 45 * i)), role, j)


def schwinge(d, pre, s, sd, S, E, W, rim, root, w, th, rb, rf, rm, tipl=0.0, lift=0.02):
    """Flughaut mit Arm S-E-W, Fingern W-rim und Haut bis root (Punkte links). rm = Farben der Felder, tipl = Fingerüberstand."""
    S, E, W, root = (mirror(p, s) for p in (S, E, W, root))
    P = [mirror(p, s) for p in rim]
    jw, jt = d.joint(f"Wing{sd}", "Body", S), d.joint(f"WingTip{sd}", f"Wing{sd}", W)
    d.beam(f"{pre}a{sd}", S, E, w * 1.3, w * 1.3, rb, jw, extend=w)
    d.beam(f"{pre}b{sd}", E, W, w, w, rb, jw, extend=w)
    d.box(f"{pre}k{sd}", (w * 1.35,) * 3, W, rf, jt)
    for i, p in enumerate(P):
        d.beam(f"{pre}f{sd}{i}", W, vlerp(W, p, 1.0 + tipl), w * 0.55, w * 0.55, rf, jt)
    for i in range(len(P) - 1):
        tri(d, f"{pre}m{sd}{i}", W, P[i], P[i + 1], th + lift * (i % 2), rm[i % len(rm)], jt)
    tri(d, f"{pre}n{sd}", W, P[-1], E, th, rm[0], jw)
    tri(d, f"{pre}o{sd}", E, P[-1], root, th + lift, rm[-1], jw)
    tri(d, f"{pre}p{sd}", E, root, S, th, rm[0], jw)
    return S, E, W, P, jw, jt


def kranz(d, name, c, up, r, h, n, width, th, role, j, lean=0.18, spin=0.0):
    """Zacken einer Krone: n Klingen im Kreis um c."""
    R0 = rot_to_dir(up)
    for i in range(n):
        a = math.radians(spin + 360 * i / n)
        o = mvec(R0, (math.cos(a), math.sin(a), 0))
        p = vadd(c, vmul(o, r))
        blade(d, f"{name}{i}", p, vadd(p, vadd(vmul(norm(up), h * (1.0 if i % 2 == 0 else 0.72)), vmul(o, lean * h))), width, o, th, role, j)


def ferse(d):
    """Ferse minimal schmaler: kein Flackern gegen den Lauf."""
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)


def build():
    d = Dino("Imperimaw", PAL, "BigTheropod", 0.55)
    Q = [(-8.4, 0, 5.0, 0.5, 0.5), (-6.8, 0, 4.0, 0.95, 0.95), (-4.8, 0, 4.0, 1.5, 1.5), (-2.7, 0, 4.7, 2.0, 2.15), (-1.0, 0, 5.2, 1.85, 1.95),
         (0.9, 0, 5.9, 2.4, 2.6), (2.1, 0, 7.4, 1.75, 1.9), (2.6, 0, 9.0, 1.5, 1.6)]
    S = leib(d, Q, 13, 3, 5, tails=4, necks=2, ring=None, fin=None)
    d.remove(lambda p: p.name in ("su0", "su1", "su2"))
    sc, W = 2.5, 1.12
    k = dhead(d, (2.75, 0, 9.0), pitch(12), sc, parent=S[-1]["j"], jaw_open=36, skull=(1.0, W, 0.8), snout=(1.35, 0.9, 0.42), bridge=0.62, taper=0.84,
              nose="bump", brow=22, eye=1.15, upper=0, lower=0, fang=0, cheek=False, top="gd", lip="bd", under="b", jaw=(1.04, 0.32))
    d.remove(lambda p: p.name in ("hbrt", "hju"))
    eyes(d, k, W, 1.25, 0.42)
    xe, x1 = k.a["xe"], k.a["x1"]
    Lj = xe * 1.04
    for sd, s in SIDES:                                          # Goldzähne: oben fünf, unten vier je Seite, dazu Hauer
        for i, L in enumerate((0.24, 0.3, 0.24, 0.32, 0.46)):
            x = x1 - 0.05 + (xe - x1 - 0.08) * i / 4
            k.fang(f"zo{sd}{i}", x, s * 0.41 * (1.0 if i < 3 else 0.86), 0.02, L, 0.2, lod=LOD_CORE)
        for i, L in enumerate((0.24, 0.3, 0.26, 0.52)):
            x = x1 - 0.02 + (Lj - x1 - 0.08) * i / 3
            k.fang(f"zu{sd}{i}", x, s * 0.4, -0.02, L, 0.2 if i < 3 else 0.24, down=False, jaw=True, lod=LOD_CORE)
        k.box(f"kb{sd}", (0.5, 0.14, 0.44), (0.3, s * 0.52, -0.2), "gd", True)              # Kiefermuskel
    k.fang("zm", xe - 0.02, 0, 0.02, 0.26, 0.2, lod=LOD_CORE)
    # Krone, schief aufgesetzt
    c = k.p((-0.02, -0.1, 0.92))
    up = norm(k.dir((-0.12, -0.3, 1)))
    d.joint("Crown", "Head", c)
    okta(d, "ka", c, 2.3, 0.7, "b", "Crown", up, spin=22.5)
    okta(d, "kv", vadd(c, vmul(up, 0.26)), 1.9, 0.62, "gd", "Crown", up, spin=22.5)
    kranz(d, "kz", vadd(c, vmul(up, 0.2)), up, 1.02, 1.5, 6, 0.95, 0.22, "b", "Crown", spin=8)
    gem(d, "kj", vadd(c, vmul(norm(k.dir((1, -0.12, 0.1))), 1.1)), up, k.dir((1, 0, 0.1)), 0.52, 0.22, "am", "Crown")
    for sd, s in SIDES:                                          # Flammenohren
        j = d.joint(f"Ear{sd}", "Head", k.p((-0.2, s * 0.5, 0.45)))
        for i, (v, L, w, r) in enumerate((((-0.8, 0.75, 0.75), 1.15, 0.5, "gl"), ((-0.95, 0.75, 0.15), 1.0, 0.46, "am"), ((-0.95, 0.6, -0.4), 0.8, 0.42, "gl"))):
            a = k.p((-0.16 - 0.03 * i, s * 0.48, 0.52 - 0.2 * i))
            blade(d, f"oh{sd}{i}", a, vadd(a, vmul(norm(k.dir(mirror(v, s))), L * sc)), w * sc, k.dir((0.8, 0.5 * s, 0.2)), 0.26 + 0.03 * i, r, j)
    # Flügel: kurz und breit, purpurne Haut, goldene Spitzen
    f, nr = polar((0.7, 0.6, 0.2))
    Sh, E, H = (0.3, 1.0, 6.7), (-0.35, 2.3, 8.0), (-0.2, 3.3, 9.0)
    A = (4, 36, 68, 100, 130)
    rim = [f(H, a, 2.9) for a in A]
    for sd, s in SIDES:
        S_, E_, W_, P, jw, jt = schwinge(d, "w", s, sd, Sh, E, H, rim, (-1.7, 0.8, 5.6), 0.42, 0.1, "g", "bd", ("gd", "gl"))
        for i in range(4):
            a = 0.5 * (A[i] + A[i + 1])
            blade(d, f"wg{sd}{i}", mirror(f(H, a, 2.35), s), mirror(f(H, a, 4.0), s), 1.5, mirror(nr, s), 0.2, "b", jt)
    # Beine und Ärmchen
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.5, 1.1, 4.7), (-1.2, 1.45, 2.7), (-0.9, 1.55, 0.26), 1.6, dark="gd", nail="w", claw=0.34, foot=1.15)
        gem(d, f"lg{sd}", (-1.35, 1.98 * s, 4.2), (0, 0, 1), (0, s, 0.12), 0.95, 0.24, "b", f"LegUpper{sd}")
        a, b, e = (mirror(p, s) for p in ((1.6, 1.15, 5.9), (2.15, 1.6, 5.0), (3.1, 1.5, 5.2)))
        ju, jl = d.joint(f"ArmUpper{sd}", "Body", a), d.joint(f"ArmLower{sd}", f"ArmUpper{sd}", b)
        d.beam(f"aa{sd}", a, b, 0.6, 0.66, "g", ju, extend=0.25)
        d.beam(f"ab{sd}", b, e, 0.46, 0.46, "g", jl, extend=0.2)
        for i in range(2):
            d.spike(f"ac{sd}{i}", 0.28, 0.65, vadd(e, (0.05, (i - 0.5) * 0.26, 0)), (0.9, (i - 0.5) * 0.3, -0.5), "w", jl)
    ferse(d)
    # Goldkragen
    q = next(q for q in S if q["j"] == "Neck")
    d.add("kg", "box", (0.4, q["w"] * 1.24, q["h"] * 1.2), q["c"], cols(q["x"], q["y"], q["z"]), "b", "Neck")
    g = q["at"](0.05, 0, -q["h"] * 0.66)
    gem(d, "ks", g, q["x"], vmul(q["z"], -1), 1.4, 0.24, "bd", "Neck")
    gem(d, "kt", vadd(g, vmul(q["z"], -0.1)), q["x"], vmul(q["z"], -1), 0.9, 0.24, "am", "Neck")
    for i in (1, 3, 5):                                          # Goldreifen am Schwanz
        q = S[i]
        d.add(f"gr{i}", "box", (0.3, q["w"] * 1.22, q["h"] * 1.16), q["at"](-q["L"] * 0.45, 0, 0), cols(q["x"], q["y"], q["z"]), "b", q["j"])
    for sd, s in SIDES:                                          # Schulterspangen und Armreifen
        gem(d, f"sg{sd}", (0.95, 1.46 * s, 6.25), (0, 0, 1), (0, s, 0.1), 1.25, 0.26, "b")
        gem(d, f"sh{sd}", (0.95, 1.56 * s, 6.26), (0, 0, 1), (0, s, 0.1), 0.7, 0.26, "am")
        d.beam(f"ar{sd}", (2.45, 1.57 * s, 5.05), (2.7, 1.54 * s, 5.11), 0.6, 0.6, "b", f"ArmLower{sd}")
    # Flammenkamm vom Kreuz bis zur Schwanzspitze
    for i in range(1, 7):
        q = S[i]
        L = (1.3, 1.5, 1.6, 1.6, 1.4, 1.1, 0.8)[i]
        a = q["at"](0, 0, q["h"] * 0.4)
        blade(d, f"fk{i}", a, vadd(a, vadd(vmul(q["z"], L), vmul(q["x"], -0.75 * L))), 0.95, (0, 1, 0), 0.26 + 0.02 * (i % 2), "gl" if i % 2 == 0 else "am", q["j"])
    e = Q[0][:3]
    v = norm(vsub(e, Q[1][:3]))
    for i, (h, L, r) in enumerate(((0.0, 2.2, "gl"), (0.55, 1.6, "am"), (-0.5, 1.5, "am"))):
        blade(d, f"fs{i}", vadd(e, vmul(v, -0.2)), vadd(e, vmul(norm(vadd(v, (0.5 * h, 0, h))), L)), 0.8, (0, 1, 0), 0.3 - 0.03 * i, r, S[0]["j"])
    return finish(d, neon_names=("fk", "oh", "fs"), never=("w", "zo", "zu", "ka", "kz", "fk", "fs", "oh", "hau", "hsk", "hsn", "hbw", "sb", "lth", "ltk", "lsh", "lfe", "aa", "ab", "kg", "ks", "sg"))

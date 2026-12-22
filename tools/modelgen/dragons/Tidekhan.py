"""Tidekhan – Hybrid Glaciakhan + Leviafrost, Secret. Meereskaiser, der aus einer gefrorenen Riesenwelle ragt und auf ihr reitet.

Erkennungsmerkmal: die gefrorene, sich brechende Welle, in deren Kamm er die Klauen schlägt. Unten Fischleib mit breiter Fluke hinter
der Welle, oben Kaiserbrust, zwei gewaltige Flossenschwingen mit Perlmutt-Rippen und Perlen, Dreizack-Krone.
Gelenke: Neck..Neck3, Wing/WingTip, ArmUpper/ArmLower/Hand, Tail1..4, Fluke, Crown.
"""
from dragons._bausteine import *

PAL = palette(
    (0.05, 0.50, 0.58),            # g   Petrol
    light=(1.0, 0.90, 0.97),       # gl  Perlmutt
    dark=(0.03, 0.33, 0.44),       # gd  tiefes Petrol
    darker=(0.03, 0.18, 0.30),     # gdd Tiefsee
    belly=(0.70, 0.95, 1.0),       # b   Eis hell
    belly_dark=(1.0, 0.77, 0.24),  # bd  Gold
    mouth=(0.98, 0.48, 0.66),
    mouth_dark=(0.32, 0.72, 0.95), # pd  Eis tief (Welle)
    teeth=(0.97, 0.99, 1.0),       # w   Gischt
    eye=(0.45, 1.0, 0.90),         # am  Meeresleuchten
)


def leib(d, Q, n, hip, chest, bevel=1.0, rr="g", **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), rr, q["j"])
    return S


def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13, n="a"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"{n}u{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"{n}v{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"{n}w{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")


def polar(nr):
    """Flügelebene der linken Seite mit Normale nr: f(o, Winkel, r), Winkel 0 = oben, 90 = nach aussen/hinten, 180 = unten."""
    nr = norm(nr)
    e1 = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
    e2 = cross(e1, nr)

    def f(o, a, r, up=0.0):
        a = math.radians(a)
        return vadd(vadd(o, vmul(nr, up)), vadd(vmul(e1, r * math.cos(a)), vmul(e2, r * math.sin(a))))
    return f, nr


def welle(d, n, y, w, k, dx, roles, zz=3):
    """Ein Streifen der gefrorenen Welle: volles Profil (Breite w um y), Lippe rollt nach vorne über, Gischt an der Kante."""
    P = lambda x, z: (dx + x * k, y, z * k)  # noqa: E731
    A, B, C, D, E, F, G = P(-5.4, 0), P(-3.4, 1.55), P(-1.0, 3.0), P(1.3, 3.75), P(1.6, 2.0), P(2.5, 0.75), P(4.8, 0)
    M0, M1 = P(-1.6, 0), P(1.8, 0)
    for i, (a, b, c, r) in enumerate(((A, B, M0, 0), (B, C, M0, 0), (C, E, M0, 1), (C, D, E, 0), (M0, E, M1, 1), (E, F, M1, 1), (M1, F, G, 1))):
        tri(d, f"{n}t{i}", a, b, c, w - 0.03 * (i % 3), roles[r])
    L = [P(0.9, 3.5), P(2.5, 3.8), P(3.8, 3.3), P(4.25, 2.35)]
    for i in range(3):
        q = (0.8 - 0.16 * i) * k
        d.beam(f"{n}l{i}", L[i], L[i + 1], w * (1.02 + 0.02 * i), q, roles[0] if i < 2 else roles[1], up=(0, 0, 1) if i < 2 else (1, 0, 0), extend=0.16)
    for i in range(zz):                                          # Gischtzähne
        a = (L[3][0], y + (i - (zz - 1) / 2) * w / zz, L[3][2] + 0.3)
        blade(d, f"{n}g{i}", a, vadd(a, (-0.35 * k, 0, -(1.15 - 0.4 * (i % 2)) * k)), w / zz, (1, 0, 0.1), 0.34, "w")


def build():
    d = Dino("Tidekhan", PAL, "Other", 0.46)
    Q = [(-7.9, 0, 4.7, 0.5, 0.5), (-7.0, 0, 3.0, 0.72, 0.72), (-5.4, 0, 2.05, 1.05, 1.05), (-3.4, 0, 2.3, 1.4, 1.4), (-1.5, 0, 3.3, 1.65, 1.7), (-0.3, 0, 4.9, 1.6, 1.6),
         (0.5, 0, 6.5, 2.35, 2.4), (1.1, 0, 8.0, 1.4, 1.5), (1.0, 0, 9.4, 1.05, 1.12), (1.75, 0, 10.5, 0.95, 1.0)]
    UP = 0.75                                                    # der ganze Drache sitzt so viel höher auf der Welle
    Q = [(x, y, z + UP, w, h) for x, y, z, w, h in Q]
    S = leib(d, Q, 15, 4, 7, bevel=1.25, up=(-0.35, 0, 1), tails=4, necks=3, ring=None, fin="gl", fin_h=0.5, fin_every=2, belly="gl")
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su3", "su4", "su5", "su6") or p.name[:-1] in ("sf0", "sf6", "sf12", "sf14"))
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.25)), pitch(-3), 1.85, parent=S[-1]["j"], jaw_open=16, skull=(0.98, 0.9, 0.66), snout=(1.1, 0.56, 0.35), bridge=0.66,
              taper=0.74, nose="bump", brow=18, eye=1.15, upper=3, lower=0, fang=1.4, cheek=False, top="gd", lip="bd", under="gl")
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "hsktop"))
    eyes(d, k, 0.9, 1.2, 0.37)
    # Dreizack-Krone: Reif und drei Zinken, die mittlere am höchsten
    d.joint("Crown", "Head", k.p((-0.05, 0, 0.66)))
    k.box("kr", (0.8, 1.0, 0.2), (-0.02, 0, 0.7), "bd")
    gem(d, "kj", k.p((0.4, 0, 0.72)), k.dir((0, 0, 1)), k.dir((1, 0, 0)), 0.66, 0.2, "am", "Head")
    cn = k.dir((1, 0, 0.1))
    for i, y in enumerate((-0.42, 0.0, 0.42)):
        h = 1.65 if y == 0 else 1.25
        a, b = k.p((0.0, y * 0.95, 0.72)), k.p((-0.12, y * 1.35, 0.72 + h * 0.62))
        d.beam(f"kz{i}", a, b, 0.24, 0.24, "bd", "Head", up=cn)
        blade(d, f"ks{i}", vadd(b, (0, 0, -0.12)), k.p((-0.2, y * 1.5, 0.72 + h)), 0.72, cn, 0.22, "bd", "Head")
    for p in d.parts:
        if p.name[:2] in ("kj", "ks", "kz") or p.name == "hkr":
            p.joint = "Crown"
    for sd, s in SIDES:                                          # Flossenohren
        k.blade(f"oa{sd}", (-0.15, s * 0.42, 0.42), (-0.95, s * 1.05, 0.72), 0.5, (0.5, 0, 1), 0.12, "gl")
        k.blade(f"ob{sd}", (-0.15, s * 0.42, 0.15), (-0.85, s * 0.98, 0.1), 0.44, (0.5, 0, 1), 0.12, "pd")
    # Flossenschwingen
    f, nr = polar((0.7, 0.58, 0.18))
    Sh, E, W = (0.3, 1.25, 7.0 + UP), (-0.4, 2.6, 8.0 + UP), (-0.1, 3.9, 9.3 + UP)
    T = [f(W, a, r) for a, r in ((2, 5.0), (25, 6.1), (48, 6.5), (71, 6.3), (94, 5.6), (117, 4.7))]
    Ro = (-1.2, 0.9, 4.9 + UP)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        n = M(nr)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(Sh), M(E), 0.8, 0.8, "g", jw, extend=0.4)
        d.beam(f"wb{sd}", M(E), M(W), 0.62, 0.62, "g", jw, extend=0.25)
        d.box(f"wk{sd}", (0.85,) * 3, M(W), "bd", jt, rot=rot(roll(45), pitch(35)))
        for i in range(6):
            d.beam(f"wr{sd}{i}", M(W), M(T[i]), 0.34, 0.34, "gl", jt, up=n)
            d.box(f"wp{sd}{i}", (0.56,) * 3, M(T[i]), "gl", jt, rot=rot(roll(45), pitch(35)))       # Perle
        for i in range(5):
            tri(d, f"wm{sd}{i}", M(W), M(T[i]), M(T[i + 1]), 0.12 + 0.03 * (i % 2), "g" if i % 2 else "pd", jt)
        tri(d, f"wn{sd}", M(W), M(T[5]), M(E), 0.12, "g", jw)
        tri(d, f"wo{sd}", M(E), M(T[5]), M(Ro), 0.15, "pd", jw)
        tri(d, f"wq{sd}", M(E), M(Ro), M(Sh), 0.12, "g", jw)
        # Schulterstück in Gold, Arme, Klauen im Wellenkamm
        d.box(f"sp{sd}", (1.35, 0.4, 1.1), M((0.35, 1.38, 6.75 + UP)), "bd", rot=mmul(roll(-22 * s), pitch(-20)))
        A, B, H = M((0.75, 1.3, 6.2 + UP)), M((1.6, 2.2, 5.0 + UP)), M((3.0, 1.75, 4.65 + UP))
        ju, jl, jh = f"ArmUpper{sd}", f"ArmLower{sd}", f"Hand{sd}"
        d.joint(ju, "Body", A), d.joint(jl, ju, B), d.joint(jh, jl, H)
        d.beam(f"aa{sd}", A, B, 0.85, 0.95, "g", ju, extend=0.25)
        d.beam(f"ab{sd}", B, H, 0.66, 0.72, "g", jl, extend=0.25)
        d.beam(f"ac{sd}", vlerp(B, H, 0.55), vlerp(B, H, 0.85), 0.86, 0.9, "bd", jl)
        d.box(f"ah{sd}", (0.85, 0.85, 0.42), vadd(H, (0.3, 0, -0.08)), "gd", jh, rot=pitch(-14))
        for t in range(3):
            d.spike(f"ad{sd}{t}", 0.3, 0.75, vadd(H, (0.65, 0.28 * (t - 1), -0.15)), (0.8, 0.12 * (t - 1), -0.75), "bd", jh)
    # Brustschmuck
    q = next(q for q in S if q["j"] == "Neck")
    d.add("kg", "box", (0.4, q["w"] * 1.28, q["h"] * 1.2), q["c"], cols(q["x"], q["y"], q["z"]), "bd", "Neck")
    g = q["at"](-0.05, 0, -q["h"] * 0.68)
    gem(d, "ka", g, q["x"], vmul(q["z"], -1), 1.2, 0.24, "bd", "Neck")
    gem(d, "kb", vadd(g, vmul(q["z"], -0.09)), q["x"], vmul(q["z"], -1), 0.8, 0.24, "am", "Neck")
    # Welle: Mitte hoch, Seiten niedriger und versetzt
    welle(d, "ea", 0.0, 3.8, 1.24, 0.0, ("b", "pd"), 5)
    welle(d, "eb", 3.1, 2.7, 0.9, -0.5, ("pd", "b"), 2)
    welle(d, "ec", -3.1, 2.7, 0.9, -0.5, ("pd", "b"), 2)
    # Fluke
    e = Q[0][:3]
    d.joint("Fluke", S[0]["j"], e)
    a, b, c, m, r = (0.35, 0.0, -0.6), (0.2, 2.1, 1.2), (-0.9, 4.1, 2.4), (-0.7, 1.9, 2.0), (-0.35, 0.0, 1.0)
    for sd, s in SIDES:
        M = lambda p: vadd(e, mirror(p, s))  # noqa: E731
        tri(d, f"fa{sd}", M(a), M(b), M(r), 0.22, "g", "Fluke")
        tri(d, f"fb{sd}", M(b), M(m), M(r), 0.22, "pd", "Fluke")
        tri(d, f"fc{sd}", M(b), M(c), M(m), 0.22, "g", "Fluke")
        d.beam(f"fd{sd}0", M(a), M(b), 0.36, 0.36, "gl", "Fluke", extend=0.1)
        d.beam(f"fd{sd}1", M(b), M(c), 0.3, 0.3, "gl", "Fluke", extend=0.1)
    return finish(d, neon_names=("wr", "wp"), first=("sf", "wp", "ad", "sp"), never=("hau", "hsk", "hsn", "hj", "kz", "ks", "hkr", "wa", "wb", "wk", "wm", "wn", "wo", "wq", "wr", "sb", "eat", "ebt0", "ebt1", "ebt3", "ebt5", "ebt6", "ect0", "ect1", "ect3", "ect5", "ect6", "eal", "ebl", "ecl", "f", "aa", "ab", "ah", "kg", "ka", "kb"), keep=160)

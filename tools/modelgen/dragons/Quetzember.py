"""Quetzember – Hybrid Plumazol + Cinderbeak (Tempel + Feuer), Epic, Grösse 5. Vogelschlangen-Drache im Sturzbogen.

Erkennungsmerkmal: schwarzer Halsring mit weissen Aschefedern (Cinderbeak) trennt den karminroten Hals vom türkisen Schlangenleib
(Plumazol). Breite Schwingen aus drei Federreihen von blau nach rot, Haube aus fünf hohen Federn, zwei sehr lange Schmuckfedern.
Gelenke: Neck, Neck2, Crown, Wing/WingTip, LegUpper/LegLower/Foot, Tail1..4, PlumeL/PlumeR (Schmuckfedern).
"""
from dragons._bausteine import *

PAL = palette(
    (0.10, 0.72, 0.72),            # g   Türkis
    light=(0.16, 0.42, 0.94),      # gl  Quetzalblau
    dark=(0.88, 0.10, 0.20),       # gd  Karmin
    darker=(0.12, 0.10, 0.16),     # gdd Kohle
    belly=(0.98, 0.97, 1.0),       # b   Asche weiss
    belly_dark=(1.0, 0.56, 0.12),  # bd  Glutorange
    mouth=(0.96, 0.40, 0.36),
    eye=(1.0, 0.88, 0.28),         # am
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


def keil(d, name, D, a, b, th, role, j="Body", mat=None):
    """Ein Keil: rechter Winkel bei D, Katheten a und b (Vektoren)."""
    x, z = norm(a), norm(b)
    d.add(name, "wedge", (vlen(a), th, vlen(b)), vadd(D, vmul(vadd(a, b), 0.5)), cols(x, cross(z, x), z), role, j, LOD_CORE, mat)


def build():
    d = Dino("Quetzember", PAL, "Pterosaur", 0.42)
    Q = [(-4.4, 0, 1.6, 0.42, 0.42), (-4.2, 0, 3.2, 0.62, 0.62), (-3.3, 0, 4.9, 0.84, 0.86), (-1.7, 0, 6.1, 1.06, 1.1), (0.1, 0, 6.5, 1.42, 1.5), (1.5, 0, 5.95, 1.1, 1.15),
         (2.8, 0, 5.3, 0.92, 0.96), (4.3, 0, 5.4, 0.76, 0.8)]
    S = leib(d, Q, 12, 3, 5, bevel=1.2, tails=4, necks=2, ring=None, fin="gl", fin_h=0.55, fin_every=2, belly="bd", up=(0.3, 0, 1))
    for q, p in ((q, p) for i, q in enumerate(S) for p in d.parts if p.name in (f"sb{i}", f"rb{i}") and q["j"][:4] == "Neck"):
        p.role = "gd"                                          # karminroter Hals
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su3", "su4") or (p.name[:2] == "sf" and int(p.name[2:-1]) > 7))
    k = dhead(d, vadd(Q[-1][:3], (0.02, 0, -0.22)), pitch(-6), 1.55, parent=S[-1]["j"], jaw_open=20, skull=(0.92, 0.82, 0.6), snout=(1.0, 0.5, 0.34), bridge=0.75,
              taper=0.72, nose="flat", brow=20, eye=1.2, upper=2, lower=1, fang=1.0, cheek=False, main="gd", top="gdd", lip="bd", under="bd", hook=0.26)
    d.remove(lambda p: p.name in ("hbrt", "hroof", "hju"))
    eyes(d, k, 0.82, 1.2, 0.34)
    # Federhaube: fünf hohe Federn, fächerförmig
    d.joint("Crown", "Head", k.p((-0.1, 0, 0.6)))
    for i, a in enumerate((-52, -26, 0, 26, 52)):
        r = math.radians(a)
        v = norm(k.dir((-0.15 - 1.0 * abs(math.sin(r)), math.sin(r) * 0.95, math.cos(r))))
        n = norm(cross(v, k.dir((0, math.cos(r), -math.sin(r)))))
        p0 = k.p((-0.12, 0.3 * math.sin(r), 0.55))
        L = (1.75, 2.15, 2.5, 2.15, 1.75)[i]
        m = vadd(p0, vmul(v, L * 0.6))
        plate(d, f"cf{i}", p0, m, 0.34, 0.1 + 0.02 * (i % 2), n, "gl" if i % 2 else "g", "Crown")
        gem(d, f"cg{i}", vadd(p0, vmul(v, L * 0.75)), v, n, 0.86, 0.15 + 0.02 * (i % 2), "gd" if i % 2 == 0 else "bd", "Crown")
    # Halsring aus Kohle mit Aschefedern
    q = next(q for q in S if q["j"] == "Neck")
    c = q["at"](-q["L"] * 0.35, 0, 0)
    d.add("kr", "box", (0.5, q["w"] * 1.3, q["h"] * 1.3), c, cols(q["x"], q["y"], q["z"]), "gdd", "Neck")
    mane(d, "kf", c, q["x"], q["z"], 0.55, 1.75, 8, 1.05, ("b", "b"), "Neck", back=0.5, th=0.11)
    # Schwingen: Arm, darunter drei Reihen Federn (blau, orange, rot)
    A, E, W, X = (0.45, 0.6, 6.85), (-0.4, 1.7, 8.3), (-0.7, 3.2, 9.3), (-1.4, 4.4, 10.3)
    nr = norm((0.66, 0.52, 0.3))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    arm = smooth([A, E, W, X], 24)
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        n = mirror(nr, s)
        d.joint(jw, "Body", mirror(A, s)), d.joint(jt, jw, mirror(W, s))
        for i, (a, b, w) in enumerate(((A, E, 0.46), (E, W, 0.4), (W, X, 0.32))):
            d.beam(f"wa{sd}{i}", mirror(a, s), mirror(b, s), w, w, "gl", jw if i < 2 else jt, extend=0.16)
        for i in range(8):                                     # Schwungfedern
            t = i / 7
            p = arm[round(3 + 21 * t)]
            v = fit((-1.0, 0.1 + 0.75 * t * t, -0.75 + 1.0 * t * t))
            L = 3.0 + 1.1 * t
            j = jw if t < 0.6 else jt
            h = lambda x, i=i: mirror(vadd(vadd(p, vmul(v, x)), vmul(nr, -0.035 * i)), s)  # noqa: E731,B023
            plate(d, f"wf{sd}{i}", h(0.9), h(L * 0.68), 0.92, 0.09, n, "gd", j)
            w = mirror(norm(cross(v, nr)), s)
            keil(d, f"wg{sd}{i}", vadd(h(L * 0.68), vmul(w, 0.46)), vmul(w, -0.92), mirror(vmul(v, L * 0.34), s), 0.09, "gdd" if i % 2 else "gd", j)
            plate(d, f"wo{sd}{i}", h(0.5), h(L * 0.5), 0.84, 0.17, n, "bd", j)
            plate(d, f"wb{sd}{i}", h(-0.05), h(L * 0.27), 0.9, 0.25, n, "gl" if i % 2 else "g", j)
    # Krallenbeine vorne: greifen nach unten vorne
    for sd, s in SIDES:
        H, K, F = ((x, y * s, z) for x, y, z in ((0.5, 0.5, 5.9), (0.25, 0.85, 4.75), (1.2, 0.95, 3.95)))
        ju, jl, jf = f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
        d.beam(f"lt{sd}", H, K, 0.68, 0.85, "g", ju, up=(1, 0, 0), extend=0.2)
        d.beam(f"ls{sd}", K, F, 0.4, 0.42, "bd", jl, extend=0.2)
        d.box(f"lf{sd}", (0.55, 0.55, 0.36), F, "gdd", jf, rot=pitch(-35))
        for i, (y, a) in enumerate(((-0.2, -14), (0.2, 14))):
            b = vadd(F, (0.2, y, -0.08))
            e = vadd(b, (0.42, y * 0.5, -0.22))
            d.beam(f"lz{sd}{i}", b, e, 0.2, 0.2, "bd", jf, extend=0.08)
            d.spike(f"lc{sd}{i}", 0.22, 0.52, e, (0.5, y * 0.4, -0.9), "w", jf)
    # zwei sehr lange Schmuckfedern
    e = Q[0][:3]
    for sd, s in SIDES:
        d.joint(f"Plume{sd}", S[0]["j"], e)
        T = smooth([e, (-4.9, 0.4 * s, 0.4), (-6.0, 0.9 * s, -0.6), (-7.6, 1.3 * s, -0.5), (-8.9, 1.5 * s, 0.2)], 4)
        for i in range(4):
            v = vsub(T[i + 1], T[i])
            n = norm(cross(v, (0.3, 1, 0.3 * s)))
            n = norm(cross(v, n))
            plate(d, f"pf{sd}{i}", vlerp(T[i], T[i + 1], -0.04), vlerp(T[i], T[i + 1], 1.04), (0.3, 0.42, 0.52, 0.6)[i], 0.14, n, ("g", "gl", "g", "gl")[i], f"Plume{sd}")
        v = (-1.0, 0.1 * s, 0.1)
        n = norm(cross(v, cross(v, (0.3, 1, 0.3 * s))))
        c = vadd(T[4], vmul(norm(v), 0.6))
        gem(d, f"pg{sd}", c, v, n, 1.7, 0.2, "gd", f"Plume{sd}"), gem(d, f"ph{sd}", c, v, n, 0.9, 0.3, "am", f"Plume{sd}")
    return finish(d, first=("lc", "lz", "su"), never=("hsk", "hsn", "hbr", "hbw", "hjw", "wf", "wg", "wo", "wb", "wa", "sb", "pf", "pg", "kr", "kf", "cf", "cg", "lt", "ls"))

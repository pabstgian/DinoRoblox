"""Shardhawk – Hybrid Razorquartz + Pyrohawk (Kristall + Feuer), Epic, Grösse 5. Raubvogel-Drache im Augenblick der Landung.

Erkennungsmerkmal: riesige gebogene Kristallkrallen, weit nach vorne gestreckt. Steiler Körper, weisse Brust, die Schwingen aus einzelnen
Citrin-Klingen sind weit nach hinten gelegt, zwei Federklingen über den Augen, Schwanz als gespaltener Fächer aus drei Klingen.
Gelenke: Neck, Neck2, Leg*, Wing/WingTip, Tail1, Tail2.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.76, 0.12),             # g   Citringelb
    light=(0.45, 0.95, 1.0),       # gl  Krallenkristall
    dark=(0.95, 0.47, 0.08),       # gd  Glutorange
    darker=(0.32, 0.17, 0.30),     # gdd Aschviolett
    belly=(1.0, 0.99, 0.95),       # b   Weiss
    belly_dark=(1.0, 0.90, 0.42),  # bd  heller Citrin
    mouth=(0.94, 0.42, 0.40),
    eye=(0.40, 1.0, 1.0),          # am  Kristallblick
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


def build():
    d = Dino("Shardhawk", PAL, "Avian", 0.55)
    Q = [(-2.5, 0, 2.7, 0.4, 0.4), (-1.6, 0, 3.2, 0.72, 0.72), (-0.75, 0, 4.0, 1.2, 1.25), (-0.25, 0, 5.0, 1.12, 1.15), (0.2, 0, 6.2, 1.7, 1.75),
         (0.6, 0, 7.5, 1.0, 1.1), (0.55, 0, 8.6, 0.84, 0.9), (1.15, 0, 9.3, 0.78, 0.84)]
    S = leib(d, Q, 10, 2, 4, tails=2, necks=2, ring=None, fin=None, up=(-1, 0, 0.35))
    for i, q in enumerate(S):                                    # breite weisse Brustschindeln
        if 3 <= i <= 6:
            blade(d, f"bf{i}", q["at"](0.3 * q["L"], 0, -q["h"] * 0.54), q["at"](-0.75 * q["L"], 0, -q["h"] * 0.66), q["w"] * 0.95, vmul(q["z"], -1), 0.2, "b", q["j"])
    W = 0.84
    k = dhead(d, (1.25, 0, 9.1), pitch(-10), 1.4, parent=S[-1]["j"], jaw_open=20, skull=(0.95, W, 0.64), snout=(0.92, 0.54, 0.34), bridge=0.85, taper=0.7,
              nose="flat", brow=24, eye=1.15, upper=1, lower=0, fang=0, hook=0.36, cheek=False, top="gd", lip="gdd", under="b", jaw=(0.86, 0.18))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, W, 1.3, 0.36)
    for sd, s in SIDES:
        k.blade(f"fb{sd}", (0.4, s * 0.42, 0.6), (-0.85, s * 0.85, 1.15), 0.46, (0.2, 0.75 * s, 0.7), 0.15, "gd")        # Federklinge über dem Auge
        k.blade(f"oh{sd}", (-0.15, s * 0.42, 0.3), (-0.95, s * 0.66, 0.05), 0.42, (0.2, s, 0.2), 0.12, "gdd")
    # Schwingen aus Citrin-Klingen
    f, nr = polar((0.6, 0.72, 0.15))
    Sh, E, H = (0.0, 0.8, 6.6), (-1.15, 1.9, 7.5), (-0.95, 2.9, 8.7)
    G = ((30, H, 5.0), (45, H, 5.7), (60, H, 5.7), (75, H, 5.2), (90, vlerp(H, E, 0.35), 4.6), (105, vlerp(H, E, 0.8), 4.0), (121, vlerp(E, Sh, 0.15), 3.2))
    for sd, s in SIDES:
        jw, jt = d.joint(f"Wing{sd}", "Body", mirror(Sh, s)), d.joint(f"WingTip{sd}", f"Wing{sd}", mirror(H, s))
        nm = mirror(nr, s)
        d.beam(f"wa{sd}", mirror(Sh, s), mirror(E, s), 0.56, 0.56, "g", jw, extend=0.3)
        d.beam(f"wb{sd}", mirror(E, s), mirror(H, s), 0.44, 0.44, "g", jw, extend=0.2)
        d.box(f"wh{sd}", (0.56,) * 3, mirror(H, s), "am", jt, rot=rot(roll(45), pitch(35)))
        for i, (a, o, L) in enumerate(G):
            j = jt if i < 4 else jw
            z = 0.05 * i
            p, q, m, t = (mirror(f(o, a, r, z), s) for r in (0.0, L * 0.4, L * 0.68, L))
            plate(d, f"wi{sd}{i}", p, vlerp(p, q, 1.02), 0.9, 0.15 + 0.012 * (i % 2), nm, "gd", j)
            plate(d, f"wm{sd}{i}", q, vlerp(q, m, 1.02), 0.9, 0.18, nm, "g" if i % 2 else "bd", j)
            blade(d, f"wt{sd}{i}", m, t, 0.9, nm, 0.16, "bd" if i % 2 else "g", j)
    # Fänge: kräftige Schenkel, riesige Kristallkrallen
    for sd, s in SIDES:
        fx, fz = (0.35, 0.3) if s > 0 else (0.0, 0.0)
        Hp, K, A, F = (mirror(p, s) for p in ((-0.4, 0.62, 4.0), (0.95 + fx * 0.6, 1.0, 3.75 + fz), (1.5 + fx, 1.25, 2.3 + fz), (2.1 + fx, 1.3, 1.95 + fz)))
        ju, jl, jf = d.joint(f"LegUpper{sd}", "Body", Hp), d.joint(f"LegLower{sd}", f"LegUpper{sd}", K), d.joint(f"Foot{sd}", f"LegLower{sd}", A)
        d.beam(f"lth{sd}", vlerp(Hp, K, -0.15), vlerp(Hp, K, 0.72), 0.95, 1.45, "g", ju, extend=0.1)
        d.beam(f"ltk{sd}", vlerp(Hp, K, 0.4), K, 0.8, 1.0, "g", ju, extend=0.35)
        d.beam(f"lsh{sd}", K, A, 0.52, 0.56, "gdd", jl, up=(1, 0, 0), extend=0.3)
        blade(d, f"lho{sd}", vadd(K, (0.2, 0.3 * s, 0.4)), vadd(K, (0.25, 0.42 * s, -1.0)), 0.95, (0.5, s, 0), 0.2, "b", ju)      # Federhose
        d.beam(f"lfo{sd}", vadd(A, (-0.15, 0, 0)), F, 0.86, 0.62, "gdd", jf, extend=0.2)
        for i, (g, L) in enumerate(((34, 1.0), (0, 1.15), (-34, 1.0))):       # Zehe, dicke Kristallkralle, Spitze
            g = math.radians(g)
            u = (math.cos(g), math.sin(g), 0)
            q = [vadd(vadd(F, (-0.1, 0.32 * (1 - i), 0)), vadd(vmul(u, r * L), (0, 0, z * L))) for r, z in ((0, 0), (0.75, 0.12), (1.65, -0.1), (2.25, -1.35))]
            w = cross((0, 0, 1), u)
            d.beam(f"lk{sd}{i}", q[0], q[1], 0.46, 0.5, "gdd", jf, extend=0.12)
            d.beam(f"lj{sd}{i}", q[1], q[2], 0.52, 0.56, "gl", jf, extend=0.12)
            v = norm(vsub(q[3], q[2]))
            o = vadd(q[2], vmul(v, -0.2))
            blade(d, f"lz{sd}{i}", o, q[3], 0.68, w, 0.3, "gl", jf, mat="Neon")
            blade(d, f"ly{sd}{i}", o, q[3], 0.52, cross(v, w), 0.4, "gl", jf, mat="Neon")
        a = vadd(A, (-0.2, 0, -0.1))
        blade(d, f"lh{sd}", a, vadd(a, (-1.0, 0, -1.3)), 0.6, (0, 1, 0), 0.34, "gl", jf, mat="Neon")
    # Schwanz: gespaltener Fächer aus drei Klingen
    e, j = Q[0][:3], S[0]["j"]
    for i, (y, L) in enumerate(((0.85, 3.0), (0.0, 2.4), (-0.85, 3.0))):
        v = norm((-0.85, 0.8 * y, -0.5))
        n2 = norm((-0.5, -0.9 * y, 0.8))
        a, m, t = vadd(e, vmul(v, -0.3)), vadd(e, vmul(v, L * 0.55)), vadd(e, vmul(v, L))
        w = 1.0
        plate(d, f"za{i}", a, vlerp(a, m, 1.01), w, 0.16 + 0.03 * (i % 2), n2, "gd" if i % 2 else "g", j)
        blade(d, f"zb{i}", m, t, w, n2, 0.16 + 0.03 * (i % 2), "bd", j)
    return finish(d, never=("w", "l", "z", "hfb", "bf", "hau", "hsk", "hsn", "hbw", "sb"))

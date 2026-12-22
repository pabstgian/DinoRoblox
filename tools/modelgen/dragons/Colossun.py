"""Colossun – Hybrid Solkaiser + Monolithar, Secret. Marmorkoloss, sitzt wie ein Tempelbild: Pranken auf den Knien, der
waagrechte Drachenleib und der lange Schwanz liegen dahinter.

Erkennungsmerkmal: weisser Marmor mit leuchtenden Goldrissen, eine Sonne in der Brust, zwei Flügel aus Marmorplatten gerade nach
oben, Strahlenkrone aus sieben Marmorspitzen, am Schwanz ein Marmorblock mit Sonnenbild.
Gelenke: Neck..Neck3, Crown, Wing/WingTip, Leg*/Front*, Tail1..4, Block.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.99, 0.97),             # g   Marmor
    light=(1.0, 1.0, 1.0),         # gl  Marmor hell
    dark=(0.84, 0.84, 0.90),       # gd  Marmor Schatten
    darker=(0.58, 0.40, 0.16),     # gdd Bronze
    belly=(1.0, 0.72, 0.16),       # b   Gold
    belly_dark=(1.0, 0.80, 0.30),  # bd  Hellgold
    mouth=(0.95, 0.46, 0.38),
    eye=(1.0, 0.84, 0.28),         # am  Sonnenlicht
)


def eyes(d, k, W, e=1.2, z=0.36, pw=0.13):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def leib(d, Q, n, hip, chest, bevel=1.0, round_role="g", **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), round_role, q["j"])
    return S


def scheibe(d, name, c, n, r, th, role, j, mat=None):
    """Achteck-Scheibe aus 4 Streifen. Rückgabe: Achsen der Scheibe."""
    n = norm(n)
    u = norm(vsub((0, 0, 1), vmul(n, n[2])))
    v = cross(n, u)
    for i in range(4):
        a = math.radians(45 * i)
        w = vadd(vmul(u, math.cos(a) * r), vmul(v, math.sin(a) * r))
        plate(d, f"{name}{i}", vsub(c, w), vadd(c, w), 2 * r * math.tan(math.pi / 8), th, n, role, j, mat=mat)
    return u, v


def fit(v, n):
    """Richtung v in die Ebene mit Normale n legen."""
    return norm(vsub(v, vmul(n, dot(v, n))))


def riss(d, name, pts, nrm, j, w=0.18, th=0.08):
    """Goldriss: Zickzack aus schmalen Leuchtstreifen auf einer Fläche."""
    for i in range(len(pts) - 1):
        plate(d, f"{name}{i}", pts[i], pts[i + 1], w * (1 - 0.18 * i), th + 0.02 * i, nrm, "am", j)


def build():
    d = Dino("Colossun", PAL, "Sauropod", 0.62)
    Q = [(-8.6, 0, 3.0, 0.6, 0.6), (-7.9, 0, 1.5, 0.75, 0.75), (-6.5, 0, 0.85, 1.05, 1.0), (-4.8, 0, 1.15, 1.6, 1.5), (-3.0, 0, 1.6, 2.2, 2.0), (-1.3, 0, 2.0, 2.2, 2.1), (-0.35, 0, 3.4, 2.0, 1.8),
         (0.1, 0, 5.0, 2.7, 2.2), (0.35, 0, 6.5, 1.45, 1.45), (0.3, 0, 7.8, 1.1, 1.15), (0.9, 0, 8.9, 1.0, 1.05)]
    S = leib(d, Q, 15, 5, 7, bevel=1.5, tails=4, necks=3, ring=None, fin="b", fin_h=0.4, belly="b")
    keepf = (3, 4, 5, 6)
    d.remove(lambda p: (p.name[:2] == "sf" and int(p.name[2:-1]) not in keepf) or p.name in ("su0", "su1", "su2", "su3", "su4", "su5", "su6"))
    k = dhead(d, vadd(Q[-1][:3], (0.15, 0, -0.25)), pitch(-4), 1.95, parent=S[-1]["j"], jaw_open=11, skull=(0.95, 0.9, 0.68), snout=(1.0, 0.58, 0.38), bridge=0.66, taper=0.8,
              nose="bump", brow=14, eye=1.1, upper=2, lower=1, fang=1.2, cheek=False, top="b", lip="b", under="gd", jaw=(0.94, 0.22))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "hsktop"))
    eyes(d, k, 0.9, 1.2, 0.36, 0.11)
    # Strahlenkrone: Goldreif, sieben Marmorspitzen
    d.joint("Crown", "Head", k.p((-0.1, 0, 0.6)))
    n0 = len(d.parts)
    k.box("kr", (0.36, 1.02, 0.24), (0.0, 0, 0.72), "b")
    k.box("ks", (0.2, 0.3, 0.3), (0.2, 0, 0.8), "am", r=roll(45))
    for sd, s in SIDES:
        k.box(f"kt{sd}", (0.36, 0.16, 0.56), (-0.02, s * 0.5, 0.42), "b")
    for i in range(7):
        a = math.radians(90 + 31 * (i - 3))
        v = norm(k.dir((-0.28, math.cos(a), math.sin(a))))
        crystal(d, f"kz{i}", k.p((-0.06, 0.42 * math.cos(a), 0.44 + 0.34 * math.sin(a))), v, (2.5, 2.0, 1.75, 1.3)[abs(i - 3)] * 1.25, 0.42 - 0.02 * abs(i - 3), "gl" if i % 2 else "g", "Crown", tip_role="b", cut=0.4)
    for p in d.parts[n0:]:
        p.joint = "Crown"
    # Brustsonne
    n = norm((1, 0, 0.12))
    c = (1.42, 0, 5.05)
    scheibe(d, "bs", c, n, 0.82, 0.3, "bd", "Body")
    e1, e2 = scheibe(d, "bt", c, n, 0.56, 0.42, "am", "Body")
    for i in range(8):
        a = math.radians(45 * i + 22.5)
        o = vadd(vmul(e1, math.cos(a)), vmul(e2, math.sin(a)))
        blade(d, f"bu{i}", vadd(c, vmul(o, 0.72)), vadd(c, vmul(o, 1.32)), 0.42, n, 0.2, "am" if i % 2 else "b", "Body")
    # Sitzende Beine: Oberschenkel waagrecht nach vorne, Unterschenkel senkrecht; Pranken auf den Knien
    for sd, s in SIDES:
        H, K, F = (-1.0, 1.25 * s, 1.95), (2.15, 1.55 * s, 2.35), (2.2, 1.55 * s, 0.3)
        ju, jl, jf = f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
        d.box(f"ke{sd}", (2.1, 1.05, 2.0), (-1.1, 1.3 * s, 1.55), "g", ju, rot=pitch(8))
        d.beam(f"kf{sd}", H, vadd(K, (0.1, 0, 0)), 1.2, 1.3, "g", ju, extend=0.5)
        d.beam(f"us{sd}", vadd(K, (0, 0, -0.1)), F, 0.95, 0.95, "g", jl, up=(1, 0, 0), extend=0.2)
        d.box(f"ur{sd}", (1.08, 1.08, 0.3), (2.18, 1.55 * s, 0.85), "b", jl)
        d.box(f"fo{sd}", (1.45, 1.15, 0.46), (2.5, 1.58 * s, 0.23), "gd", jf)
        for i in range(3):
            d.spike(f"fc{sd}{i}", 0.3, 0.6, (3.18, (1.58 + (i - 1) * 0.36) * s, 0.18), (1, 0, -0.1), "b", jf)
        A, B, G = (0.15, 1.6 * s, 5.35), (0.1, 2.15 * s, 3.75), (1.75, 1.65 * s, 3.25)
        ju, jl, jf = f"FrontUpper{sd}", f"FrontLower{sd}", f"FrontFoot{sd}"
        d.joint(ju, "Body", A), d.joint(jl, ju, B), d.joint(jf, jl, G)
        d.beam(f"vt{sd}", vadd(A, (0, 0, 0.2)), B, 0.98, 1.15, "g", ju, up=(1, 0, 0), extend=0.25)
        d.beam(f"vu{sd}", B, G, 0.78, 0.82, "g", jl, extend=0.3)
        d.beam(f"vb{sd}", vlerp(B, G, 0.55), vlerp(B, G, 0.8), 0.92, 0.96, "b", jl)
        d.box(f"vf{sd}", (1.1, 0.95, 0.42), (2.35, 1.6 * s, 3.22), "gd", jf, rot=pitch(-4))
        for i in range(3):
            d.spike(f"vc{sd}{i}", 0.26, 0.6, (2.82, (1.6 + (i - 1) * 0.3) * s, 3.2), (0.65, 0, -1), "b", jf)
        d.box(f"sp{sd}", (1.35, 0.4, 1.15), (0.1, 1.72 * s, 5.55), "gl", rot=mmul(roll(-20 * s), pitch(8)))
        gem(d, f"sq{sd}", (0.12, 2.06 * s, 5.6), (0, 0, 1), (0, s, 0.36), 0.72, 0.14, "b")
        # Goldrisse auf Schenkel, Rumpf und Hals
        riss(d, f"ra{sd}", [(-1.7, 1.86 * s, 2.3), (-1.2, 1.86 * s, 1.75), (-0.8, 1.86 * s, 2.05), (-0.3, 1.86 * s, 1.3)], (0, 1, 0), f"LegUpper{sd}")
        riss(d, f"rb{sd}", [(-4.7, 1.14 * s, 1.75), (-4.0, 1.24 * s, 1.2), (-3.5, 1.32 * s, 1.8), (-2.7, 1.34 * s, 1.35)], (0.1, 1, 0), "Body")
        riss(d, f"rd{sd}", [(0.45, 2.33 * s, 4.75), (0.0, 2.42 * s, 4.45), (0.35, 2.5 * s, 4.15), (-0.1, 2.6 * s, 3.8)], (0, 1, 0.27 * s), f"FrontUpper{sd}")
        riss(d, f"rc{sd}", [(2.67, 1.2 * s, 2.0), (2.69, 1.6 * s, 1.65), (2.69, 1.4 * s, 1.2)], (1, 0, 0), f"LegLower{sd}")
    # Flügel: fünf Marmorplatten je Seite, gerade nach oben, Goldadern in den Fugen
    nr = norm((0.66, 0.66, 0.12))
    up = fit((-0.06, 0.1, 1), nr)
    q = cross(up, nr)
    q = q if q[0] < 0 else vmul(q, -1)
    Sh, W = (-0.75, 1.15, 5.7), (-1.0, 2.0, 7.2)
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        M = lambda p: mirror(p, s)  # noqa: E731
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(vadd(Sh, (0.2, -0.3, -0.4))), M(W), 0.75, 0.75, "g", jw, extend=0.3)
        a = vadd(W, vmul(q, 4.1))
        d.beam(f"wb{sd}", M(vadd(W, vmul(q, -0.5))), M(vadd(a, vmul(up, 0.9))), 0.5, 0.5, "g", jt, up=M(nr), extend=0.1)
        for i, (L0, L1) in enumerate(((-0.7, 6.6), (-1.1, 6.0), (-1.3, 5.3), (-1.2, 4.6), (-0.9, 3.9))):
            b = vadd(W, vadd(vmul(q, 0.95 * i), vmul(up, 0.2 * i)))
            p0, p1 = vadd(b, vmul(up, L0)), vadd(b, vmul(up, L1 * 0.8))
            plate(d, f"wf{sd}{i}", M(p0), M(p1), 0.86, 0.36, M(nr), "gl" if i % 2 == 0 else "g", jt)
            blade(d, f"wt{sd}{i}", M(p1), M(vadd(b, vmul(up, L1 + 0.2))), 0.86, M(nr), 0.34, "b" if i % 2 == 0 else "b", jt)
            if i in (0, 2, 4):                                   # Goldader auf der Platte
                g = [vadd(b, vadd(vadd(vmul(q, x), vmul(up, L1 * t)), vmul(nr, 0.17))) for x, t in ((0.36, 0.05), (-0.22, 0.24), (0.2, 0.4), (-0.3, 0.62))]
                riss(d, f"wv{sd}{i}", [M(p) for p in g], M(nr), jt, 0.16, 0.06)
            if i < 4:                                            # Goldfuge
                h = vadd(b, vmul(q, 0.475))
                plate(d, f"wg{sd}{i}", M(vadd(h, vmul(up, L0 * 0.8))), M(vadd(h, vmul(up, L1 * 0.72))), 0.22, 0.2, M(nr), "am", jt)
        tri(d, f"wr{sd}", M(Sh), M(vadd(W, vmul(up, -0.6))), M(vadd(a, vmul(up, 0.3))), 0.2, "gd", jw)
    # Marmorblock mit Sonne am Schwanz
    e = vadd(Q[0][:3], (0, 0, 0.75))
    d.joint("Block", S[0]["j"], Q[0][:3])
    d.box("zb", (1.7, 1.4, 1.7), e, "g", "Block")
    for i, z in enumerate((-0.82, 0.82)):
        d.box(f"zc{i}", (1.9, 1.6, 0.26), vadd(e, (0, 0, z)), "b", "Block")
    for sd, s in SIDES:
        scheibe(d, f"zs{sd}", vadd(e, (0, 0.72 * s, 0)), (0, s, 0), 0.5, 0.16, "am", "Block")
    return finish(d, neon=("am",), never=("hau", "hkr", "hkt", "hks", "hsk", "hbw", "lfo", "vfo", "lfe", "ltk", "vtk", "wf", "wt", "wa", "wb", "wr", "sb", "rb", "ke", "kf", "us", "fo", "vt", "vu", "vf", "kr", "kz", "bs", "bt", "zb"))

"""Kaleidosail – Hybrid Kaleidra + Scorchsail (Kristall + Feuer), Mythic, Grösse 9. Langer Vierbeiner schreitet, Kopf tief, Rücken gewölbt.

Erkennungsmerkmal: riesiges Buntglas-Segel vom Nacken bis zum Schwanz wie ein Kirchenfenster: sieben Spitzbogen-Felder in Bleirahmen,
in jedem ein Rautenglas, in der Mitte eine Fensterrose. Vorne zwei kleine kantige Mosaikflügel, Hörner mit Glasperlen, kleines
Glassegel am Schwanz. Gelenke: Sail, Neck, Neck2, Leg*/Front*, Wing/WingTip, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.14, 0.34, 0.92),            # g   Kobaltblau
    light=(0.30, 0.86, 1.0),       # gl  Glas Türkis
    dark=(1.0, 0.24, 0.36),        # gd  Glas Rubin
    darker=(0.08, 0.12, 0.42),     # gdd Bleirahmen, Nachtblau
    belly=(1.0, 0.96, 0.86),       # b   Milchglas
    belly_dark=(1.0, 0.50, 0.08),  # bd  Orange
    mouth=(0.96, 0.42, 0.44),
    eye=(1.0, 0.86, 0.28),         # am  Bernsteinglas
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


def bein(d, sd, s, H, K, A, F, w, names, pre, fd, main="g", dark="gd", nail="w", claw=1.0):
    """Laufbein: Hüfte, Knie, Ferse, Ballen; fd = Richtung der Zehen."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    up, fd = (0, 0.05, 1), norm(fd)
    m = vlerp(H, K, 0.6)
    d.beam(f"{pre}th{sd}", vadd(H, vmul(norm(vsub(H, K)), w * 0.35)), m, w * 0.95, w * 1.6, main, ju, up=up, extend=w * 0.1)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.4), K, w * 0.76, w * 1.0, main, ju, up=up, extend=w * 0.3)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.56, w * 0.64, main, jl, up=up, extend=w * 0.3)
    d.beam(f"{pre}fe{sd}", A, F, w * 0.5, w * 0.5, dark, jf, up=up, extend=w * 0.26)
    b = vadd(F, vmul(fd, w * 0.6))
    d.beam(f"{pre}fo{sd}", vadd(F, vmul(fd, -w * 0.12)), b, w * 0.8, w * 0.34, dark, jf, up=up)
    for t in (-1, 1):
        d.spike(f"{pre}cl{sd}{t + 1}", w * 0.32 * claw, w * 0.75 * claw, vadd(b, (0, t * w * 0.24, 0)), vadd(fd, (0, t * 0.16, -0.12)), nail, jf)


def okta(d, name, c, w, h, role, j, up=(0, 0, 1), th=0.03, spin=0.0):
    """Achteck-Trommel aus 2 gekreuzten Quadern; th = Höhenunterschied (gegen Flackern)."""
    R0 = rot_to_dir(up)
    for i in range(2):
        d.add(f"{name}{i}", "box", (w * 0.924, w * 0.924, h - th * i), c, mmul(R0, yaw(spin + 45 * i)), role, j)


def build():
    d = Dino("Kaleidosail", PAL, "Sauropod", 0.66)
    Q = [(-8.8, 0, 3.3, 0.3, 0.3), (-7.3, 0, 2.1, 0.5, 0.5), (-5.7, 0, 2.3, 0.85, 0.85), (-4.1, 0, 3.3, 1.2, 1.25), (-2.6, 0, 4.1, 1.55, 1.65), (-0.9, 0, 4.55, 1.35, 1.35),
         (1.0, 0, 4.2, 1.8, 1.95), (2.4, 0, 3.75, 1.2, 1.3), (3.6, 0, 3.45, 0.98, 1.05), (4.7, 0, 3.55, 0.86, 0.92)]
    S = leib(d, Q, 13, 4, 6, tails=4, necks=2, ring=None, fin=None)
    d.remove(lambda p: p.name in ("su0", "su1", "su2"))
    W = 0.86
    k = dhead(d, (4.8, 0, 3.4), pitch(-7), 1.75, parent=S[-1]["j"], jaw_open=15, skull=(0.95, W, 0.64), snout=(1.05, 0.54, 0.34), bridge=0.65, taper=0.76,
              nose="bump", brow=17, eye=1.15, upper=2, lower=1, fang=1.3, cheek=False, top="gdd", lip="bd", under="b")
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, W, 1.25, 0.36)
    for sd, s in SIDES:                                          # kurze Hörner mit Glasperle
        k.horn(f"ho{sd}", (-0.12, s * 0.28, 0.58), (-0.55, s * 0.4, 0.75), 0.95, 0.27, 2, 14, (0, 1, 0), "bd", "bd", 0.75)
        k.box(f"hp{sd}", (0.34, 0.34, 0.34), (-0.68, s * 0.62, 1.22), "gl", r=rot(roll(45), pitch(35)), mat="Neon")
        k.blade(f"oh{sd}", (-0.15, s * 0.4, 0.34), (-0.9, s * 0.8, 0.3), 0.4, (0.3, 0, 1), 0.12, "bd")
    # Buntglas-Segel: alle Bleistege laufen strahlenförmig aus dem Punkt C
    C, n, y = (-1.35, 0, -4.3), 7, (0, 1, 0)
    a0, a1 = 29.0, -34.0
    st = (a0 - a1) / n
    R0 = (8.35, 8.75, 9.05, 9.2, 9.15, 8.9, 8.35, 7.6)
    HH = (2.0, 3.5, 4.8, 5.5, 4.9, 3.6, 2.2)
    COL = (("bd", "gl", "am"), ("gl", "am", "gd"), ("am", "gd", "gl"), ("gd", "gl", "bd"), ("gl", "bd", "am"), ("bd", "am", "gd"), ("gd", "gl", "bd"))
    d.joint("Sail", "Body", (-0.9, 0, 5.0))

    def P(a, r):
        a = math.radians(a)
        return vadd(C, (r * math.sin(a), 0, r * math.cos(a)))
    top = []
    for i in range(n + 1):
        h = min(HH[max(0, i - 1)], HH[min(n - 1, i)]) if 0 < i < n else HH[0 if i == 0 else n - 1] * 0.8
        top.append(R0[i] + h * 0.92)
        a = a0 - st * i
        d.beam(f"gs{i}", P(a, R0[i]), P(a, top[i] + 0.1), 0.34, 0.26, "gdd", "Sail", up=(1, 0, 0))
    for i in range(n):
        a = a0 - st * (i + 0.5)
        r0, h = 0.5 * (R0[i] + R0[i + 1]), HH[i]
        rs = [r0 + 0.15, r0 + h * 0.38, r0 + h * 0.72, min(top[i], top[i + 1]) if i in (0, n - 1) else r0 + h * 0.92]
        rs[3] = max(rs[3], rs[2] + 0.2)
        for z in range(3):
            if z == 1 and i in (0, 6):                           # kleine Randfenster: zwei Gläser
                continue
            rs[z] = rs[1] if z == 2 and i in (0, 6) else rs[z]
            w = 2 * 0.5 * (rs[z] + rs[z + 1]) * math.tan(math.radians(st / 2)) - 0.04
            plate(d, f"gg{i}{z}", P(a, rs[z] - 0.02), P(a, rs[z + 1] + 0.02), w, 0.14 + 0.03 * z + 0.012 * (i % 2), y, COL[i][z], "Sail", mat="Neon")
        apex = P(a, r0 + h * 1.28)                               # Spitzbogen
        w = 2 * rs[3] * math.tan(math.radians(st / 2))
        blade(d, f"gt{i}", P(a, rs[3] - 0.02), apex, w, y, 0.13, COL[(i + 3) % n][1], "Sail", mat="Neon")
        for e, q in enumerate((i, i + 1)):
            d.beam(f"gr{i}{e}", P(a0 - st * q, rs[3]), apex, 0.3 - 0.02 * e, 0.22, "gdd", "Sail", up=(1, 0, 0), extend=0.16)
        c = P(a, r0 + h * 0.55)
        if i == 3:                                               # Fensterrose
            okta(d, "gz", c, 1.55, 0.36, "gdd", "Sail", y, spin=22.5)
            okta(d, "gy", c, 1.2, 0.46, "am", "Sail", y, spin=22.5)
            gem(d, "gx", c, (0, 0, 1), y, 0.86, 0.56, "b", "Sail", mat="Neon")
        else:
            gem(d, f"gw{i}", c, vsub(apex, c), y, 0.95 if 0 < i < 6 else 0.7, 0.3, "b", "Sail", mat="Neon")
    # kleine kantige Mosaikflügel
    f, nr = polar((0.72, 0.6, 0.15))
    Sh, H = (1.7, 0.75, 4.7), (1.45, 1.9, 6.0)
    rim = [f(H, a, r) for a, r in ((-8, 2.3), (30, 3.0), (72, 2.6), (112, 2.7), (150, 2.0))]
    RC = (("gd", "am"), ("am", "gl"), ("bd", "gl"), ("gl", "gd"))
    for sd, s in SIDES:
        m = lambda p: mirror(p, s)  # noqa: E731
        jw, jt = d.joint(f"Wing{sd}", "Body", m(Sh)), d.joint(f"WingTip{sd}", f"Wing{sd}", m(H))
        d.beam(f"wa{sd}", m(Sh), m(H), 0.42, 0.42, "g", jw, extend=0.3)
        for i in range(4):
            u, v = rim[i], rim[i + 1]
            uu, vv = vlerp(H, u, 0.5), vlerp(H, v, 0.5)
            tri(d, f"wi{sd}{i}", m(H), m(uu), m(vv), 0.13 + 0.015 * (i % 2), RC[i][0], jt, mat="Neon")
            tri(d, f"wo{sd}{i}", m(uu), m(u), m(v), 0.17 + 0.025 * (i % 2), RC[i][1], jt, mat="Neon")
            tri(d, f"wp{sd}{i}", m(uu), m(v), m(vv), 0.17 + 0.025 * (i % 2), RC[i][1], jt, mat="Neon")
        for i, p in enumerate(rim):
            d.beam(f"wf{sd}{i}", m(H), m(vlerp(H, p, 1.03)), 0.2, 0.2, "gdd", jt)
            if i < 4:
                d.beam(f"wr{sd}{i}", m(p), m(rim[i + 1]), 0.18, 0.18, "gdd", jt)
        tri(d, f"wq{sd}", m(H), m(rim[4]), m((0.4, 0.8, 4.6)), 0.12, "bd", jw)
        tri(d, f"wz{sd}", m(H), m((0.4, 0.8, 4.6)), m(Sh), 0.12, "bd", jw)
    # Schritt
    HL, FL = ("LegUpper", "LegLower", "Foot"), ("FrontUpper", "FrontLower", "FrontFoot")
    bein(d, "L", 1, (-2.4, 0.75, 3.8), (-1.5, 1.0, 2.55), (-2.1, 1.0, 1.15), (-1.55, 1.02, 0.2), 0.95, HL, "l", (1, 0, 0), dark="gdd", nail="bd", claw=1.15)
    bein(d, "R", -1, (-2.4, 0.75, 3.8), (-2.55, 1.0, 2.3), (-3.95, 1.0, 1.25), (-3.95, 1.02, 0.2), 0.95, HL, "l", (1, 0, 0), dark="gdd", nail="bd", claw=1.15)
    bein(d, "L", 1, (1.1, 0.8, 3.8), (0.55, 1.05, 2.3), (-0.1, 1.05, 1.0), (0.2, 1.05, 0.2), 0.9, FL, "v", (1, 0, 0), dark="gdd", nail="bd", claw=1.15)
    bein(d, "R", -1, (1.1, 0.8, 3.8), (1.75, 1.05, 2.5), (2.5, 1.05, 1.1), (2.75, 1.05, 0.2), 0.9, FL, "v", (1, 0, 0), dark="gdd", nail="bd", claw=1.15)
    # Glassegel am Schwanz
    e, j = Q[0][:3], S[0]["j"]
    for i, (a, L, r) in enumerate(((88, 1.7, "bd"), (122, 2.1, "gl"), (156, 1.8, "am"))):
        v = (math.cos(math.radians(a)), 0, math.sin(math.radians(a)))
        blade(d, f"zs{i}", vadd(e, vmul(v, 0.45)), vadd(e, vmul(v, L)), 1.0, y, 0.16 + 0.03 * i, r, j, mat="Neon")
    for i, a in enumerate((72, 105, 139, 172)):
        v = (math.cos(math.radians(a)), 0, math.sin(math.radians(a)))
        d.beam(f"zb{i}", e, vadd(e, vmul(v, 1.55)), 0.26, 0.18, "gdd", j, up=(1, 0, 0.3))
    return finish(d, never=("gg", "gs", "gt", "gz", "wa", "wi", "wo", "wp", "hau", "hsk", "hsn", "hbw", "sb", "zb", "lth", "ltk", "lsh", "lfe", "vth", "vtk", "vsh", "vfe", "zs"))

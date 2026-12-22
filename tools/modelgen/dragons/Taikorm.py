"""Taikorm – Hybrid Boreastor + Sparkdrake (Eis + Feuer), Legendary, Grösse 7. Donnertrommler tanzt auf einem Bein.

Erkennungsmerkmal: Kranz aus sechs roten Trommeln hinter dem Rücken. Beide Arme mit Trommelstock-Klauen erhoben, linkes Bein im
Tanzschritt angezogen, zwei Wolkenflügel, kurze Dämonenhörner, Schwanzquaste als Trommelschlägel.
Gelenke: Neck, Neck2, ArmUpper/ArmLower/Stick (L/R), Wing/WingTip, Drums (Kranz), Drum1..Drum6, Tail1..3, Mallet.
"""
from dragons._bausteine import *

PAL = palette(
    (0.95, 0.97, 1.0),             # g   Wolkenweiss
    light=(0.56, 0.76, 1.0),       # gl  Wolkenblau
    dark=(0.93, 0.15, 0.17),       # gd  Trommelrot
    darker=(0.40, 0.06, 0.12),     # gdd dunkler Lack
    belly=(1.0, 0.93, 0.74),       # b   Trommelfell
    belly_dark=(1.0, 0.76, 0.16),  # bd  Festgelb
    mouth=(0.96, 0.40, 0.42),
    eye=(1.0, 0.90, 0.16),         # am  Blitzgelb
)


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


def eyes(d, k, W, e=1.2, z=0.36, pup=0.12, ring="gdd"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh") or p.name in ("hroof", "hbrt", "hju"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pup * e, 0.09 * e, 0.19 * e), (x + 0.065 - pup * e / 2, s * (y + 0.07 - 0.045 * e), z), "k")


def polar(nr):
    """Flügelebene der linken Seite mit Normale nr: f(o, Winkel, r, up), Winkel 0 = oben, 90 = nach aussen/hinten, up = Versatz."""
    nr = norm(nr)
    e1 = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
    e2 = cross(e1, nr)

    def f(o, a, r, up=0.0):
        a = math.radians(a)
        return vadd(vadd(o, vmul(nr, up)), vadd(vmul(e1, r * math.cos(a)), vmul(e2, r * math.sin(a))))
    return f, nr


def bein(d, sd, s, H, K, A, F, w, names, pre, fd, main="g", dark="gd", nail="w", toes=3, claw=1.0, spread=0.24):
    """Bein in freier Haltung: Hüfte, Knie, Ferse, Ballen (linke Seite); fd = Richtung der Zehen."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    up, fd = (0, 0.05, 1), norm(fd)
    if abs(norm(vsub(K, H))[2]) > 0.8 or abs(norm(vsub(A, K))[2]) > 0.8:
        up = (1, 0.05, 0)
    m = vlerp(H, K, 0.6)
    d.beam(f"{pre}th{sd}", vadd(H, vmul(norm(vsub(H, K)), w * 0.3)), m, w * 0.98, w * 1.5, main, ju, up=up, extend=w * 0.1)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.4), K, w * 0.8, w * 1.0, main, ju, up=up, extend=w * 0.3)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.6, w * 0.66, main, jl, up=up, extend=w * 0.3)
    if vlen(vsub(F, A)) > w * 0.35:
        d.beam(f"{pre}fe{sd}", A, F, w * 0.52, w * 0.54, dark, jf, up=up, extend=w * 0.24)
    b = vadd(F, vmul(fd, w * 0.6))
    q = norm(cross((0, 0, 1), fd)) if abs(fd[2]) < 0.9 else (0, 1, 0)
    d.beam(f"{pre}fo{sd}", vadd(F, vmul(fd, -w * 0.2)), b, w * 0.86, w * 0.36, dark, jf, up=cross(fd, q))
    for i in range(toes):
        t = -1 + 2 * i / (toes - 1)
        d.spike(f"{pre}cl{sd}{i}", w * 0.3 * claw ** 0.5, w * 0.72 * claw, vadd(b, vmul(q, t * w * 0.3)), vadd(fd, vadd(vmul(q, t * spread), (0, 0, -0.14))), nail, jf)


def sechs(d, name, c, n, up, r, th, role, j="Body", mat=None):
    """Sechseckige Scheibe oder Trommel (3 gedrehte Quader) mit Achse n."""
    n = norm(n)
    x = norm(vsub(up, vmul(n, dot(up, n))))
    R0 = cols(x, cross(n, x), n)
    for i in range(3):
        d.add(f"{name}{i}", "box", (2 * r, 1.155 * r, th - 0.02 * i), c, mmul(R0, yaw(60 * i)), role, j, LOD_CORE, mat)


def build():
    d = Dino("Taikorm", PAL, "BigTheropod", 0.75)
    Q = [(-5.0, 0, 4.3, 0.36, 0.36), (-4.5, 0, 3.0, 0.46, 0.46), (-3.1, 0, 2.6, 0.7, 0.7), (-1.6, 0, 3.3, 1.15, 1.15), (-0.5, 0, 4.3, 1.75, 1.8), (-0.1, 0, 5.4, 1.4, 1.4), (0.35, 0, 6.6, 1.95, 1.9),
         (0.45, 0, 7.8, 1.15, 1.2), (0.4, 0, 8.8, 0.92, 0.95), (0.95, 0, 9.6, 0.86, 0.88)]
    S = leib(d, Q, 15, 4, 7, tails=3, necks=2, up=(-0.8, 0, 1), ring=None, fin="gd", fin_h=0.45, fin_every=2, belly="gl")
    d.remove(lambda p: p.name[:3] in ("sf8", "sf6") or p.name[:4] == "sf10" or p.name in ("su0", "su1", "su2"))
    k = dhead(d, (1.0, 0, 9.35), pitch(-4), 1.85, parent=S[-1]["j"], jaw_open=24, skull=(0.94, 0.92, 0.68), snout=(0.92, 0.6, 0.36), bridge=0.7, taper=0.82, nose="bump",
              brow=20, eye=1.2, upper=2, lower=1, fang=1.7, cheek=False, top="gd", lip="gd", under="gl")
    eyes(d, k, 0.92, 1.3, 0.38)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (0.05, s * 0.3, 0.62), (0.1, s * 0.55, 0.85), 0.95, 0.34, 2, 20, (s, 0, 0), "bd", "bd", 0.6)
        k.blade(f"oh{sd}", (-0.2, s * 0.44, 0.35), (-0.85, s * 1.0, 0.55), 0.5, (0.5, s * 0.1, 0.8), 0.16, "gd")
        k.box(f"rb{sd}", (0.3, 0.06, 0.12), (0.42, s * 0.36, 0.16), "gd", r=pitch(-12))                 # Kriegsbemalung
    # Trommelkranz
    c, nr = (-1.95, 0, 6.6), norm((1, 0, 0.12))
    d.joint("Drums", "Body", c)
    R, W = 4.05, 37.2
    up = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
    rp = lambda a, r=R: vadd(c, vadd((0, r * math.cos(math.radians(a)), 0), vmul(up, r * math.sin(math.radians(a)))))  # noqa: E731
    d.beam("ts", (-0.2, 0, 6.3), c, 0.6, 0.6, "gdd", "Drums")
    A = [-3 + W * i for i in range(6)]
    for i, a in enumerate(A):
        if i < 5:
            d.beam(f"tr{i}", rp(a), rp(a + W), 0.3, 0.3, "bd", "Drums", up=nr, extend=0.12)
        j = f"Drum{i + 1}"
        d.joint(j, "Drums", rp(a))
        o = vsub(rp(a, 1), rp(a, 0))
        sechs(d, f"dk{i}", rp(a), nr, o, 1.08, 1.0, "gd", j)
        sechs(d, f"df{i}", rp(a), nr, o, 0.84, 1.16, "b", j)
        gem(d, f"dg{i}", rp(a), up, nr, 0.9, 1.26, "bd", j)
    for i in (1, 4):
        d.beam(f"tb{i}", c, rp(A[i]), 0.26, 0.26, "gdd", "Drums", up=nr)
    # Wolkenflügel: Wolkenballen in einer Ebene, jeder mit blauem Rand
    f, wn = polar((0.72, 0.52, 0.2))
    Sh = (0.1, 0.85, 6.5)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(f(Sh, 98, 1.7)))
        d.beam(f"wa{sd}", M(Sh), M(f(Sh, 98, 2.4)), 0.4, 0.4, "gl", jw, extend=0.2)
        for i, (g, r, z) in enumerate(((116, 1.5, 0.95), (108, 2.9, 1.25), (118, 4.3, 1.0))):
            sechs(d, f"wc{sd}{i}", M(f(Sh, g, r, 0.05 * i)), M(wn), (0, 0, 1), z, 0.5 - 0.03 * i, "g", jw if i == 0 else jt)
            sechs(d, f"wd{sd}{i}", M(f(Sh, g + 2.5, r + 0.02, 0.05 * i)), M(wn), (0, 0, 1), z + 0.26, 0.3 - 0.03 * i, "gl", jw if i == 0 else jt)
        # Arme erhoben, in jeder Klaue ein Schlägel
        a, b, h = M((0.75, 1.0, 6.9)), M((1.25, 2.05, 6.6)), M((1.7, 2.75, 7.7) if s > 0 else (2.45, 2.35, 6.85))
        ju, jl, js = f"ArmUpper{sd}", f"ArmLower{sd}", f"Stick{sd}"
        d.joint(ju, "Body", a), d.joint(jl, ju, b), d.joint(js, jl, h)
        d.box(f"ap{sd}", (0.95, 0.6, 0.95), a, "gd", ju, rot=pitch(45))
        d.beam(f"aa{sd}", a, b, 0.62, 0.68, "g", ju, extend=0.25), d.beam(f"ab{sd}", b, h, 0.5, 0.54, "g", jl, up=(1, 0, 0), extend=0.25)
        d.beam(f"am{sd}", vlerp(b, h, 0.55), vlerp(b, h, 0.8), 0.66, 0.68, "bd", jl, up=(1, 0, 0))
        v = norm((0.35, 0.3, 0.9)) if s > 0 else norm((0.75, -0.2, 0.7))
        e = vadd(h, vmul(v, 1.9))
        d.add(f"ah{sd}", "box", (0.62, 0.62, 0.55), h, rot_to_dir(v), "gd", js)
        d.beam(f"as{sd}", vadd(h, vmul(v, -0.5)), e, 0.26, 0.26, "bd", js, up=(1, 0, 0))
        for i in range(2):
            d.add(f"ak{sd}{i}", "box", (0.74, 0.74, 0.66 - 0.05 * i), e, mmul(rot_to_dir(v), yaw(45 * i)), "gd", js)
        for t in (-1, 0, 1):
            d.spike(f"ac{sd}{t + 1}", 0.2, 0.5, vadd(h, vadd(vmul(v, 0.16), (0.26, 0.2 * t, 0))), (0.9, 0.3 * t, 0.25), "w", js)
        gem(d, f"hg{sd}", (-0.5, 1.06 * s, 4.45), (0, 0, 1), (0, s, 0), 0.95, 0.24, "gd")
    # Standbein rechts, Tanzbein links angezogen
    N3 = ("LegUpper", "LegLower", "Foot")
    bein(d, "R", -1, (-0.4, 0.62, 4.0), (0.35, 0.75, 2.45), (-0.55, 0.5, 1.1), (-0.15, 0.42, 0.22), 1.12, N3, "l", (1, 0, 0), claw=1.1)
    bein(d, "L", 1, (-0.4, 0.62, 4.0), (1.15, 1.3, 3.75), (1.35, 1.25, 2.35), (1.75, 1.2, 1.95), 1.06, N3, "l", (0.9, 0, -0.35), claw=1.1)
    # Festschärpe am Hals
    q = next(q for q in S if q["j"] == "Neck")
    d.add("kg", "box", (0.4, q["w"] * 1.3, q["h"] * 1.24), q["c"], cols(q["x"], q["y"], q["z"]), "gd", "Neck")
    d.add("kb", "box", (0.2, q["w"] * 1.38, q["h"] * 1.32), q["c"], cols(q["x"], q["y"], q["z"]), "bd", "Neck")
    # Schwanz: Quaste als Schlägel
    e = Q[0][:3]
    v = norm(vsub(e, Q[1][:3]))
    d.joint("Mallet", S[0]["j"], e)
    d.beam("zr", vadd(e, vmul(v, -0.1)), vadd(e, vmul(v, 0.25)), 0.62, 0.62, "bd", "Mallet", up=(1, 0, 0))
    m = vadd(e, vmul(v, 0.68))
    for i in range(2):
        d.add(f"zk{i}", "box", (1.15 - 0.03 * i, 1.15 - 0.03 * i, 1.0 - 0.06 * i), m, mmul(rot_to_dir(v), yaw(45 * i)), "gd", "Mallet")
    for i in range(4):
        o = mvec(mmul(rot_to_dir(v), yaw(90 * i + 20)), (1, 0, 0))
        a = vadd(m, vadd(vmul(v, 0.42), vmul(o, 0.32)))
        blade(d, f"zq{i}", a, vadd(a, vadd(vmul(v, 1.25), vmul(o, 0.4))), 0.62, o, 0.2, "bd" if i % 2 else "am", "Mallet")
    return finish(d, never=("dk", "df", "tr", "ts", "wc", "wd", "sb", "hau", "hsk", "hsn", "hbw", "l", "aa", "ab", "ah", "as", "ak", "zk", "zr"))

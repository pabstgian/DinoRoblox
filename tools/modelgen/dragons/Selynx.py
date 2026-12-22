"""Selynx – Hybrid Selendrake + Frostlynx, Legendary. Schreitender Mondluchs-Drache, die linke Pfote erhoben.

Erkennungsmerkmal: grosser rotgoldener Vollmond-Ring um den Schwanz, überragt die Flügel. Flügel aus je drei gestaffelten Mondsicheln,
Luchsohren als kleine Monde, Backenbart (Frostlynx), hoch getragener Schwanz mit grosser Sichel.
Gelenke: Neck, Neck2, EarL/R, Wing/WingTip, Leg*/Front*, Tail1..3, Ring (Vollmond-Ring, darf drehen).
"""
from dragons._bausteine import *

PAL = palette(
    (0.97, 0.95, 0.99),            # g   Perlweiss
    light=(1.0, 0.80, 0.70),       # gl  Rotgold hell
    dark=(0.95, 0.56, 0.44),       # gd  Rotgold
    darker=(0.46, 0.20, 0.27),     # gdd dunkles Kupfer
    belly=(1.0, 0.89, 0.84),       # b   Perlrosa
    belly_dark=(0.80, 0.40, 0.34), # bd  Kupfer
    mouth=(0.95, 0.42, 0.55),
    eye=(0.36, 0.98, 0.95),        # am  Luchsauge, Mondlicht
)


def leib(d, Q, n, hip, chest, bevel=1.0, frole="g", **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), frole, q["j"])
    return S


def eyes(d, k, W, e=1.2, z=0.36, pw=0.11):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.2 * e), (x + 0.065 - 0.1 * e, s * (y + 0.07 - 0.045 * e), z), "k")


def bein(d, sd, s, H, K, A, F, w, names, pre, fd, main="g", dark="gd", nail="w", shin=None, fs=1.0, claws=2, thigh=1.6):
    """Laufbein: Hüfte, Knie, Ferse, Ballen; fd = Richtung der Zehen, fs = Grösse der Pfote."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    up, fd = (0, 0.05, 1), norm(fd)
    m = vlerp(H, K, 0.6)
    d.beam(f"{pre}th{sd}", vadd(H, vmul(norm(vsub(H, K)), w * 0.35)), m, w * 0.95, w * thigh, main, ju, up=up, extend=w * 0.1)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.4), K, w * 0.76, w * 1.0, main, ju, up=up, extend=w * 0.3)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.58, w * 0.66, shin or main, jl, up=up, extend=w * 0.3)
    d.beam(f"{pre}fe{sd}", A, F, w * 0.5, w * 0.5, dark, jf, up=up, extend=w * 0.26)
    b = vadd(F, vmul(fd, w * 0.6 * fs))
    d.beam(f"{pre}fo{sd}", vadd(F, vmul(fd, -w * 0.18)), b, w * 0.8 * fs, w * 0.36 * fs, dark, jf, up=up)
    for t in range(claws):
        q = -1 + 2 * t / (claws - 1)
        d.spike(f"{pre}cl{sd}{t}", w * 0.26 * fs, w * 0.6 * fs, vadd(b, (0, q * w * 0.27 * fs, -0.02)), vadd(fd, (0, q * 0.16, -0.12)), nail, jf)


def ebene(nr, u, w):
    """Flügelebene mit Normale nr (links). v(g) = Richtung: 0 Grad = u (hoch), 90 Grad = w (nach hinten), alles in der Ebene."""
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    u, w = fit(u), fit(w)
    w = norm(vsub(w, vmul(u, dot(u, w))))
    return lambda g: vadd(vmul(u, math.cos(math.radians(g))), vmul(w, math.sin(math.radians(g))))


def bogen(c, u, w, r, a0, a1, n):
    """n+1 Punkte auf einem Kreisbogen um c in der Ebene u/w."""
    A = [math.radians(a0 + (a1 - a0) * i / n) for i in range(n + 1)]
    return [vadd(c, vadd(vmul(u, r * math.cos(a)), vmul(w, r * math.sin(a)))) for a in A]


def mond(d, name, c, P, w, th, j, role):
    """Glatte Mondsichel um c: P = Aussenkante. Mitte gleich breite Platten (Innenkante läuft durch), je zwei Endstücke als Dreiecke zur Spitze."""
    n = len(P) - 1
    inn = lambda p, q: vadd(p, vmul(norm(vsub(c, p)), q))  # noqa: E731
    for i in range(2, n - 2):
        a, b = P[i], P[i + 1]
        o = norm(vsub(c, vlerp(a, b, 0.5)))
        plate(d, f"{name}s{i}", vadd(a, vmul(o, w / 2)), vadd(b, vmul(o, w / 2)), w, th + 0.02 * (i % 2), norm(cross(vsub(b, a), o)), role, j)
    for e, (p, m, t) in enumerate(((P[2], P[1], P[0]), (P[n - 2], P[n - 1], P[n]))):
        tri(d, f"{name}t{e}", p, inn(p, w * 1.02), t, th, role, j)
        tri(d, f"{name}u{e}", p, m, t, th, role, j)


def build():
    d = Dino("Selynx", PAL, "Sprawler", 0.75)
    Q = [(-5.9, 0, 7.4, 0.36, 0.36), (-6.55, 0, 6.0, 0.42, 0.42), (-6.0, 0, 4.6, 0.5, 0.5), (-4.6, 0, 3.6, 0.64, 0.64), (-2.9, 0, 3.2, 1.2, 1.3),
         (-1.1, 0, 2.95, 0.92, 0.95), (1.0, 0, 3.25, 1.3, 1.6), (2.0, 0, 3.9, 0.95, 1.1), (2.6, 0, 4.85, 0.74, 0.82), (3.3, 0, 5.45, 0.68, 0.72)]
    S = leib(d, Q, 15, 4, 7, tails=3, necks=2, ring=None, fin="gl", fin_h=0.35, fin_every=3, belly="b")
    W = 0.98
    k = dhead(d, (3.45, 0, 5.2), pitch(-5), 1.34, parent=S[-1]["j"], jaw_open=14, skull=(0.95, W, 0.7), snout=(0.78, 0.58, 0.36), bridge=0.7,
              taper=0.78, nose="bump", brow=20, eye=1.2, upper=2, lower=1, fang=1.6, top="gd", lip="gd", under="b", cheek=False)
    d.remove(lambda q: q.name in ("hroof", "hbrt", "hju", "su0", "su1", "su2", "su3", "sf0a", "sf0b"))
    eyes(d, k, W, 1.25, 0.4)
    next(p for p in d.parts if p.name == "hsktop").role = "g"
    k.box("st", (0.24, 0.24, 0.08), (0.3, 0, 0.77), "am", r=yaw(45))
    for sd, s in SIDES:                                          # Mondohren und Backenbart
        a = k.p((-0.05, s * 0.36, 0.62))
        d.joint(f"Ear{sd}", "Head", a)
        n = norm((1, 0.3 * s, 0.1))                              # Ohr: Mondsichel, Bauch nach aussen, zeigt nach vorn
        z = norm(vsub((-0.15, 0.75 * s, 1), vmul(n, dot((-0.15, 0.75 * s, 1), n))))
        y = cross(n, z)
        y = y if y[1] * s > 0 else vmul(y, -1)
        c = vadd(a, vadd(vmul(z, 0.95), vmul(y, -0.5)))
        q = bogen(c, z, y, 1.35, 152, -6, 5)
        mond(d, f"eh{sd}", c, q, 0.62, 0.26, f"Ear{sd}", "g")
        tri(d, f"ei{sd}", vadd(q[0], vmul(y, -0.15)), vlerp(q[5], q[4], 0.15), vlerp(q[2], c, 0.2), 0.14, "gd", f"Ear{sd}")     # Innenohr
        blade(d, f"ep{sd}", vlerp(q[5], q[4], 0.35), vadd(q[5], vmul(z, 0.55)), 0.26, n, 0.32, "bd", f"Ear{sd}")   # Pinsel
        for i, (zz, L) in enumerate(((0.32, 0.75), (0.08, 0.7))):
            k.blade(f"bb{sd}{i}", (0.05, s * 0.45, zz), (-0.4, s * (0.5 + L * 0.6), zz - 0.3 - 0.14 * i), 0.36, (0.7, s, 0.2), 0.13, "g" if i else "gl")
    # Flügel: drei gestaffelte Mondsicheln
    nr = norm((0.6, 0.7, 0.2))
    v = ebene(nr, (-0.2, 0.45, 1.0), (-1.0, 0.7, 0.0))
    u, w = v(0), v(90)
    A, E, H = (0.7, 0.6, 3.85), (0.45, 1.35, 4.75), (0.55, 2.05, 5.6)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731,B023
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(A)), d.joint(jt, jw, M(H))
        d.beam(f"wa{sd}0", M(A), M(E), 0.5, 0.5, "g", jw, extend=0.3)
        d.beam(f"wa{sd}1", M(E), M(H), 0.42, 0.42, "g", jw, extend=0.2)
        d.box(f"wh{sd}", (0.46,) * 3, M(vadd(H, vmul(nr, 0.1))), "am", jt, rot=rot(roll(45), pitch(35)))
        for i, (r, dc, wd, ro) in enumerate(((3.1, (0.75, 2.6), 1.15, "g"), (2.25, (0.35, 2.35), 1.0, "gl"), (1.45, (-0.05, 2.0), 0.85, "gd"))):
            c = vadd(vadd(H, vmul(nr, -0.07 * i)), vadd(vmul(u, dc[0]), vmul(w, dc[1])))
            q = [M(p) for p in bogen(c, u, w, r, -128, 96, 7)]
            mond(d, f"wm{sd}{i}", M(c), q, wd, 0.12, jt if i < 2 else jw, ro)
    # Beine: Katzenschritt, linke Vorderpfote erhoben
    HL, FL = ("LegUpper", "LegLower", "Foot"), ("FrontUpper", "FrontLower", "FrontFoot")
    kw = dict(dark="gd", nail="bd", fs=1.35, claws=3)
    bein(d, "L", 1, (-2.7, 0.55, 3.0), (-2.75, 0.72, 1.85), (-3.75, 0.72, 1.1), (-3.75, 0.72, 0.2), 0.78, HL, "l", (1, 0, 0), **kw)
    bein(d, "R", -1, (-2.7, 0.55, 3.0), (-1.75, 0.72, 1.95), (-2.45, 0.72, 0.95), (-2.05, 0.72, 0.2), 0.78, HL, "l", (1, 0, 0), **kw)
    bein(d, "R", -1, (0.95, 0.6, 3.0), (0.7, 0.76, 1.8), (0.9, 0.76, 0.75), (1.0, 0.76, 0.2), 0.72, FL, "v", (1, 0, 0), **kw)
    bein(d, "L", 1, (0.95, 0.6, 3.1), (1.95, 0.82, 2.3), (2.95, 0.86, 2.75), (3.35, 0.88, 2.35), 0.72, FL, "v", (0.75, 0, -0.65), **kw)
    for sd, s in SIDES:                                          # Monde auf Schulter und Hüfte
        for i, (x, y, z, r) in enumerate(((1.0, 0.83, 3.55, 0.52), (-2.7, 0.8, 3.45, 0.46))):
            gem(d, f"mo{sd}{i}", (x, y * s, z), (0, 0, 1), (0, s, 0), r * 1.9, 0.16, "gd")
    # Schwanzsichel: gross, offen nach vorne unten
    e = Q[0][:3]
    c = vadd(e, (1.15, 0, 0.15))
    q = [vadd(c, (1.3 * math.cos(math.radians(a)), 0, 1.3 * math.sin(math.radians(a)))) for a in (222, 186, 150, 114, 78, 42, 0)]
    mond(d, "sk", c, q, 0.62, 0.24, S[0]["j"], "gl")
    # Vollmond-Ring um den Schwanzansatz
    c, n = (-5.6, 0, 5.0), norm((0.9, -0.35, 0.3))
    a = norm(cross(n, (0, 0, 1)))
    b = cross(n, a)
    d.joint("Ring", "Tail1", c)
    R, N = 2.7, 12
    for i in range(N):
        t = 2 * math.pi * i / N
        o = vadd(vmul(a, math.cos(t)), vmul(b, math.sin(t)))
        x = cross(n, o)
        d.add(f"ri{i}", "box", (2 * R * math.tan(math.pi / N) * 1.08, 0.46, 0.26 + 0.02 * (i % 2)), vadd(c, vmul(o, R - 0.2)), cols(x, o, cross(x, o)), "gd", "Ring")
    for i in range(3):
        t = math.pi * 2 / 3 * i + math.pi / 12
        o = vadd(vmul(a, math.cos(t)), vmul(b, math.sin(t)))
        gem(d, f"rj{i}", vadd(c, vmul(o, R - 0.2)), o, n, 0.4, 0.4, "am", "Ring")
    return finish(d, keep=154, never=("hsk", "hsn", "hbr", "hjw", "wm", "wa", "ri", "sk", "eh", "sb", "hau", "lth", "ltk", "lsh", "lfe", "vth", "vtk", "vsh", "vfe"))

"""Cragdelver – Hybrid Crevator + Magmalet, Epic. Maulwurf-Drache bricht aus dem Boden, Vorderkörper hoch, Arme gespreizt.

Erkennungsmerkmal: zwei riesige Grabschaufeln mit Eiskrallen an den Armen. Flacher Schaufelhelm, kurze gerippte Kupferflügel wie
Schaufelblätter, der Schwanz kommt hinter dem Krater aus der Erde und endet als glühender Bohrkopf.
Gelenke: Neck, Neck2, ArmUpper/ArmLower/Hand, Wing/WingTip, Tail1..3, Drill (Bohrkopf), Hole (Erdschollen).
"""
from dragons._bausteine import *

PAL = palette(
    (0.96, 0.52, 0.22),            # g   Kupferorange
    light=(1.0, 0.74, 0.42),       # gl  helles Kupfer
    dark=(0.44, 0.24, 0.17),       # gd  Pranken dunkelbraun
    darker=(0.26, 0.14, 0.12),     # gdd Erde dunkel
    belly=(1.0, 0.92, 0.74),       # b   Creme
    belly_dark=(0.70, 0.45, 0.28), # bd  Erde hell
    mouth=(1.0, 0.46, 0.52),
    teeth=(0.74, 0.95, 1.0),       # w   Eiskrallen (Crevator)
    eye=(1.0, 0.86, 0.22),         # am  Lava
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


def eyes(d, k, W, e=1.2, z=0.36, pw=0.13):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def fit(v, n):
    return norm(vsub(v, vmul(n, dot(v, n))))


def pyra(d, name, base, v, w, h, role, j, spin=0.0):
    """Echte vierseitige Pyramide aus 4 Eck-Keilen."""
    R0 = mmul(rot_to_dir(v), yaw(spin))
    for i in range(4):
        d.add(f"{name}{i}", "pyramid", (w / 2, w / 2, h), vadd(base, vmul(norm(v), h / 2)), mmul(R0, yaw(90 * i)), role, j)


def build():
    d = Dino("Cragdelver", PAL, "Other", 0.61)
    Q = [(-5.3, 0, 4.0, 0.62, 0.62), (-5.0, 0, 2.7, 0.8, 0.8), (-4.0, 0, 1.4, 1.05, 1.05), (-2.6, 0, 0.8, 1.35, 1.2), (-1.2, 0, 1.1, 1.75, 1.7), (-0.3, 0, 2.4, 1.8, 1.7),
         (0.45, 0, 3.9, 2.2, 2.0), (0.95, 0, 5.2, 1.35, 1.35), (1.05, 0, 6.3, 1.1, 1.1), (1.5, 0, 7.1, 1.0, 1.0)]
    S = leib(d, Q, 13, 4, 7, bevel=1.5, tails=3, necks=2, ring=None, fin="gd", fin_h=0.4, fin_every=1, belly="b")
    d.remove(lambda p: p.name[:2] == "sf" and int(p.name[2:-1]) in (0, 4, 5, 6) or p.name[:2] == "su" and int(p.name[2:]) < 7)
    k = dhead(d, (1.45, 0, 6.95), pitch(0), 1.5, parent=S[-1]["j"], jaw_open=20, skull=(0.95, 0.98, 0.66), snout=(1.15, 0.56, 0.34), bridge=0.8, taper=0.66, nose=None,
              brow=14, eye=1.15, upper=2, lower=2, fang=1.2, cheek=False, top="gd", lip="gd", under="b")
    d.remove(lambda p: p.name in ("hroof", "hju", "hbrt", "hsktop", "su12"))
    eyes(d, k, 0.98, 1.25, 0.35)
    k.box("nz", (0.3, 0.44, 0.32), (1.74, 0, 0.26), "p")                       # Maulwurfsnase
    # flacher Schaufelhelm: Blatt nach hinten oben, Mittelrippe, Schirm vorne
    a, b, c = (0.55, 0, 0.72), (-0.85, 0, 0.9), (-1.75, 0, 1.02)
    up = norm((0.13, 0, 1))
    pw = lambda q: k.p(q)  # noqa: E731
    plate(d, "he0", pw(a), pw(b), 1.5, 0.22, k.dir(up), "gd", "Head")
    blade(d, "he1", pw(b), pw(c), 1.5, k.dir(up), 0.2, "gd", "Head")
    plate(d, "he2", pw((0.62, 0, 0.74)), pw((-1.3, 0, 0.98)), 0.3, 0.36, k.dir(up), "gl", "Head")
    blade(d, "he3", pw((0.5, 0, 0.72)), pw((1.0, 0, 0.7)), 1.5, k.dir((0, 0, 1)), 0.2, "w", "Head")
    for sd, s in SIDES:
        plate(d, f"he4{sd}", pw((0.5, s * 0.52, 0.74)), pw((-0.8, s * 0.52, 0.91)), 0.2, 0.3, k.dir(up), "gl", "Head")
    # Arme mit Grabschaufeln
    v = norm((0.3, 0.42, 0.86))
    n = fit((0.62, 0.72, 0.0), v)
    t = norm(cross(n, v))
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        A, B, W = (0.75, 1.1, 4.3), (1.35, 2.35, 3.15), (2.15, 3.0, 3.75)
        ju, jl, jh = f"ArmUpper{sd}", f"ArmLower{sd}", f"Hand{sd}"
        d.joint(ju, "Body", M(A)), d.joint(jl, ju, M(B)), d.joint(jh, jl, M(W))
        d.beam(f"aa{sd}", M(vadd(A, (-0.2, -0.2, 0.2))), M(B), 0.95, 1.05, "g", ju, extend=0.12)
        d.beam(f"ab{sd}", M(B), M(W), 0.82, 0.86, "gd", jl, extend=0.2)
        G = lambda x, y, z=0.0: M(vadd(W, vadd(vmul(v, x), vadd(vmul(t, y), vmul(n, z)))))  # noqa: E731
        plate(d, f"sa{sd}", G(-0.12, 0), G(2.1, 0), 2.7, 0.4, M(n), "gd", jh)                 # Schaufelblatt
        plate(d, f"sb_{sd}", G(1.8, 0), G(2.3, 0), 2.84, 0.5, M(n), "gl", jh)                # Kupferkante
        for y in (-1.33, 1.33):
            d.beam(f"sc{sd}{int(y > 0)}", G(-0.16, y), G(1.9, y), 0.32, 0.6, "gdd", jh, up=M(n))
        plate(d, f"sd{sd}", G(0.0, 0, 0.12), G(1.75, 0, 0.12), 0.4, 0.44, M(n), "gdd", jh)
        for i in range(4):
            y = -1.03 + 0.687 * i
            blade(d, f"se{sd}{i}", G(2.2, y), G(3.5 if i in (1, 2) else 3.2, y * 1.15), 0.62, M(n), 0.32, "w", jh)
    # Kupferflügel: gerippte Schaufelblätter
    nr = norm((0.66, 0.58, 0.28))
    u = fit((-0.3, 0.42, 1.0), nr)
    q = norm(cross(u, nr))
    q = q if q[0] < 0 else vmul(q, -1)
    dv = norm(vadd(vmul(u, 0.72), vmul(q, 0.62)))
    sv = norm(cross(nr, dv))
    A = (-0.05, 0.75, 5.0)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        G = lambda x, y, z=0.0: M(vadd(A, vadd(vmul(dv, x), vadd(vmul(sv, y), vmul(nr, z)))))  # noqa: E731
        d.joint(jw, "Body", M(A)), d.joint(jt, jw, G(1.6, 0))
        d.beam(f"wa{sd}", G(-0.5, 0), G(1.6, 0), 0.46, 0.46, "gd", jw)
        tri(d, f"wb{sd}", G(0.1, 0), G(1.15, 1.45), G(1.15, -1.45), 0.14, "g", jw)
        plate(d, f"wm{sd}", G(1.1, 0), G(3.9, 0), 2.9, 0.18, M(nr), "g", jt)
        tri(d, f"wn{sd}", G(3.85, 1.45), G(3.85, -1.45), G(5.4, 0), 0.18, "g", jt)
        for i, y in enumerate((-0.97, 0.0, 0.97)):
            d.beam(f"wr{sd}{i}", G(1.02, y), G(4.1 if y else 4.9, y), 0.24, 0.34, "gl", jt, up=M(nr))
        for i, y in enumerate((-1.45, 1.45)):
            d.beam(f"ws{sd}{i}", G(1.1, y), G(3.9, y), 0.22, 0.3, "gd", jt, up=M(nr))
            d.beam(f"wt{sd}{i}", G(3.9, y), G(5.4, 0), 0.22, 0.28, "gd", jt, up=M(nr), extend=0.08)
    # Krater: Schollen brechen nach aussen auf, innen Glut
    c = (-0.95, 0, 0)
    d.joint("Hole", "Body", c)
    for i in range(3):
        d.box(f"bo{i}", (4.9 - 0.1 * i, 1.9, 0.22 + 0.02 * i), vadd(c, (0, 0, 0.12)), "gdd", "Hole", rot=yaw(60 * i))
    d.box("gl0", (3.3, 3.3, 0.3), vadd(c, (0, 0, 0.18)), "am", "Hole", rot=yaw(30))
    for i in range(10):
        g = math.radians(18 + 36 * i)
        o = (math.cos(g), math.sin(g), 0)
        a = vadd(c, vadd(vmul(o, 1.75), (0, 0, 0.1)))
        h = 1.35 if i % 2 else 1.0
        b = vadd(c, vadd(vmul(o, 3.05), (0, 0, h)))
        if i in (4, 5):
            b = vadd(c, vadd(vmul(o, 2.9), (0, 0, 0.55)))
        blade(d, f"sl{i}", a, b, 1.35, norm(vadd(vmul(o, -1), (0, 0, 1))), 0.36 + 0.03 * (i % 2), "bd" if i % 2 else "gd", "Hole")
    # Bohrkopf: gedrehte Stufen, glühend
    e = Q[0][:3]
    dv = norm(vsub(e, Q[1][:3]))
    d.joint("Drill", S[0]["j"], e)
    R0 = rot_to_dir(dv)
    z = 0.0
    for i, (w, h, r) in enumerate(((1.25, 0.34, "gdd"), (1.15, 0.42, "am"), (0.92, 0.4, "gd"), (0.74, 0.36, "am"))):
        d.add(f"dr{i}", "box", (w, w, h), vadd(e, vmul(dv, z + h / 2)), mmul(R0, yaw(22 * i)), r, "Drill")
        z += h - 0.02
    pyra(d, "ds", vadd(e, vmul(dv, z)), dv, 0.62, 0.95, "gl", "Drill", 70)
    return finish(d, never=("sb", "hau", "hsk", "hsn", "hbw", "he", "sa", "se", "wm", "wn", "wa", "aa", "ab", "sl", "dr", "ds", "bo", "rb"))

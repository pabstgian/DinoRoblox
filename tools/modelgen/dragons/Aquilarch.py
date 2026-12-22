"""Aquilarch – Hybrid Infernarch + Pyrohawk (Feuer), Secret, Grösse 10. Adlerkaiser im Sturzflug, Krallen voraus, Kopf tief.

Erkennungsmerkmal: gewaltige Adlerschwingen aus schwarzen Federn, die unten in Glut und Feuer enden. Goldene Flügelknochen und
Goldpanzer am Bauch (Infernarch), Hakenschnauze und Greifklauen (Pyrohawk), Feuerkrone aus sieben Zacken, Adlerfächer aus Feuer.
Gelenke: Neck, Neck2, Wing/WingTip, LegUpper/LegLower/Foot, Tail1..2, TailFan.
"""
from dragons._bausteine import *

PAL = palette(
    (0.29, 0.25, 0.34),            # g   Rabenschwarz (hell genug für Kanten)
    light=(1.0, 0.47, 0.08),       # gl  Feuerorange
    dark=(0.88, 0.13, 0.09),       # gd  Feuerrot
    darker=(0.17, 0.14, 0.21),     # gdd tiefes Schwarz
    belly=(1.0, 0.77, 0.24),       # b   Gold
    belly_dark=(0.88, 0.55, 0.13), # bd  dunkles Gold
    mouth=(1.0, 0.38, 0.24),
    eye=(1.0, 0.88, 0.34),         # am  Sonnengelb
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


def eyes(d, k, W, e=1.2, z=0.36, pup=0.12):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh") or p.name in ("hroof", "hbrt", "hju"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pup * e, 0.09 * e, 0.19 * e), (x + 0.065 - pup * e / 2, s * (y + 0.07 - 0.045 * e), z), "k")


def ebene(o, u, v):
    """Flügelebene (linke Seite): p(a, b, h) = o + a*u + b*v + h*n, dazu dir(Grad) von u nach v und die Normale."""
    u = norm(u)
    v = norm(vsub(v, vmul(u, dot(u, v))))
    n = cross(u, v)

    def p(a, b, h=0.0):
        return vadd(o, vadd(vadd(vmul(u, a), vmul(v, b)), vmul(n, h)))

    def di(g):
        g = math.radians(g)
        return vadd(vmul(u, math.cos(g)), vmul(v, math.sin(g)))
    return p, di, n


def bein(d, sd, s, H, K, A, F, w, names, pre, fd, main="g", dark="gd", nail="w", toes=3, claw=1.0, spread=0.24):
    """Bein in freier Haltung: Hüfte, Knie, Ferse, Ballen (linke Seite); fd = Richtung der Zehen."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    up, fd = (0, 0.05, 1), norm(fd)
    if abs(norm(vsub(K, H))[2]) > 0.85 or abs(norm(vsub(A, K))[2]) > 0.85:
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


def feuerfeder(d, name, a, v, n, L, W, th, j, k=(0.56, 0.78), roles=("g", "gd", "gl"), inner="am"):
    """Schwarze Feder mit Glutband und Feuerspitze (4 bis 6 Teile)."""
    v = norm(v)
    q = [vadd(a, vmul(v, L * t)) for t in (0, k[0], k[1], 1)]
    plate(d, name + "a", q[0], q[1], W, th, n, roles[0], j)
    plate(d, name + "b", vadd(q[1], vmul(v, -0.02)), q[2], W, th * 0.9, n, roles[1], j)
    blade(d, name + "c", q[2], q[3], W, n, th * 0.68, roles[2], j)
    if inner:
        blade(d, name + "d", vadd(q[1], vmul(v, 0.1)), vlerp(q[2], q[3], 0.45), W * 0.42, n, th * 1.7, inner, j)


def build():
    d = Dino("Aquilarch", PAL, "Avian", 0.5)
    Q = [(-5.3, 0, 9.0, 0.42, 0.42), (-4.1, 0, 8.0, 0.72, 0.72), (-2.6, 0, 7.0, 1.3, 1.3), (-1.3, 0, 6.1, 1.15, 1.1), (0.4, 0, 5.3, 2.0, 1.95),
         (1.7, 0, 5.1, 1.3, 1.35), (2.7, 0, 5.6, 1.0, 1.05), (3.6, 0, 6.05, 0.88, 0.94), (4.4, 0, 5.95, 0.84, 0.86)]
    S = leib(d, Q, 12, 2, 5, tails=2, necks=2, ring=None, fin="gl", fin_h=0.75, belly="b")
    k = dhead(d, vadd(Q[-1][:3], (0.1, 0, -0.25)), pitch(-14), 1.75, parent=S[-1]["j"], jaw_open=20, skull=(0.95, 0.84, 0.62), snout=(0.92, 0.5, 0.36), bridge=0.85,
              taper=0.74, nose=None, brow=26, eye=1.15, upper=2, lower=1, fang=1.0, tooth=0.14, hook=0.28, jaw=(0.86, 0.18), cheek=False, top="gd", lip="b", under="b")
    eyes(d, k, 0.84, 1.2, 0.34)
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "sf0a", "sf0b", "sf4a", "sf4b"))
    for p in d.parts:                                            # goldener Adlerschnabel
        if p.name == "hsnb":
            p.role = "b"
    # Feuerkrone: Goldreif, sieben Zacken im Bogen
    k.box("kr", (0.24, 0.96, 0.2), (0.02, 0, 0.68), "b")
    for i in range(7):
        y = (i - 3) / 3
        a = (0.02 - 0.12 * abs(y), 0.44 * y, 0.7 - 0.12 * abs(y))
        v = norm((-0.55, 0.75 * y, 1.0 - 0.45 * abs(y)))
        k.blade(f"kz{i}", a, vadd(a, vmul(v, 1.35 - 0.3 * abs(y))), 0.36, (1, 0, 0.5), 0.12 + 0.02 * (i % 2), "gl" if i % 2 else "am")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.24, s * 0.32, 0.42), (-1, s * 0.32, 0.12), 1.35, 0.24, 2, 8, (0, 1, 0), "gdd", "b")
    # Adlerschwingen
    P, di, n0 = ebene((0.3, 0.8, 6.05), (-0.2, 0.76, 0.62), (-0.86, 0.12, -0.5))
    E, W = (1.6, 0.35), (3.6, -0.75)
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        n = mirror(n0, s)
        m = lambda a, b, h=0.0: mirror(P(a, b, h), s)  # noqa: E731
        d.joint(jw, "Body", m(0, 0)), d.joint(jt, jw, m(*W))
        d.beam(f"wa{sd}", m(-0.2, 0), m(*E), 0.6, 0.6, "b", jw, extend=0.3)
        d.beam(f"wb{sd}", m(*E), m(*W), 0.48, 0.48, "b", jw, extend=0.25)
        d.box(f"wk{sd}", (0.62,) * 3, m(*W), "am", jt, rot=rot(roll(45), pitch(35)))
        d.spike(f"wn{sd}", 0.34, 0.95, m(W[0] + 0.1, W[1] - 0.3), mirror(vadd(di(-60), (0.3, 0, 0)), s), "w", jt)
        for i, (g, L) in enumerate(((2, 6.2), (17, 6.6), (32, 6.4), (47, 5.9), (62, 5.2))):       # Handschwingen, gespreizt
            feuerfeder(d, f"wf{sd}{i}", m(*W, 0.06 * i), mirror(di(g), s), n, L, 1.2, 0.13, jt, inner="am" if i % 2 == 0 else None)
        for i, (t, g, L) in enumerate(((0.24, 74, 4.7), (0.5, 82, 4.4), (0.74, 88, 4.1), (0.96, 94, 3.7))):     # Armschwingen
            a = vlerp((*W, 0), (0, 0, 0), t)
            feuerfeder(d, f"wg{sd}{i}", m(a[0], a[1], 0.06 * (5 + i)), mirror(di(g), s), n, L, 1.25, 0.13, jw, inner="am" if i % 2 == 1 else None)
        o = vmul(mirror(di(90), s), 0.62)                         # goldene Schiene unter dem Flügelarm
        plate(d, f"wd{sd}0", vadd(m(*E), o), vadd(m(*W), o), 0.6, 1.0, n, "bd", jw)
        plate(d, f"wd{sd}1", vadd(m(0.1, 0), o), vadd(m(*E), o), 0.72, 1.06, n, "bd", jw)
        # Greifklauen voraus
        bein(d, sd, s, (-1.5, 0.75, 6.1), (-0.1, 1.2, 4.7), (0.5, 1.25, 3.4), (1.5, 1.25, 3.0), 1.1, ("LegUpper", "LegLower", "Foot"), "l", (1, 0, -0.3),
             dark="b", nail="gdd", claw=1.7, spread=0.4)
        d.spike(f"ld{sd}", 0.4, 1.0, mirror((0.55, 1.25, 3.05), s), (-0.35, 0, -1), "gdd", f"Foot{sd}")
    # Adlerfächer aus Feuer
    e, t = Q[0][:3], norm(vsub(Q[0][:3], Q[1][:3]))
    nr = norm(cross((0, 1, 0), t))
    nr = nr if nr[2] > 0 else vmul(nr, -1)
    d.joint("TailFan", S[0]["j"], e)
    for i in range(7):
        g = math.radians(-72 + 24 * i)
        v = norm(vadd(vadd(vmul(t, math.cos(g)), (0, 0.95 * math.sin(g), 0)), vmul(nr, -0.6 * abs(math.sin(g)))))
        nn = norm(vsub(nr, vmul(v, dot(nr, v))))
        feuerfeder(d, f"tf{i}", vadd(e, vmul(nr, 0.05 * (i % 2))), v, nn, 3.7 - 0.35 * abs(i - 3), 1.15, 0.14 + 0.02 * (i % 2), "TailFan", k=(0.34, 0.66), inner=None)
    return finish(d, never=("hsk", "hkr", "hkz", "hau", "wf", "wg", "wa", "wb", "tf", "hk", "sb", "lth", "ltk", "lsh", "lfo", "lfe"))

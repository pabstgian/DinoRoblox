"""Astrarch – Hybrid Crystarion + Nebulon, Secret. Sternenkaiser, der senkrecht im All schwebt, der Schwanz dreht sich zur Spirale.

Erkennungsmerkmal: Kristallplaneten kreisen als Kette um den Hals. Vier Flügel wie die Spitzen eines Sterns, in jedem ein Galaxie-Wirbel,
über der Stirn eine offene Krone aus schwebenden Kristallen, am Schwanzende eine grosse Spiralgalaxie.
Gelenke: Neck..Neck3, Wing/Wing2/WingTip (L/R), Orbit (Planetenkette), Crown, Galaxy (Schwanzgalaxie), Arm*/Leg*, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.47, 0.25, 0.86),            # g   Tiefviolett
    light=(1.0, 0.47, 0.84),       # gl  Nebelpink
    dark=(0.33, 0.16, 0.66),       # gd  dunkles Violett
    darker=(0.17, 0.08, 0.40),     # gdd Weltall
    belly=(0.97, 0.94, 1.0),       # b   Sternweiss
    belly_dark=(0.76, 0.56, 1.0),  # bd  Flieder
    mouth=(0.96, 0.36, 0.62),
    eye=(1.0, 0.80, 0.97),         # am  Sternenlicht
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


def eyes(d, k, W, e=1.2, z=0.36, pre="h"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:len(pre) + 2] in tuple(pre + q for q in ("so", "ey", "pu", "sh")))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.065 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def bein(d, sd, s, H, K, A, F, w, names, pre, fd=(1, 0, -0.3), main="g", dark="gd", nail="w", toes=3):
    """Freies Bein: Hüfte, Knie, Ferse, Ballen (linke Seite); fd = Richtung der Zehen."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    up, fd = (0.05, 0.02, 1), norm(fd)
    d.beam(f"{pre}th{sd}", vadd(H, vmul(norm(vsub(H, K)), w * 0.3)), vlerp(H, K, 0.62), w * 0.96, w * 1.5, main, ju, up=up, extend=w * 0.1)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.4), K, w * 0.76, w * 0.98, main, ju, up=up, extend=w * 0.3)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.58, w * 0.64, main, jl, up=up, extend=w * 0.3)
    d.beam(f"{pre}fe{sd}", A, F, w * 0.5, w * 0.5, dark, jf, up=up, extend=w * 0.26)
    b = vadd(F, vmul(fd, w * 0.6))
    d.beam(f"{pre}fo{sd}", vadd(F, vmul(fd, -w * 0.12)), b, w * 0.8, w * 0.34, dark, jf, up=up)
    for t in range(toes):
        q = -1 + 2 * t / (toes - 1)
        d.spike(f"{pre}cl{sd}{t}", w * 0.28, w * 0.75, vadd(b, (0, q * w * 0.27, 0)), vadd(fd, (0, q * 0.18, -0.12)), nail, jf)


def ebene(o, u, v):
    """Ebene: p(a, b) = o + a*u + b*v (u, v rechtwinklig gemacht), dazu die Normale."""
    u = norm(u)
    v = norm(vsub(v, vmul(u, dot(u, v))))
    return (lambda a, b: vadd(o, vadd(vmul(u, a), vmul(v, b)))), norm(cross(u, v))


def wirbel(d, name, q, n, R, W, j, m=4, turn=56, roles=("gl", "b"), th=0.2):
    """Spiralgalaxie: zwei Leuchtarme aus m Platten und ein Kern. q(r, Grad) = Punkt auf der Scheibe."""
    for k, role in enumerate(roles):
        for i in range(m):
            r0, r1 = R * (0.16 + 0.84 * i / m), R * (0.16 + 0.84 * (i + 1.1) / m)
            plate(d, f"{name}{k}{i}", q(r0, 180 * k - turn * i), q(r1, 180 * k - turn * (i + 1.1)), W * (1 - 0.7 * (i / (m - 1)) ** 1.5),
                  th + 0.02 * k + 0.03 * (i % 2), n, role, j)
    gem(d, name + "c", q(0, 0), vsub(q(1, 0), q(0, 0)), n, R * 0.62, th * 1.9, "am", j)


def build():
    d = Dino("Astrarch", PAL, "Pterosaur", 0.6)
    H = []
    for i in range(9):                                           # Schwanzspirale: anderthalb Windungen unter dem Leib
        a = math.radians(195 + 62 * i)
        r = 1.35 + 0.1 * i
        H.append((-0.75 + r * math.cos(a), r * math.sin(a), 2.8 - 0.42 * i))
    Q = [(-6.6, 0, 1.7, 0.24, 0.24), (-5.6, 0, 0.45, 0.32, 0.32), (-4.0, -0.5, -0.5, 0.4, 0.4)]
    Q += [h + (0.46 + 0.055 * i,) * 2 for i, h in enumerate(reversed(H))]
    Q += [(-1.75, 0, 3.95, 1.0, 1.0), (-0.9, 0, 4.7, 1.2, 1.15), (0.0, 0, 5.7, 1.08, 1.0), (0.85, 0, 6.8, 1.65, 1.75), (1.35, 0, 7.8, 1.1, 1.15),
          (1.35, 0, 9.0, 0.84, 0.88), (1.45, 0, 10.2, 0.74, 0.76), (2.2, 0, 10.9, 0.7, 0.72)]
    S = leib(d, Q, 28, 13, 16, tails=4, necks=3, ring=None, fin="gl", fin_h=0.5, fin_every=3, belly="b")
    d.remove(lambda p: p.name[:2] == "su" and int(p.name[2:]) < 19)
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.2)), pitch(-6), 1.6, parent=S[-1]["j"], jaw_open=14, skull=(0.95, 0.84, 0.62), snout=(1.1, 0.5, 0.33),
              bridge=0.65, taper=0.72, nose="bump", brow=20, eye=1.15, upper=2, lower=1, fang=1.3, top="gd", lip="gl", under="b", cheek=False)
    d.remove(lambda p: p.name in ("hroof", "hbrt", "hju"))
    eyes(d, k, 0.84, 1.2, 0.36)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.2, s * 0.34, 0.5), (-1, s * 0.5, 0.1), 1.5, 0.24, 3, 14, (0, 1, 0), "bd", "b")
    # offene Krone aus schwebenden Kristallen
    d.joint("Crown", "Head", k.p((-0.1, 0, 0.9)))
    for i, (a, L) in enumerate(((0, 0.95), (50, 0.72), (-50, 0.72), (105, 1.0), (-105, 1.0), (180, 1.35))):
        c, q = math.cos(math.radians(a)), math.sin(math.radians(a))
        crystal(d, f"kr{i}", k.p((-0.1 + 0.42 * c, 0.5 * q, 0.86)), k.dir((0.28 * c - 0.18, 0.38 * q, 1)), L * 1.6, 0.34, "gl" if i % 2 else "b", "Crown", tip_role="am")
    # vier Sternflügel mit Galaxien
    n0 = norm((0.7, 0.66, 0.14))
    for w, (Sh, u, L, B, R) in enumerate((((0.55, 0.75, 7.1), (-0.3, 0.72, 1.0), 7.8, 3.3, 1.45), ((0.3, 0.75, 6.4), (-0.6, 1.0, -0.36), 6.6, 2.9, 1.25))):
        u = norm(vsub(u, vmul(n0, dot(u, n0))))
        p, n = ebene(Sh, u, cross(n0, u))
        for sd, s in SIDES:
            j = f"Wing{'2' if w else ''}{sd}"
            d.joint(j, "Body", mirror(Sh, s))
            P = lambda a, b, p=p, s=s: mirror(p(a, b), s)  # noqa: E731
            nn = mirror(n, s)
            t0, t1, e0, e1 = P(0, 0), P(L, 0), P(L * 0.4, B / 2), P(L * 0.4, -B / 2)
            tri(d, f"wa{w}{sd}", t0, e0, t1, 0.14, "gdd", j), tri(d, f"wb{w}{sd}", t0, e1, t1, 0.14, "gd", j)
            for i, (a, b) in enumerate(((t0, e0), (e0, t1), (t0, e1), (e1, t1))):
                q = 0.26 if i % 2 == 0 else 0.2
                d.beam(f"we{w}{sd}{i}", a, b, q, q, "g" if i % 2 == 0 else "gl", j, up=nn, extend=0.12)
            if w == 0:
                d.joint(f"WingTip{sd}", j, P(L * 0.4, 0))
                j = f"WingTip{sd}"
            wirbel(d, f"wx{w}{sd}", lambda r, g: P(L * 0.4 + r * math.cos(math.radians(g)), r * math.sin(math.radians(g))), nn, R, 0.56, j)  # noqa: B023
    for sd, s in SIDES:
        bein(d, sd, s, (0.95, 0.7, 6.4), (1.25, 1.15, 5.3), (2.35, 1.05, 5.15), (2.6, 1.05, 5.3), 0.52, ("ArmUpper", "ArmLower", "Hand"), "a", (1, 0, 0.25), nail="b")
        bein(d, sd, s, (-0.8, 0.6, 4.6), (0.5, 0.95, 4.4), (-0.1, 1.0, 3.6), (0.15, 1.0, 3.25), 0.78, ("LegUpper", "LegLower", "Foot"), "l", (0.8, 0, -0.6), nail="b")
    # Planetenkette um den Hals
    c = (1.3, 0, 8.2)
    d.joint("Orbit", "Neck", c)
    x, y = norm((1, 0, -0.3)), (0, 1, 0)
    for i, (a, r, role) in enumerate(((0, 0.72, "gl"), (52, 0.5, "am"), (104, 0.6, "bd"), (180, 0.5, "gl"), (256, 0.52, "am"), (308, 0.62, "bd"))):
        a = math.radians(a)
        m = vadd(c, vadd(vmul(x, 2.15 * math.cos(a)), vmul(y, 2.15 * math.sin(a))))
        ball(d, f"pl{i}", m, r, role, "Orbit", simple=True)
        if i == 0:                                               # Ringplanet vorne in der Mitte
            for e in range(2):
                d.box(f"pr{e}", (r * 2.3, r * 2.3, 0.12 + 0.02 * e), m, "am", "Orbit", rot=mmul(roll(12), mmul(pitch(15), yaw(45 * e))))
    # Spiralgalaxie am Schwanz
    e = Q[0][:3]
    p, n = ebene(vadd(e, (-0.55, 0, 0.9)), (1, -0.75, 0), (0, 0, 1))
    d.joint("Galaxy", S[0]["j"], e)
    wirbel(d, "gx", lambda r, g: p(r * math.cos(math.radians(g)), r * math.sin(math.radians(g))), n, 2.1, 0.86, "Galaxy", 5, 44, th=0.3)
    for i in range(3):                                           # dunkle Scheibe dahinter
        plate(d, f"gs{i}", p(1.75 * math.cos(math.radians(60 * i)), 1.75 * math.sin(math.radians(60 * i))), p(-1.75 * math.cos(math.radians(60 * i)), -1.75 * math.sin(math.radians(60 * i))), 2.0, 0.14 + 0.02 * i, n, "gd", "Galaxy")
    return finish(d, neon_names=("wx", "gx", "kr"), never=("w", "gx", "pl", "kr", "sb", "ath", "ash", "lth", "lsh"))

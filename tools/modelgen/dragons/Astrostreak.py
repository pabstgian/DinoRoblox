"""Astrostreak – Hybrid Cometail + Starwhelp (Kristall), Epic, Grösse 5. Pfeilschlanker Sternendrache im steilen Steigflug.

Erkennungsmerkmal: sieben immer kleinere Sterne bilden den Schwanz. Die zwei Flügel sind je ein halber fünfzackiger Stern, zusammen
ergeben sie von vorne einen ganzen. Krone aus kleinen Zacken, Arme eng am Körper.
Gelenke: Neck, Neck2, Wing/WingTip, ArmUpper, LegUpper, Star1..Star7 (Sternenspur, Kette), Tail1.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.90, 0.24),             # g   Zitronengelb
    light=(1.0, 0.98, 0.66),       # gl  Sternlicht hell
    dark=(0.36, 0.32, 0.95),       # gd  Indigo
    darker=(0.17, 0.13, 0.52),     # gdd Nachtindigo
    belly=(1.0, 1.0, 0.92),        # b   Weissgelb
    belly_dark=(1.0, 0.68, 0.14),  # bd  Goldorange
    mouth=(0.98, 0.42, 0.56),
    eye=(0.45, 0.96, 1.0),         # am  Sternenblau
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


def stern(d, name, c, n, up, R, th, role, j):
    """Glatter fünfzackiger Stern aus drei Dreiecken (je zwei Keile), erste Zacke zeigt nach up."""
    n = norm(n)
    v = norm(vsub(up, vmul(n, dot(up, n))))
    u = cross(v, n)
    pt = lambda a, r: vadd(c, vadd(vmul(v, r * math.cos(math.radians(a))), vmul(u, r * math.sin(math.radians(a)))))  # noqa: E731
    for e, a in enumerate((0, 144, 288)):
        tri(d, f"{name}{e}", pt(a, R), pt(a + 144, R), pt(a + 252, R * 0.382), th + 0.03 * e, role, j)


def build():
    d = Dino("Astrostreak", PAL, "Pterosaur", 0.52)
    Q = [(-2.3, 0, 3.1, 0.5, 0.5), (-1.55, 0, 3.9, 0.9, 0.95), (-0.8, 0, 4.85, 1.2, 1.25), (-0.1, 0, 5.75, 1.05, 1.05), (0.75, 0, 6.85, 1.55, 1.6), (1.55, 0, 7.8, 1.0, 1.05), (2.05, 0, 8.75, 0.8, 0.84),
         (2.7, 0, 9.55, 0.74, 0.78)]
    S = leib(d, Q, 11, 1, 5, tails=1, necks=2, up=(-0.7, 0, 1), ring=None, fin="gd", fin_h=0.4, fin_every=2, belly="b")
    d.remove(lambda p: p.name[:3] in ("sf2", "sf4", "sf6"))
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.22)), pitch(18), 1.6, parent=S[-1]["j"], jaw_open=15, skull=(0.92, 0.82, 0.62), snout=(1.1, 0.5, 0.32), bridge=0.75, taper=0.66, nose="flat",
              brow=15, eye=1.2, upper=2, lower=0, fang=1.3, cheek=False, top="gd", lip="bd", under="b")
    eyes(d, k, 0.82, 1.25, 0.35)
    for i, (x, y, L, o) in enumerate(((0.12, 0, 0.95, 0), (-0.1, 0.3, 0.8, 0.28), (-0.1, -0.3, 0.8, -0.28), (-0.32, 0.44, 0.7, 0.6), (-0.32, -0.44, 0.7, -0.6))):      # Sternenkrone
        k.blade(f"kr{i}", (x, y, 0.56), (x - 0.38, y + o, 0.62 + L), 0.38, (0.8, o, 0.5), 0.16, "bd" if i else "am")
    for sd, s in SIDES:
        k.blade(f"oh{sd}", (-0.25, s * 0.4, 0.3), (-1.15, s * 0.72, 0.28), 0.36, (0.2, s * 0.4, 1), 0.14, "gd")
    # Flügel: je ein halber Stern, Achse am Rücken
    f, nr = polar((0.74, 0.5, 0.2))
    A = (0.35, 0.72, 6.9)
    R, r = 5.0, 2.25
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt = d.joint(f"Wing{sd}", "Body", M(A)), d.joint(f"WingTip{sd}", f"Wing{sd}", M(f(A, 72, 1.6)))
        V = [f(A, a, q) for a, q in ((4, R * 0.98), (36, r), (72, R * 1.12), (108, r), (144, R * 0.95), (176, r * 0.8))]
        for i in range(5):
            j = jt if i in (1, 2) else jw
            tri(d, f"wm{sd}{i}", M(A), M(V[i]), M(V[i + 1]), 0.12 + 0.04 * (i % 2), "gd" if i % 2 == 0 else "gdd", j)
            d.beam(f"wr{sd}{i}", M(V[i]), M(V[i + 1]), 0.2, 0.26, "g", j, up=M(nr), extend=0.12)
        for i in (0, 2, 4):
            d.beam(f"wk{sd}{i}", M(A), M(vlerp(A, V[i], 0.97)), 0.26, 0.3, "bd", jt if i == 2 else jw, up=M(nr))
        for i, (a, q, z) in enumerate(((36, 1.5, 0.62), (62, 2.75, 0.52), (84, 2.6, 0.44), (108, 1.5, 0.62))):
            gem(d, f"wi{sd}{i}", M(f(A, a, q)), (0, 0, 1), M(nr), z, 0.3, "gl", jt)
        gem(d, f"ws{sd}", (0.7, 0.93 * s, 6.85), (0.6, 0, 0.8), (0, s, 0), 0.9, 0.24, "gd")
        # Arme eng am Leib, Beine nach hinten gestreckt
        a, b, h = M((0.95, 0.72, 6.6)), M((0.55, 1.02, 5.5)), M((0.95, 0.72, 4.75))
        ju = d.joint(f"ArmUpper{sd}", "Body", a)
        d.beam(f"aa{sd}", a, b, 0.46, 0.52, "g", ju, up=(1, 0, 0), extend=0.25), d.beam(f"ab{sd}", b, h, 0.38, 0.42, "gd", ju, up=(1, 0, 0), extend=0.2)
        for t in (-1, 1):
            d.spike(f"ac{sd}{t + 1}", 0.2, 0.44, vadd(h, (0.1 * t, 0, -0.1)), (0.1 + 0.3 * t, 0, -1), "w", ju)
        bein(d, sd, s, (-0.95, 0.55, 4.75), (-0.55, 0.95, 3.75), (-1.75, 1.0, 3.05), (-2.05, 1.0, 2.6), 0.74, ("LegUpper", "LegLower", "Foot"), "l", (-0.65, 0, -0.75), dark="gd", nail="w", toes=2)
    # Sternenspur: sieben Sterne, immer kleiner
    P = smooth([(-2.35, 0, 3.05), (-3.5, 0, 2.1), (-5.0, 0, 1.55), (-6.6, 0, 1.75), (-8.0, 0, 2.7), (-8.7, 0, 3.9)], 28)
    acc, par = 0.0, "Tail1"
    Rs = (1.35, 1.2, 1.05, 0.9, 0.76, 0.62, 0.5)
    pos, need, run = [], 0.9, 0.0
    for a, b in zip(P, P[1:]):
        run += vlen(vsub(b, a))
        while len(pos) < 7 and run >= need:
            pos.append(b)
            need += (Rs[len(pos) - 1] + Rs[min(6, len(pos))]) * 0.78
    for i, c in enumerate(pos):
        q = pos[i + 1] if i < len(pos) - 1 else vadd(c, vsub(c, pos[i - 1]))
        o = pos[i - 1] if i else Q[0][:3]
        j = d.joint(f"Star{i + 1}", par, c)
        n = norm((0.5, -0.8, 0.25))
        stern(d, f"st{i}", c, n, vsub(o, q), Rs[i], 0.26, "g" if i % 2 == 0 else "gd", j)
        gem(d, f"sg{i}", c, vsub(o, q), n, Rs[i] * 0.72, 0.42, "gl", j)
        d.beam(f"sv{i}", o, c, 0.18, 0.18, "bd", j)
        par = f"Star{i + 1}"
    return finish(d, neon_names=("sg", "wi"), never=("st", "sg", "sv", "wm", "wr", "wk", "sb", "hau", "hsk", "hsn", "hbw", "hkr"))

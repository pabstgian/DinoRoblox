"""Quartzstrix – Hybrid Pyrostrix + Razorquartz, Legendary. Laufvogel-Drache im vollen Sprint, Hals waagrecht.

Erkennungsmerkmal: die Unterschenkel sind lange glühende Quarzklingen. Kurze Flügel aus gestaffelten Glut-Quarzklingen nach hinten,
Helmkamm aus einer einzigen Quarzscheibe, langer Balancierschwanz mit Klingenfächer.
Gelenke: Neck..Neck3, Wing/WingTip, LegUpper/LegLower/Foot, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.08, 0.70, 0.62),            # g   Türkisgrün
    light=(1.0, 0.60, 0.26),       # gl  helles Kupfer
    dark=(0.86, 0.36, 0.14),       # gd  Kupferglut
    darker=(0.05, 0.27, 0.30),     # gdd dunkles Petrol
    belly=(0.80, 0.99, 0.93),      # b   Quarz
    belly_dark=(0.05, 0.50, 0.50), # bd  Petrol
    mouth=(0.95, 0.38, 0.36),
    eye=(1.0, 0.66, 0.20),         # am  Glut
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


def klingenbein(d, sd, s, H, K, A, F, fd, w=1.15):
    """Laufbein: grüner Schenkel, Unterschenkel als breite Quarzklinge mit Glutkern, Kupferfuss."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    a, b, c = f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"
    d.joint(a, "Body", H), d.joint(b, a, K), d.joint(c, b, A)
    up = (0.05, 0.02, 1)
    d.beam(f"lth{sd}", vadd(H, vmul(norm(vsub(H, K)), w * 0.3)), vlerp(H, K, 0.62), w * 0.95, w * 1.6, "g", a, up=up, extend=w * 0.1)
    d.beam(f"ltk{sd}", vlerp(H, K, 0.4), K, w * 0.74, w * 1.02, "g", a, up=up, extend=w * 0.25)
    d.box(f"lkn{sd}", (w * 0.72, w * 0.84, w * 0.72), K, "gd", b, rot=pitch(45))
    v = norm(vsub(A, K))
    n = (0, 1, 0)
    o = norm(cross(v, n))
    o = o if o[0] < 0 else vmul(o, -1)                           # Schneide nach hinten
    m = vadd(vlerp(K, A, 0.32), vmul(o, w * 0.98))
    f = vmul(o, -w * 0.3)
    tri(d, f"kl{sd}", vadd(K, f), m, vadd(A, f), 0.3, "b", b), tri(d, f"km{sd}", vadd(K, f), vadd(K, vmul(o, w * 0.3)), m, 0.3, "b", b)
    tri(d, f"kn{sd}", vadd(A, f), m, vadd(A, vmul(o, w * 0.12)), 0.3, "b", b)
    plate(d, f"ko{sd}", vadd(K, vmul(v, 0.3)), vlerp(K, A, 0.97), w * 0.34, 0.5, n, "am", b)
    d.beam(f"lfe{sd}", A, F, w * 0.5, w * 0.5, "gd", c, up=up, extend=w * 0.3)
    fd = norm(fd)
    e = vadd(F, vmul(fd, w * 0.5))
    d.beam(f"lfo{sd}", vadd(F, vmul(fd, -w * 0.15)), e, w * 0.78, w * 0.36, "gd", c, up=up)
    for t in range(3):
        q = t - 1
        d.spike(f"lcl{sd}{t}", w * 0.3, w * 0.85, vadd(e, (0, q * w * 0.27, 0)), vadd(fd, (0, q * 0.25, -0.1)), "b", c)


def build():
    d = Dino("Quartzstrix", PAL, "Avian", 0.63)
    Q = [(-8.4, 0, 6.2, 0.28, 0.28), (-6.6, 0, 5.6, 0.46, 0.46), (-4.4, 0, 5.2, 0.76, 0.76), (-2.5, 0, 5.1, 1.2, 1.25), (-1.2, 0, 5.1, 1.55, 1.7), (0.2, 0, 5.25, 1.3, 1.3),
         (1.6, 0, 5.6, 1.85, 2.0), (2.7, 0, 6.25, 1.2, 1.35), (3.7, 0, 6.85, 0.92, 1.0), (4.9, 0, 7.1, 0.8, 0.86), (5.9, 0, 7.15, 0.76, 0.8)]
    S = leib(d, Q, 15, 3, 7, tails=3, necks=3, ring=None, fin="gd", fin_h=0.5, fin_every=2, belly="b")
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "sf12a", "sf12b", "sf14a", "sf14b"))
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.25)), pitch(2), 1.5, parent=S[-1]["j"], jaw_open=18, skull=(0.95, 0.82, 0.62), snout=(1.25, 0.5, 0.32),
              bridge=0.7, taper=0.66, nose="bump", brow=22, eye=1.15, upper=3, lower=2, fang=1.3, top="bd", lip="gd", under="b", cheek=False)
    d.remove(lambda p: p.name in ("hroof", "hbrt", "hju", "hsktop"))
    eyes(d, k, 0.82, 1.2, 0.36)
    # Helmkamm: eine Quarzscheibe (Achteck) mit Glutkern
    c = k.p((-0.2, 0, 0.98))
    for i in range(4):
        r = 1.18
        d.add(f"hk{i}", "box", (2 * r, 0.22 + 0.02 * i, 2 * r * math.tan(math.pi / 8)), c, mmul(k.f.r, pitch(45 * i)), "b", "Head")
    for i in range(2):
        d.add(f"hm{i}", "box", (1.0, 0.36 + 0.02 * i, 0.42), c, mmul(k.f.r, pitch(45 + 90 * i)), "am", "Head")
    for sd, s in SIDES:
        k.blade(f"wb{sd}", (-0.1, s * 0.4, 0.2), (-1.0, s * 0.72, 0.05), 0.42, (0.3, 0, 1), 0.12, "gd")
    # kurze Flügel: gestaffelte Klingen nach hinten
    Sh, E, W = (1.5, 0.95, 6.3), (0.9, 2.1, 7.2), (0.7, 3.0, 8.2)
    nr = norm((0.5, 0.72, 0.2))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        n = mirror(nr, s)
        d.joint(jw, "Body", mirror(Sh, s)), d.joint(jt, jw, mirror(E, s))
        d.beam(f"wa{sd}", mirror(Sh, s), mirror(E, s), 0.56, 0.56, "g", jw, extend=0.3)
        d.beam(f"we{sd}", mirror(E, s), mirror(W, s), 0.46, 0.46, "g", jt, extend=0.3)
        for i in range(7):
            t = i / 6
            p = vlerp(W, E, t * 1.6) if t < 0.62 else vlerp(E, Sh, (t - 0.62) / 0.38 * 0.75)
            v = fit((-1.0, 0.25, 0.75 - 0.95 * t))
            j = jt if t < 0.62 else jw
            L = (4.4, 4.7, 4.6, 4.3, 3.8, 3.2, 2.6)[i]
            o = vmul(nr, 0.06 * i)
            a, m, e = vadd(p, o), vadd(vadd(p, vmul(v, L * 0.6)), o), vadd(vadd(p, vmul(v, L)), o)
            plate(d, f"wk{sd}{i}", mirror(a, s), mirror(m, s), 0.86, 0.14, n, "b", j)
            blade(d, f"wt{sd}{i}", mirror(vadd(m, vmul(v, -0.02)), s), mirror(e, s), 0.86, n, 0.14, "gd" if i % 2 else "am", j)
            q = vadd(vadd(p, vmul(v, L * 0.42)), vmul(nr, 0.1 + 0.06 * i))
            blade(d, f"wc{sd}{i}", mirror(vadd(p, vadd(vmul(v, 0.04), vmul(nr, 0.1 + 0.06 * i))), s), mirror(q, s), 0.8, n, 0.14, "g" if i % 2 == 0 else "bd", j)
    # Sprint: rechts vorne aufgesetzt, links hinten abgestossen
    klingenbein(d, "R", -1, (-0.9, 0.75, 4.8), (0.75, 0.95, 3.75), (1.7, 0.98, 1.05), (2.15, 0.98, 0.35), (1, 0, -0.18))
    klingenbein(d, "L", 1, (-1.0, 0.75, 4.8), (-1.5, 0.95, 3.2), (-4.2, 0.98, 2.5), (-5.0, 0.98, 1.9), (-0.55, 0, -0.85))
    for sd, s in SIDES:                                          # Kupferplatten an Schulter und Hüfte
        d.box(f"sp{sd}", (1.25, 0.3, 1.1), (1.55, 0.98 * s, 5.85), "bd", rot=mmul(roll(-16 * s), pitch(-22)))
        gem(d, f"sq{sd}", (1.6, 1.16 * s, 5.8), (0.3, 0, 1), norm((0, s, 0.25)), 0.8, 0.16, "gl")
        gem(d, f"sr{sd}", vadd(vlerp((-0.95, 0.75 * s, 4.8), (0.75 if s < 0 else -1.5, 0.95 * s, 3.75), 0.25), (0, 0.56 * s, 0)), (0.3, 0, 1), (0, s, 0), 0.95, 0.2, "gl", f"LegUpper{sd}")
    # Klingenfächer
    v0 = norm(vsub(Q[0][:3], Q[1][:3]))
    n0 = norm(cross(v0, (0, 1, 0)))
    for i, (a, L) in enumerate(((0, 3.0), (26, 2.6), (-26, 2.6), (52, 2.0), (-52, 2.0))):
        c, q = math.cos(math.radians(a)), math.sin(math.radians(a))
        v = norm(vadd(vmul(v0, c), vadd((0, q * 0.72, 0), vmul(n0, -q * 0.7))))
        feather(d, f"tf{i}", vadd(Q[0][:3], vmul(v0, -0.15)), v, norm(vadd(n0, (0, 0.9, 0))), L, 0.62, 0.14 + 0.03 * (i % 2), "b", "am" if i % 2 == 0 else "gd", "Tail3", body=0.55)
    return finish(d, never=("kl", "km", "kn", "ko", "wk", "wt", "hhk", "hk", "tf", "sb", "lth", "ltk"))

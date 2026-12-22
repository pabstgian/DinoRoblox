"""Trilure – Hybrid Trihydron + Abyssling, Legendary. Breiter Sumpfdrache auf vier Schwimmfüssen, drei Hälse in drei Richtungen.

Erkennungsmerkmal: jeder Kopf trägt eine Leuchtangel mit eigener Laterne in Gelb, Pink und Türkis. Der mittlere Hals steht hoch, der
linke sucht tief, der rechte schaut weit zur Seite. Zwei zerfranste Flossenflügel, breiter Ruderschwanz.
Gelenke: Mitte Neck..Neck3, Head, Jaw, Lure; links H1Neck, H1Neck2, H1Head, H1Jaw, H1Lure; rechts H2...; Wing/WingTip, Leg*/Front*,
Tail1..3, Rudder.
"""
from dragons._bausteine import *

PAL = palette(
    (0.10, 0.66, 0.60),            # g   Petrolgrün
    light=(0.25, 1.0, 0.92),       # gl  Laterne Türkis
    dark=(0.05, 0.40, 0.42),       # gd  dunkles Petrol
    darker=(0.04, 0.20, 0.27),     # gdd Tiefsee
    belly=(0.88, 0.98, 0.78),      # b   heller Bauch
    belly_dark=(0.55, 0.84, 0.32), # bd  Algengrün (Flossen)
    mouth=(1.0, 0.36, 0.70),       # p   Laterne Pink, Maul
    mouth_dark=(0.62, 0.18, 0.42),
    eye=(1.0, 0.92, 0.30),         # am  Laterne Gelb
)


def leib(d, Q, n, hip, chest, bevel=1.0, rr="g", **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), rr, q["j"])
    return S


def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13, n="a"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"{n}u{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"{n}v{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"{n}w{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")


def kopf(d, pre, at, R0, sc, parent, j, jj, lamp, lure, lite, n):
    """Kopf mit Angel: gebogene Rute von der Stirn, Laterne mit Kappe vor der Nase."""
    k = dhead(d, at, R0, sc, j, jj, parent, pre, jaw_open=20, skull=(0.92, 0.88, 0.62), snout=(1.1, 0.56, 0.32), bridge=0.7, taper=0.78, nose="bump",
              brow=16, eye=1.2, upper=2, lower=0 if lite else 1, fang=1.4, tooth=0.18, cheek=False, lite=lite, top="gd", lip="gd", under="b")
    d.remove(lambda p: p.name in (pre + "brt", pre + "ju", pre + "roof"))
    eyes(d, k, 0.88, 1.3, 0.36, pre=pre, n=n)
    d.joint(lure, j, k.p((0.1, 0, 0.62)))
    P = [k.p(p) for p in ((0.05, 0, 0.55), (0.0, 0, 1.3), (0.65, 0, 1.9), (1.5, 0, 1.72))]
    q = sc / 1.3
    for i in range(3):
        w = (0.24 - 0.04 * i) * q
        d.beam(f"{n}r{i}", P[i], P[i + 1], w, w, "gdd", lure, extend=w * 0.5)
    c = vadd(P[3], (0, 0, -0.42 * q))
    d.box(f"{n}k", (0.5 * q, 0.5 * q, 0.24), vadd(c, (0, 0, 0.46 * q)), "gdd", lure)
    for i, z in enumerate(((2.0, 1.25, 1.5), (1.25, 2.0, 1.5), (1.5, 1.5, 2.1))):
        d.box(f"{n}l{i}", vmul(z, 0.42 * q), c, lamp, lure)
    for sd, s in SIDES:                                          # Kiemenflossen
        k.blade(f"kf{sd}", (-0.15, s * 0.4, 0.3), (-0.95, s * 0.95, 0.42), 0.55, (0.35, 0, 1), 0.13, "bd")
    return k


def build():
    d = Dino("Trilure", PAL, "Sprawler", 0.62)
    Q = [(-6.6, 0, 2.7, 0.42, 0.5), (-5.4, 0, 2.0, 0.7, 0.8), (-3.9, 0, 1.85, 1.3, 1.15), (-2.1, 0, 2.15, 2.4, 1.7), (-0.4, 0, 2.35, 2.7, 1.8), (1.2, 0, 2.7, 2.2, 1.75),
         (2.05, 0, 3.7, 1.15, 1.2), (1.9, 0, 5.2, 0.95, 0.98), (1.55, 0, 6.7, 0.84, 0.88), (2.2, 0, 7.9, 0.78, 0.82)]
    S = leib(d, Q, 14, 3, 5, bevel=1.8, tails=3, necks=3, ring=None, fin="bd", fin_h=0.45, fin_every=2)
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su3", "hsktop") or p.name[:-1] in ("sf0", "sf6", "sf12"))
    kopf(d, "h", vadd(Q[-1][:3], (0.05, 0, -0.2)), pitch(-8), 1.4, S[-1]["j"], "Head", "Jaw", "am", "Lure", False, "a")
    # Seitenhälse
    W = (1.1, 1.0, 0.9, 0.82)
    for n, C, a, el, lamp in (("H1", [(1.0, 0.7, 2.7), (2.3, 1.9, 2.9), (3.3, 2.9, 3.0), (3.9, 3.5, 3.9)], 34, -10, "p"),
                              ("H2", [(0.9, -0.7, 2.8), (1.4, -2.2, 3.5), (1.1, -3.4, 4.7), (1.5, -4.1, 5.9)], -52, -6, "gl")):
        P = smooth(C, 4)
        m = n.lower()
        d.joint(n + "Neck", "Body", P[0]), d.joint(n + "Neck2", n + "Neck", P[2])
        for i in range(4):
            j = n + ("Neck" if i < 2 else "Neck2")
            x = norm(vsub(P[i + 1], P[i]))
            z = cross(x, norm(cross((0, 0, 1), x)))
            if n == "H2" or i == 3:                              # Kehle zeigt in Blickrichtung
                f = norm((math.cos(math.radians(a)), math.sin(math.radians(a)), -0.4))
                z = norm(vsub(vmul(f, -1), vmul(x, -dot(f, x))))
            d.beam(f"{m}n{i}", P[i], P[i + 1], W[i], W[i] * 1.03, "g", j, up=z, extend=W[i] * 0.3)
            o = vmul(z, -W[i] * 0.53)
            d.beam(f"{m}u{i}", vadd(P[i], o), vadd(P[i + 1], o), W[i] * 0.7, 0.15, "b", j, up=z)
            if i % 2:
                c = vadd(vlerp(P[i], P[i + 1], 0.55), vmul(z, W[i] * 0.45))
                blade(d, f"{m}f{i}", c, vadd(c, vadd(vmul(z, 0.75), vmul(x, -0.5))), 0.7, norm(cross(z, x)), 0.14, "bd", j)
        kopf(d, m + "h", vadd(P[4], (0, 0, -0.2)), mmul(yaw(a), pitch(el)), 1.3, n + "Neck2", n + "Head", n + "Jaw", lamp, n + "Lure", True, m + "a")
    # zerfranste Flossenflügel
    nr = norm((0.6, 0.66, 0.2))
    e1 = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
    e2 = cross(e1, nr)
    f = lambda o, a, r: vadd(o, vadd(vmul(e1, r * math.cos(math.radians(a))), vmul(e2, r * math.sin(math.radians(a)))))  # noqa: E731
    Sh, H0 = (-0.9, 1.1, 3.0), (-1.3, 1.9, 3.9)
    RY = ((2, 3.6), (30, 4.2), (58, 4.0), (86, 3.3), (114, 2.4))
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(H0))
        d.beam(f"wa{sd}", M(Sh), M(H0), 0.6, 0.6, "gd", jw, extend=0.3)
        for i, (a, r) in enumerate(RY):
            d.beam(f"wf{sd}{i}", M(H0), M(f(H0, a, r)), 0.2, 0.2, "gd", jt, up=M(nr), extend=0.1)
        for i in range(4):                                       # Haut reicht am einen Strahl weit, am nächsten nur halb
            (a, r), (b, q) = RY[i], RY[i + 1]
            tri(d, f"wm{sd}{i}", M(H0), M(f(H0, a, r * 0.92)), M(f(H0, b, q * 0.72)), 0.12, "bd", jt)
        # Schwimmfüsse
        for nm, pre, H, K, F, an in (("Leg", "l", (-2.0, 1.15, 2.2), (-2.3, 2.15, 1.75), (-2.5, 2.4, 0.3), 24), ("Front", "v", (0.9, 1.05, 2.3), (1.1, 2.0, 1.65), (1.5, 2.15, 0.3), 18)):
            H, K, F = M(H), M(K), M(F)
            ju, jl, jf = f"{nm}Upper{sd}", f"{nm}Lower{sd}", ("Foot" if nm == "Leg" else "FrontFoot") + sd
            d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
            d.beam(f"{pre}a{sd}", H, K, 1.15, 1.2, "g", ju, extend=0.3)
            d.beam(f"{pre}b{sd}", K, F, 0.8, 0.86, "g", jl, up=(1, 0, 0), extend=0.25)
            v = (math.cos(math.radians(an * s)), math.sin(math.radians(an * s)), 0)
            o = (-v[1], v[0], 0)
            b = vadd(F, (0, 0, -0.12))
            tip = [vadd(b, vadd(vmul(v, x), vmul(o, y))) for x, y in ((1.35, 1.0), (1.6, 0.0), (1.35, -1.0))]
            tri(d, f"{pre}w{sd}", vadd(b, vmul(v, -0.45)), tip[0], tip[2], 0.22, "bd", jf)
            for t in range(3):
                if t == 1:
                    d.beam(f"{pre}t{sd}", vadd(b, vmul(v, -0.1)), tip[t], 0.32, 0.34, "gd", jf)
                d.spike(f"{pre}c{sd}{t}", 0.3, 0.5, tip[t], vadd(vsub(tip[t], b), (0, 0, -0.3)), "w", jf)
        for i, (x, y, z, r) in enumerate(((0.2, 1.42, 2.75, 0.5), (-0.75, 1.55, 2.5, 0.42), (-2.2, 1.3, 2.75, 0.5))):   # Leuchtpunkte
            gem(d, f"lp{sd}{i}", M((x, y, z)), (1, 0, 0), M(norm((0, 1, 0.35))), r, 0.24, "am")
    # Ruderschwanz
    e = Q[0][:3]
    d.joint("Rudder", S[0]["j"], e)
    v = norm(vsub(e, Q[1][:3]))
    o = norm(cross(v, (0, 1, 0)))
    P = lambda a, b: vadd(e, vadd(vmul(v, a), vmul(o, b)))  # noqa: E731
    tri(d, "ra", P(-0.3, 0), P(1.3, 1.35), P(1.3, -1.35), 0.2, "bd", "Rudder")
    plate(d, "ry", P(1.25, 0), P(2.6, 0), 2.7, 0.2, (0, 1, 0), "bd", "Rudder")
    tri(d, "rc", P(2.55, 1.35), P(2.55, -1.35), P(3.4, 0), 0.2, "bd", "Rudder")
    for i, (a, b) in enumerate(((2.6, 0.95), (3.0, 0.0), (2.6, -0.95))):
        d.beam(f"rd{i}", P(-0.2, 0), P(a, b), 0.26, 0.32, "gd", "Rudder", up=(0, 1, 0))
    return finish(d, neon_names=("al", "h1al", "h2al"), first=("lp",),
                  never=("hau", "hsk", "hsn", "h1h", "h2h", "h1n", "h2n", "a", "h1a", "h2a", "wa", "wf", "wm", "sb", "rb", "la", "lb", "va", "vb", "lw", "vw", "ra", "ry", "rc"), keep=158)

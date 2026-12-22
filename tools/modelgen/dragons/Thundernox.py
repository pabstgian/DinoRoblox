"""Thundernox – Hybrid Wyvernox + Boreastor, Legendary. Schwerer Wyvern im Landeanflug, die Klauen weit vorgestreckt.

Erkennungsmerkmal: Gewitterkugel am Schwanz, eine Stachelkugel mit Blitzen zwischen den Stacheln. Weite dunkle Gewitterflügel, deren
Finger als gelbe Blitze durch die Haut zucken, vier kurze Donnerkeile als Hörner, breite helle Brust mit Blitz.
Gelenke: Neck, Neck2, Wing/WingTip, LegUpper/LegLower/Foot, Tail1..4, Mace.
"""
from dragons._bausteine import *

PAL = palette(
    (0.60, 0.68, 0.82),            # g   Sturmgrau
    light=(0.36, 0.42, 0.66),      # gl  Gewitterhaut hell
    dark=(0.32, 0.38, 0.54),       # gd  dunkles Sturmgrau
    darker=(0.17, 0.19, 0.36),     # gdd Gewitterwolke
    belly=(0.88, 0.92, 0.98),      # b   Wolkenweiss
    belly_dark=(1.0, 0.70, 0.12),  # bd  Bernstein
    mouth=(0.98, 0.42, 0.46),
    eye=(1.0, 0.90, 0.18),         # am  Blitzgelb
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

def bein(d, sd, s, H, K, A, F, w, names, pre, fd, main="g", dark="gd", nail="am"):
    """Vorgestrecktes Bein: Hüfte, Knie, Ferse, Ballen; fd = Richtung der Zehen."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    up, fd = (0, 0.05, 1), norm(fd)
    m = vlerp(H, K, 0.62)
    d.beam(f"{pre}th{sd}", vadd(H, vmul(norm(vsub(H, K)), w * 0.35)), m, w * 0.98, w * 1.5, main, ju, up=up, extend=w * 0.1)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.4), K, w * 0.8, w * 1.05, main, ju, up=up, extend=w * 0.3)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.62, w * 0.7, main, jl, up=(1, 0, 0), extend=w * 0.3)
    d.beam(f"{pre}fe{sd}", A, F, w * 0.6, w * 0.56, dark, jf, up=up, extend=w * 0.26)
    for t in (-1, 0, 1):                                         # drei lange Greifzehen und eine hinten
        v = norm(vadd(fd, (0, 0.36 * t, 0.12 if t == 0 else 0)))
        b = vadd(F, (0, 0.24 * t * w, 0))
        e = vadd(b, vmul(v, w * 0.75))
        d.beam(f"{pre}to{sd}{t + 1}", b, e, w * 0.32, w * 0.34, dark, jf, extend=w * 0.1)
        d.spike(f"{pre}cl{sd}{t + 1}", w * 0.32, w * 0.8, e, vadd(v, (0.05, 0, -0.75)), nail, jf)
    d.spike(f"{pre}cl{sd}3", w * 0.32, w * 0.75, vadd(A, (-0.05, 0, -w * 0.2)), (-0.35, 0, -1), nail, jf)


def blitz(d, name, a, b, amp, w, th, n, j, k=3, role="am"):
    """Zackiger Blitz von a nach b in der Ebene mit Normale n, k Stücke, zur Spitze dünner."""
    v = norm(vsub(b, a))
    sd = norm(cross(n, v))
    P = [a]
    for i in range(1, k):
        P.append(vadd(vlerp(a, b, i / k + (0.05 if i % 2 else -0.05)), vmul(sd, amp * (1 if i % 2 else -1))))
    P.append(b)
    for i in range(k):
        if i < k - 1:
            q = w * (1 - 0.2 * i)
            d.beam(f"{name}{i}", P[i], P[i + 1], q, th, role, j, up=n, extend=q * 0.45)
        else:
            blade(d, f"{name}{i}", vadd(P[i], vmul(norm(vsub(P[i], b)), 0.12)), b, w * 1.0, n, th * 0.92, role, j)


def keil(d, name, P, r, th, n, j):
    """Blitzzeichen aus zwei gegenläufigen Keilen; P(Höhe, seitlich) = Punkt auf der Fläche, r = halbe Höhe."""
    blade(d, name + "o", P(-0.15 * r, 0.25 * r), P(1.25 * r, 0.15 * r), 0.8 * r, n, th, "am", j)
    blade(d, name + "u", P(0.15 * r, -0.2 * r), P(-1.35 * r, -0.1 * r), 0.8 * r, n, th + 0.03, "am", j)


def build():
    d = Dino("Thundernox", PAL, "Avian", 0.6)
    Q = [(-5.6, -4.6, 2.9, 0.5, 0.5), (-6.0, -3.0, 2.3, 0.62, 0.62), (-4.9, -1.1, 2.15, 0.86, 0.86), (-3.1, -0.1, 2.75, 1.2, 1.2), (-1.5, 0, 3.7, 1.7, 1.75), (-0.5, 0, 4.7, 1.6, 1.6),
         (0.55, 0, 5.85, 2.5, 2.5), (1.35, 0, 7.05, 1.5, 1.6), (1.6, 0, 8.1, 1.15, 1.2), (2.25, 0, 8.95, 1.0, 1.05)]
    S = leib(d, Q, 13, 4, 7, bevel=1.35, up=(-0.35, 0, 1), tails=4, necks=2, ring=None, fin="gdd", fin_h=0.4, fin_every=2, belly="b")
    d.remove(lambda p: p.name in ("su0", "su1", "su2"))
    k = dhead(d, (2.3, 0, 8.75), pitch(-10), 1.6, parent=S[-1]["j"], jaw_open=20, skull=(0.98, 0.94, 0.66), snout=(1.05, 0.62, 0.36), bridge=0.62, taper=0.78,
              nose="bump", brow=20, eye=1.2, upper=3, lower=2, fang=1.5, cheek=False, top="gd", lip="gdd", under="b", jaw=(0.94, 0.22))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, 0.94, 1.3, 0.36)
    for sd, s in SIDES:                                          # vier Donnerkeile
        for i, (x, y, z, v, L, w) in enumerate(((-0.02, 0.28, 0.62, (-0.42, 0.34, 1), 0.95, 0.36), (-0.28, 0.42, 0.42, (-1, 0.75, 0.35), 0.85, 0.32))):
            a, v = k.p((x, s * y, z)), norm(k.dir((v[0], v[1] * s, v[2])))
            m = vadd(a, vmul(v, L * 0.55))
            d.beam(f"dk{sd}{i}", a, m, w * 1.6, w * 1.6, "gdd", "Head", extend=0.1)
            blade(d, f"dl{sd}{i}", vadd(m, vmul(v, -0.05)), vadd(a, vmul(v, L * 1.6)), w * 2.3, (0, 1, 0) if i == 0 else (0.3, 0, 1), 0.36, "am", "Head")
    # Brust: heller Panzer mit Blitz
    q = S[8]
    dn = norm((0.86, 0, -0.5))
    nb = lambda a, b=0.0: vadd(vadd((0.6, 0, 5.75), vmul(dn, 1.42)), vadd(vmul(norm((0.5, 0, 0.86)), a), (0, b, 0)))  # noqa: E731
    d.add("bp0", "box", (2.3, 1.75, 0.34), nb(-0.1), cols(norm((0.5, 0, 0.86)), (0, 1, 0), norm(cross((0.5, 0, 0.86), (0, 1, 0)))), "b")
    keil(d, "bb", nb, 1.05, 0.62, dn, "Body")
    # Gewitterflügel
    u, v = norm((-0.24, 0.8, 0.55)), None
    nr = norm((0.8, 0.42, 0.42))
    fit = lambda w: norm(vsub(w, vmul(nr, dot(w, nr))))  # noqa: E731
    Sh, E, W = (0.25, 1.15, 6.3), (-0.5, 2.8, 7.2), (-0.35, 4.3, 8.9)
    dirs = [fit((-0.25, 0.55, 1.0)), fit((-0.35, 1.0, 0.42)), fit((-0.4, 1.0, -0.3)), fit((-0.3, 0.55, -1.0))]
    LN = (4.9, 6.2, 5.9, 5.0)
    T = [vadd(W, vmul(a, L)) for a, L in zip(dirs, LN)]
    Ro = (-1.3, 0.9, 4.0)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        n = M(nr)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(Sh), M(E), 0.8, 0.8, "g", jw, extend=0.4)
        d.beam(f"wb{sd}", M(E), M(W), 0.6, 0.6, "g", jw, extend=0.25)
        d.box(f"wk{sd}", (0.78,) * 3, M(W), "gd", jt, rot=rot(roll(45), pitch(35)))
        d.spike(f"wc{sd}", 0.42, 1.2, M(W), M((0.6, -0.1, 1)), "am", jt)
        for i in range(4):
            blitz(d, f"wf{sd}{i}", M(W), M(T[i]), 0.3, 0.42, 0.36, n, jt)
        for i in range(3):
            a, b = vlerp(W, T[i], 0.93), vlerp(W, T[i + 1], 0.93)
            m = vlerp(vlerp(a, b, 0.5), W, 0.2)
            tri(d, f"wm{sd}{i}", M(W), M(a), M(m), 0.1, "gdd" if i % 2 == 0 else "gl", jt)
            tri(d, f"wn{sd}{i}", M(W), M(m), M(b), 0.14, "gl" if i % 2 == 0 else "gdd", jt)
        e = vlerp(W, T[3], 0.93)
        m = vlerp(vlerp(e, Ro, 0.5), E, 0.25)
        tri(d, f"wo{sd}", M(W), M(e), M(E), 0.1, "gdd", jw)
        tri(d, f"wp{sd}", M(E), M(e), M(m), 0.12, "gl", jw)
        tri(d, f"wq{sd}", M(E), M(m), M(Ro), 0.1, "gdd", jw)
        tri(d, f"wr{sd}", M(E), M(Ro), M(Sh), 0.12, "gl", jw)
        d.box(f"sp{sd}", (1.35, 0.42, 1.15), M((0.35, 1.36, 6.0)), "gd", rot=mmul(roll(-24 * s), pitch(-30)))
        # Beine vorgestreckt
        o = 0.0 if s > 0 else -0.45
        bein(d, sd, s, (-1.1, 0.95, 3.7), (0.95, 1.45, 3.5 + o * 0.4), (1.75 + o, 1.55, 1.95), (2.5 + o, 1.6, 1.6), 1.25, ("LegUpper", "LegLower", "Foot"), "l", (1, 0, 0.25))
        gem(d, f"lg{sd}", M((-0.45, 1.6, 3.65)), (1, 0, 0), (0, 1, 0), 0.8, 0.2, "am", f"LegUpper{sd}")
    # Gewitterkugel
    N = norm((0.55, -0.82, 0.1))                                 # Ebene der Stacheln: aus allen Ansichten sichtbar
    e1, e2 = norm(cross(N, (0, 0, 1))), (0, 0, 1)
    c = vadd(Q[0][:3], (0.75, -1.0, 0.55))
    d.joint("Mace", S[0]["j"], Q[0][:3])
    ball(d, "mk", c, 1.4, "gdd", "Mace")
    for i in range(8):
        a = math.radians(45 * i + 10)
        o = vadd(vmul(e1, math.cos(a)), vmul(e2, math.sin(a)))
        if i % 2 == 0:
            d.spike(f"ms{i}", 0.85, 1.5, vadd(c, vmul(o, 1.1)), o, "bd", "Mace")
        else:
            blitz(d, f"mb{i}", vadd(c, vmul(o, 1.0)), vadd(c, vmul(o, 3.0)), 0.3, 0.5, 0.4, N, "Mace", k=2)
    for sd, s in SIDES:
        f = (0, 1, 0) if s > 0 else (1, 0, 0)                     # Blitzzeichen auf den sichtbaren Seiten
        y = cross(f, (0, 0, 1))
        keil(d, f"mg{sd}", lambda a, b: vadd(c, vadd(vmul(y, b), (0, 0, a))), 0.85, 2.94, f, "Mace")
    return finish(d, first=("mg", "lcl", "wc", "lg"), never=("hau", "hsk", "hsn", "hbw", "wa", "wb", "wm", "wn", "wo", "wp", "wq", "wr", "wf", "wk", "sb", "rb", "lth", "ltk", "lsh", "lfe", "mk", "ms", "mb", "dl", "dk", "bp", "bb"), keep=152)

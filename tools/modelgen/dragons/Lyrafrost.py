"""Lyrafrost – Hybrid Iridrax + Cranivor (Kristall + Eis), Mythic, Grösse 8. Schreitvogel-Drache im Tanzschritt.

Erkennungsmerkmal: der Schwanz trägt eine grosse leuchtende Leier aus zwei geschwungenen Federn mit Saiten. Hals weit zurückgebogen,
ein Bein hoch nach vorne gestreckt, zwei schmale Fächerflügel (Cranivor) mit Kristallaugen (Iridrax): rechts hoch, links tief.
Gelenke: Neck..Neck3, Wing/WingTip, LegUpper/LegLower/Foot, Tail1..3, Lyre (Leier), Strings (Saiten).
"""
from dragons._bausteine import *

PAL = palette(
    (0.90, 0.42, 0.24),            # g   Kupferrot
    light=(0.62, 0.92, 1.0),       # gl  Eisblau
    dark=(0.62, 0.20, 0.17),       # gd  dunkles Kupfer
    darker=(0.13, 0.27, 0.52),     # gdd Frostnacht
    belly=(0.96, 0.98, 1.0),       # b   Schnee
    belly_dark=(1.0, 0.70, 0.36),  # bd  helles Kupfergold
    mouth=(0.96, 0.46, 0.46),
    eye=(0.42, 1.0, 0.96),         # am  Kristall-Cyan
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


def eyes(d, k, W, e=1.2, z=0.36):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.065 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def keil(d, name, D, a, b, th, role, j="Body", mat=None):
    """Ein Keil: rechter Winkel bei D, Katheten a und b (Vektoren)."""
    x, z = norm(a), norm(b)
    d.add(name, "wedge", (vlen(a), th, vlen(b)), vadd(D, vmul(vadd(a, b), 0.5)), cols(x, cross(z, x), z), role, j, LOD_CORE, mat)


def build():
    d = Dino("Lyrafrost", PAL, "Avian", 0.54)
    Q = [(-3.5, 0, 4.4, 0.4, 0.4), (-2.6, 0, 4.0, 0.62, 0.62), (-1.3, 0, 4.35, 1.2, 1.2), (-0.3, 0, 4.75, 1.0, 1.0), (0.9, 0, 5.5, 1.4, 1.5), (1.45, 0, 6.6, 0.88, 0.96),
         (0.95, 0, 7.8, 0.68, 0.74), (0.2, 0, 8.9, 0.58, 0.62), (0.5, 0, 9.9, 0.54, 0.58), (1.35, 0, 10.35, 0.54, 0.56)]
    S = leib(d, Q, 15, 2, 5, bevel=0.95, tails=2, necks=3, ring=None, fin=None, belly="b", up=(-0.4, 0, 1))
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.18)), pitch(-10), 1.4, parent=S[-1]["j"], jaw_open=14, skull=(0.88, 0.76, 0.58), snout=(1.15, 0.44, 0.3), bridge=0.75,
              taper=0.62, nose="flat", brow=16, eye=1.2, upper=2, lower=1, fang=0.9, cheek=False, top="gd", lip="gl", under="b")
    d.remove(lambda p: p.name in ("hbrt", "hroof", "hju", "su0", "su1", "su2", "su3", "su4", "su5"))
    eyes(d, k, 0.76, 1.2, 0.34)
    for i, (y, L) in enumerate(((0.0, 2.0), (0.3, 1.65), (-0.3, 1.65))):      # Kopfschmuck: drei Stäbe mit Kugeln
        a, b = k.p((-0.15, y * 0.6, 0.55)), k.p((-0.15 - L * 0.5, y * 2.6, 0.55 + L * 0.8))
        d.beam(f"hst{i}", a, b, 0.13, 0.13, "bd", "Head", extend=0.1)
        ball(d, f"hsk{i}", b, 0.3, "am", "Head", simple=True)
    for sd, s in SIDES:                                        # Wangenfeder
        k.blade(f"wg{sd}", (-0.1, s * 0.38, 0.3), (-1.05, s * 0.75, 0.42), 0.36, (0.3, s, 0.4), 0.12, "gl")
    # Zacken am Halsrücken, Schulterschmuck
    for i in (8, 10, 12):
        q = S[i]
        o = q["at"](0, 0, q["h"] * 0.42)
        blade(d, f"nz{i}", o, vadd(o, vadd(vmul(q["z"], 0.62), vmul(q["x"], -0.35))), 0.6, q["y"], 0.14, "gl", q["j"])
    # schmale Fächerflügel: rechts hoch, links tief (Tanz)
    nr = norm((0.68, 0.6, 0.2))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    u, w = fit((-0.2, 0.3, 1)), fit((-1, 0.9, 0))
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        n = mirror(nr, s)
        if s < 0:
            A, E, W, G, L = (0.6, 0.6, 6.0), (-0.1, 1.6, 7.3), (-0.2, 2.5, 8.8), (0, 60), 4.6
        else:
            A, E, W, G, L = (0.4, 0.6, 5.9), (-0.7, 1.9, 6.7), (-1.5, 3.4, 6.6), (72, 132), 4.4
        d.joint(jw, "Body", mirror(A, s)), d.joint(jt, jw, mirror(W, s))
        d.beam(f"wa{sd}", mirror(A, s), mirror(E, s), 0.44, 0.44, "g", jw, extend=0.25)
        d.beam(f"wb{sd}", mirror(E, s), mirror(W, s), 0.34, 0.34, "g", jw, extend=0.2)
        gem(d, f"wj{sd}", mirror(W, s), (0, 0, 1), n, 0.7, 0.5, "am", jt)

        def F(g, r, h=0.0):
            g = math.radians(g)
            return mirror(vadd(vadd(W, vmul(vadd(vmul(u, math.cos(g)), vmul(w, math.sin(g))), r)), vmul(nr, h)), s)
        N = 5
        st = (G[1] - G[0]) / N
        for i in range(N):
            g0, g1 = G[0] + st * i, G[0] + st * (i + 1)
            tri(d, f"wm{sd}{i}", mirror(W, s), F(g0, L), F(g1, L), 0.09 + 0.02 * i, "gl" if i % 2 else "g", jt)
            gm = (g0 + g1) / 2                                 # Randklinge mit Kristallauge
            v = vsub(F(gm, 1), mirror(W, s))
            plate(d, f"wn{sd}{i}", F(gm, L * 0.72), F(gm, L * 1.02), 0.98, 0.22, n, "gdd", jt)
            blade(d, f"wt{sd}{i}", F(gm, L * 1.0), F(gm, L * 1.28), 0.98, n, 0.26, "gl" if i % 2 == 0 else "b", jt)
            gem(d, f"we{sd}{i}", F(gm, L * 0.87), v, n, 0.92, 0.3, "b", jt), gem(d, f"wf{sd}{i}", F(gm, L * 0.87), v, n, 0.5, 0.38, "am", jt)
        for i in (0, 2, 3, N):
            d.beam(f"wr{sd}{i}", mirror(W, s), F(G[0] + st * i, L * 1.02), 0.13, 0.2, "gdd", jt, up=n)
        R0 = mirror((-1.0, 0.5, 5.2), s)
        g = G[1]
        tri(d, f"wx{sd}", mirror(E, s), mirror(W, s), F(g, L * 0.62), 0.09, "gd", jw)
        tri(d, f"wy{sd}", mirror(E, s), F(g, L * 0.62), R0, 0.09, "gd", jw)
        tri(d, f"wz{sd}", mirror(E, s), R0, mirror(A, s), 0.09, "gd", jw)
    # Beine: rechts Standbein auf Zehenspitzen, links hoch nach vorne gestreckt
    for sd, s, H, K, A, F, fd in (("R", -1, (-1.0, 0.5, 4.3), (-0.35, 0.65, 2.95), (-1.05, 0.62, 1.3), (-0.75, 0.6, 0.22), (1, 0, -0.1)),
                                  ("L", 1, (-0.7, 0.55, 4.4), (1.05, 0.8, 4.45), (2.35, 0.85, 3.45), (3.15, 0.85, 3.35), (1, 0, 0.35))):
        H, K, A, F = (mirror(p, s) for p in (H, K, A, F))
        ju, jl, jf = f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
        up = (1, 0, 0.1) if s < 0 else (0, 0, 1)
        d.beam(f"lt{sd}", H, vlerp(H, K, 0.6), 0.86, 1.25, "g", ju, up=up, extend=0.2)
        d.beam(f"lk{sd}", vlerp(H, K, 0.4), K, 0.62, 0.78, "g", ju, up=up, extend=0.2)
        d.beam(f"ls{sd}", K, A, 0.36, 0.4, "gdd", jl, up=up, extend=0.2)
        d.beam(f"lg{sd}", vlerp(K, A, 0.42), vlerp(K, A, 0.58), 0.5, 0.54, "bd", jl, up=up)
        d.beam(f"lf{sd}", A, F, 0.32, 0.34, "gdd", jf, up=up, extend=0.15)
        fd = norm(fd)
        for t, a in enumerate((-32, 0, 32)):
            v = norm((fd[0] * math.cos(math.radians(a)), math.sin(math.radians(a)), fd[2]))
            e = vadd(F, vmul(v, 0.62))
            d.beam(f"lz{sd}{t}", F, e, 0.24, 0.24, "gdd", jf, extend=0.1)
            d.spike(f"lc{sd}{t}", 0.22, 0.46, e, v, "w", jf)
        gem(d, f"lj{sd}", vadd(vlerp(H, K, 0.3), (0, 0.46 * s, 0)), (0, 0, 1), (0, s, 0), 0.8, 0.14, "gl", ju)
    # Leier: Ebene schräg gestellt, damit sie von vorne und von der Seite zu sehen ist
    n = norm((0.72, -0.66, 0.12))
    e2 = norm(vsub((-0.22, 0, 1), vmul(n, dot((-0.22, 0, 1), n))))
    e1 = cross(e2, n)
    O = vadd(Q[0][:3], (-0.35, 0, 0.35))
    X = lambda a, b, h=0.0: vadd(O, vadd(vadd(vmul(e1, a), vmul(e2, b)), vmul(n, h)))  # noqa: E731
    d.joint("Tail3", "Tail2", Q[0][:3]), d.joint("Lyre", "Tail3", O), d.joint("Strings", "Lyre", X(0, 0.8))
    d.beam("tk", Q[0][:3], X(0, 0.2), 0.42, 0.42, "bd", "Tail3", extend=0.3)
    C = smooth([(0.3, 0.05, 0), (1.5, 0.7, 0), (1.95, 2.2, 0), (1.35, 3.8, 0), (1.3, 5.0, 0), (2.1, 5.9, 0), (2.95, 5.45, 0), (2.7, 4.75, 0)], 9)
    for sd, s in SIDES:
        P = [X(c[0] * s, c[1]) for c in C]
        for i in range(9):
            t = i / 8
            w = 0.5 + 0.55 * math.sin(math.pi * min(1, t * 1.25)) if t < 0.8 else 0.42
            r = "g" if i % 2 == 0 else "bd"
            plate(d, f"ly{sd}{i}", vlerp(P[i], P[i + 1], -0.07), vlerp(P[i], P[i + 1], 1.07), w, 0.26 + 0.02 * (i % 2), n, "gl" if i >= 7 else r, "Lyre")
            if i < 7:                                          # leuchtender Kiel
                d.beam(f"lx{sd}{i}", P[i], P[i + 1], 0.16, 0.42, "am", "Lyre", up=n, extend=0.04)
        ball(d, f"lb{sd}", P[9], 0.3, "am", "Lyre", simple=True)
    for i, (a, b0, b1) in enumerate(((-0.8, 0.75, 4.35), (-0.4, 0.55, 4.35), (0.0, 0.45, 4.35), (0.4, 0.55, 4.35), (0.8, 0.75, 4.35))):
        d.beam(f"sa{i}", X(a, b0), X(a, b1), 0.1, 0.1, "am" if i % 2 == 0 else "gl", "Strings", up=n)
    d.beam("lq", X(-1.65, 4.4), X(1.65, 4.4), 0.32, 0.4, "gdd", "Lyre", up=n)
    gem(d, "lo", X(0, 0.35), e2, n, 1.5, 0.44, "gdd", "Lyre"), gem(d, "lp", X(0, 0.35), e2, n, 0.95, 0.56, "am", "Lyre")
    return finish(d, first=("lc", "lz", "su"), neon_names=("sa",), never=("hsk", "hsn", "hbr", "hbw", "hjw", "ly", "sa", "lq", "wm", "wn", "wa", "wb", "sb", "lt", "lk", "ls", "lf", "hst", "hsk", "wx", "wy", "wz", "hau"))

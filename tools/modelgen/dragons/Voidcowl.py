"""Voidcowl – Hybrid Nebulon + Grimsoot, Mythic. Schwebender Kapuzendrache ohne Beine, der Umhang ist sein Unterkörper.

Erkennungsmerkmal: die tiefe Kapuze hat die Form eines aufgerissenen Drachenmauls, darin ist kein Gesicht, nur zwei Sterne. Zwei
Hornspitzen, lange Greifarme, Flügel wie ein zerrissener Sternenhimmel, der spitze Umhang löst sich in pink-blaue Nebelspitzen auf.
Gelenke: Neck, Neck2, Head, Jaw, ArmUpper/ArmLower/Hand, Wing/WingTip, Cloak (Umhang), Tail1..4 (Nebelschweif).
"""
from dragons._bausteine import *

PAL = palette(
    (0.20, 0.17, 0.34),            # g   Tinte
    light=(0.32, 0.66, 1.0),       # gl  Nebelblau
    dark=(0.34, 0.24, 0.58),       # gd  Tintenviolett
    darker=(0.09, 0.07, 0.19),     # gdd Leere
    belly=(1.0, 0.42, 0.84),       # b   Nebelpink
    belly_dark=(0.60, 0.36, 1.0),  # bd  Nebelviolett
    mouth=(0.70, 0.22, 0.60),
    teeth=(0.92, 0.88, 1.0),       # w   Mondknochen
    eye=(1.0, 0.97, 0.72),         # am  Sterne
)


def prof(*st):
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def fit(v, n):
    return norm(vsub(v, vmul(n, dot(v, n))))


def stern(d, name, c, r, j, w=0.11):
    """Räumlicher Stern aus drei gekreuzten Stäben und einem Kern: aus jeder Richtung ein Stern."""
    for i, sz in enumerate(((r, w, w), (w, r, w), (w, w, r))):
        d.add(f"{name}{i}", "box", sz, c, IDENT, "am", j)
    d.add(f"{name}k", "box", (r * 0.5,) * 3, c, rot(roll(45), pitch(35)), "am", j)


def build():
    d = Dino("Voidcowl", PAL, "Pterosaur", 0.6)
    P = smooth([(-6.7, 0, 1.9), (-5.5, 0, 0.6), (-3.9, 0, 0.5), (-2.3, 0, 1.8), (-1.0, 0, 3.8), (-0.55, 0, 5.4), (-0.15, 0, 6.9), (0.25, 0, 8.0), (0.75, 0, 8.8)], 13)
    S = serpent(d, P, prof((0, 0.3, 0.3), (0.3, 0.74, 0.74), (0.5, 0.9, 0.9), (0.62, 1.05, 1.05), (0.8, 1.75, 1.45), (0.9, 1.1, 1.1), (1, 0.95, 0.95)),
                body=(0.5, 0.84), tails=4, necks=2, ring=None, fin=None, belly=None, up=(-1, 0, 0.35), extend=0.34)
    n = len(S)
    for p in d.parts:                                            # Schweif: Tinte geht in Nebel über
        if p.name[:2] == "sb":
            i = int(p.name[2:])
            p.role = ("b", "b", "bd", "gl", "bd")[i] if i < 5 else "g"
    for i, q in enumerate(S):
        if q["w"] > 1.2 and q["j"] == "Body":
            d.add(f"rb{i}", "box", (q["L"] + 0.2, q["w"] * 1.2, q["h"] * 0.6), q["c"], cols(q["x"], q["y"], q["z"]), "gd", "Body")
        if i >= 7:                                               # Bauchschuppen leuchten schwach violett
            d.add(f"bp{i}", "box", (q["L"] * 0.72, q["w"] * 0.5, 0.2), q["at"](0, 0, -q["h"] * 0.5), cols(q["x"], q["y"], q["z"]), "bd", q["j"])
        if i in (8, 9, 10, 11):                            # Rückenzacken
            blade(d, f"rz{i}", q["at"](0.1, 0, q["h"] * 0.44), q["at"](-0.5, 0, q["h"] * 0.5 + 0.65), 0.7, (0, 1, 0), 0.2, "bd" if i % 2 else "gl", q["j"])
    # Umhang: zwei Lagen spitzer Bahnen, aussen Tinte, innen Nebel
    top, ax = (-0.62, 0, 5.3), norm((-0.42, 0, -1))
    X = norm(cross((0, 1, 0), ax))
    d.joint("Cloak", "Body", top)
    for lay, (m, r0, r1, L, W, z0, off) in enumerate(((8, 0.86, 1.72, 6.0, 1.28, 0.0, 0.0), (6, 0.7, 1.6, 6.9, 1.15, 0.35, 22.5))):
        for i in range(m):
            a = math.radians(360 * i / m + off)
            o = vadd(vmul(X, math.cos(a)), (0, math.sin(a), 0))
            t = vadd(vmul(X, -math.sin(a)), (0, math.cos(a), 0))
            l = L * (1.0 if i % 2 == 0 else 0.8)
            A = vadd(vadd(top, vmul(ax, z0)), vmul(o, r0))
            B = vadd(vadd(top, vmul(ax, z0 + l * 0.42)), vmul(o, r1))
            C = vadd(vadd(top, vmul(ax, z0 + l)), vmul(o, r1 * 0.7))
            role = ("g" if i % 2 else "gdd") if lay == 0 else ("b", "gl", "bd", "gl")[i % 4]
            nn = norm(cross(t, vsub(B, A)))
            if lay == 0:
                plate(d, f"ca{i}", A, vlerp(A, B, 1.03), W, 0.2 + 0.03 * (i % 2), nn, role, "Cloak")
                blade(d, f"cb{i}", B, C, W, norm(cross(t, vsub(C, B))), 0.2, role, "Cloak")
            else:
                blade(d, f"cc{i}", vlerp(A, B, 0.55), C, W, norm(cross(t, vsub(C, B))), 0.16, role, "Cloak")
    # Schulterschwingen des Umhangs
    for sd, s in SIDES:
        blade(d, f"sk{sd}", (-0.05, s * 0.55, 7.35), (0.05, s * 2.05, 6.35), 1.5, (0.45, s * 0.35, 0.8), 0.34, "gd")
    # ---- Kapuze = hohles Drachenmaul
    sc = 1.75
    at = (0.75, 0, 8.75)
    k = Kit(d, at, pitch(4), sc, "Head", "Jaw", "h", 27)
    d.joint("Head", S[-1]["j"], k.p((-0.15, 0, 0.1)))
    d.joint("Jaw", "Head", k.p((0, 0, -0.12)))
    k.box("bk", (0.42, 1.0, 1.0), (-0.32, 0, 0.28), "g")                       # Hinterkopf
    k.box("vo", (0.72, 0.78, 0.8), (0.12, 0, 0.26), "k")                       # die Leere
    k.box("tp", (0.92, 1.12, 0.22), (0.1, 0, 0.78), "g", r=pitch(-4))          # Kapuzendach
    k.box("tq", (0.95, 0.5, 0.14), (0.1, 0, 0.92), "gd", r=pitch(-4))
    for sd, s in SIDES:
        k.box(f"si{sd}", (0.72, 0.18, 0.98), (0.02, s * 0.48, 0.24), "g", r=pitch(8))                    # Seitenwand
        k.box(f"sj{sd}", (0.13, 0.24, 0.98), (0.4, s * 0.48, 0.22), "bd", r=pitch(8))                    # leuchtender Saum
        k.blade(f"ho{sd}", (-0.12, s * 0.36, 0.8), (-0.95, s * 0.72, 1.55), 0.56, (0.45, s * 0.6, 0.6), 0.34, "gd")
        k.blade(f"hq{sd}", (-0.52, s * 0.53, 1.16), (-1.3, s * 0.86, 1.9), 0.28, (0.45, s * 0.6, 0.6), 0.26, "b")
        k.blade(f"wz{sd}", (0.0, s * 0.56, 0.2), (-0.72, s * 0.82, -0.12), 0.6, (0.2, s, 0.1), 0.2, "gd")  # Wangenzacke
        # Oberkiefer: Seitenkanten der Schnauze mit Zähnen
        for t, (x, L) in enumerate(((0.92, 0.17), (1.16, 0.2), (1.38, 0.36))):
            k.blade(f"ut{sd}{t}", (x, s * (0.33 - 0.05 * (x > 1)), 0.54), (x + 0.03, s * 0.29, 0.54 - L), 0.15, (0, 1, 0), 0.1, "w")
    k.box("sn", (0.62, 0.82, 0.24), (0.78, 0, 0.66), "g", r=pitch(3))
    k.box("sm", (0.62, 0.62, 0.22), (1.26, 0, 0.62), "g", r=pitch(3))
    k.wedge("br", (0.72, 0.46, 0.2), (0.86, 0, 0.85), "gd", r=pitch(3))
    k.box("no", (0.24, 0.56, 0.14), (1.43, 0, 0.75), "gd", r=pitch(3))
    for sd, s in SIDES:
        k.box(f"ns{sd}", (0.1, 0.12, 0.1), (1.53, s * 0.17, 0.75), "b")
        k.box(f"bw{sd}", (0.62, 0.16, 0.12), (0.56, s * 0.42, 0.86), "bd", r=mmul(yaw(-10 * s), pitch(-12)))
    # Unterkiefer
    k.box("jw", (1.36, 0.6, 0.2), (0.7, 0, -0.18), "g", jaw=True)
    k.box("jb", (0.55, 0.86, 0.26), (0.14, 0, -0.2), "g", jaw=True)
    k.box("ji", (1.2, 0.44, 0.05), (0.72, 0, -0.07), "pd", jaw=True)
    k.box("jt", (0.75, 0.24, 0.05), (0.66, 0, -0.03), "p", jaw=True)
    for sd, s in SIDES:
        for t, (x, L) in enumerate(((1.28, 0.3), (0.98, 0.17), (0.7, 0.2))):
            k.blade(f"lt{sd}{t}", (x, s * 0.25, -0.1), (x + 0.02, s * 0.25, -0.1 + L), 0.14, (0, 1, 0), 0.1, "w", jaw=True)
    for sd, s in SIDES:                                          # Sternenaugen in der Leere
        stern(d, f"st{sd}", k.p((0.6, s * 0.2, 0.24)), 0.6, "Head", 0.12)
    # Greifarme mit weiten Ärmeln
    for sd, s in SIDES:
        A, B, W = ((0.0, 0.95, 6.9), (0.75, 2.15, 5.7), (2.45, 2.35, 5.9)) if s > 0 else ((0.0, 0.95, 6.9), (0.7, 2.2, 5.85), (2.1, 2.45, 4.75))
        A, B, W = (mirror(p, s) for p in (A, B, W))
        ju, jl, jh = f"ArmUpper{sd}", f"ArmLower{sd}", f"Hand{sd}"
        d.joint(ju, "Body", A), d.joint(jl, ju, B), d.joint(jh, jl, W)
        d.beam(f"aa{sd}", A, B, 0.62, 0.68, "g", ju, extend=0.15)
        d.beam(f"ab{sd}", B, W, 0.46, 0.46, "gd", jl, extend=0.1)
        v = norm(vsub(W, B))
        m = vlerp(B, W, 0.42)
        d.beam(f"ac{sd}", B, m, 0.84, 0.9, "g", jl, extend=0.16)
        tri(d, f"ad{sd}", vadd(B, (-0.35, 0, -0.1)), vadd(m, (0, 0, -0.2)), vadd(m, (-0.5, 0, -1.9)), 0.3, "gdd", jl)
        tri(d, f"ae{sd}", vadd(m, (-0.05, 0, -0.2)), vadd(m, (0.3, 0, -0.1)), vadd(m, (-0.3, 0, -2.3)), 0.2, "b", jl)
        d.beam(f"ah{sd}", W, vadd(W, vmul(v, 0.5)), 0.72, 0.42, "gd", jh, extend=0.08)
        h = vadd(W, vmul(v, 0.45))
        for i in range(4):                                       # lange Knochenkrallen
            q = i - 1.5
            a = vadd(h, (0, 0.2 * q, 0))
            b = vadd(a, vadd(vmul(v, 0.5), (0.1, 0.16 * q, 0.16)))
            c = vadd(b, vadd(vmul(v, 0.45), (0.2, 0.06 * q, -0.5)))
            d.beam(f"ai{sd}{i}", a, b, 0.18, 0.2, "gd", jh, extend=0.05)
            blade(d, f"aj{sd}{i}", b, c, 0.24, (0, 1, 0), 0.16, "w", jh)
    # Flügel: zerrissener Sternenhimmel
    nr = norm((0.68, 0.58, 0.2))
    u = fit((-0.12, 0.35, 1.0), nr)
    w = norm(cross(u, nr))
    w = w if w[0] < 0 else vmul(w, -1)
    f = lambda p, a, L, z=0.0: vadd(vadd(p, vmul(nr, z)), vmul(vadd(vmul(u, math.cos(math.radians(a))), vmul(w, math.sin(math.radians(a)))), L))  # noqa: E731
    Sh = (-0.35, 0.75, 7.2)
    E = f(Sh, 62, 2.2)
    W = f(E, 10, 2.5)
    T = [(16, 5.0), (52, 5.9), (88, 6.0), (124, 5.6)]
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(f(Sh, 62, -0.4)), M(E), 0.46, 0.46, "gd", jw, extend=0.2)
        d.beam(f"wb{sd}", M(E), M(W), 0.38, 0.38, "gd", jw, extend=0.15)
        blade(d, f"wc{sd}", M(W), M(f(W, -28, 1.2)), 0.42, M(nr), 0.3, "w", jt)
        for i, (a, L) in enumerate(T):
            d.beam(f"wf{sd}{i}", M(W), M(f(W, a, L)), 0.2, 0.24, "bd", jt, extend=0.05, up=M(nr))
        for i in range(3):
            (a, L), (b, K) = T[i], T[i + 1]
            m = (a + b) / 2
            tri(d, f"wm{sd}{i}", M(W), M(f(W, a, L * 0.93)), M(f(W, m, L * 0.56)), 0.1, "gdd", jt)
            tri(d, f"wn{sd}{i}", M(W), M(f(W, m, L * 0.56)), M(f(W, b, K * 0.74)), 0.16, "g" if i % 2 else "gd", jt)
            # Nebelfetzen hängen am Riss
            blade(d, f"wt{sd}{i}", M(f(W, m + 5, L * 0.42)), M(f(W, m + 9, L * 0.98)), 0.95, M(nr), 0.2, ("b", "gl", "b")[i], jt)
            g = f(W, a + 10, L * (0.42, 0.5, 0.36)[i])
            gem(d, f"ws{sd}{i}", M(g), M(u), M(nr), (0.62, 0.46, 0.56)[i], 0.3, "am", jt)
        R0 = (-1.05, 0.55, 5.4)
        e3 = f(W, T[3][0], T[3][1] * 0.86)
        tri(d, f"wo{sd}", M(W), M(e3), M(E), 0.1, "gdd", jw)
        tri(d, f"wp{sd}", M(E), M(f(E, 132, 3.0)), M(R0), 0.12, "gd", jw)
        tri(d, f"wq{sd}", M(E), M(R0), M(Sh), 0.1, "gdd", jw)
        blade(d, f"wu{sd}", M(f(E, 138, 1.3, 0.03)), M(f(E, 142, 4.2, 0.03)), 0.8, M(nr), 0.16, "gl", jw)
    return finish(d, neon=("am", "b", "gl"), neon_names=("cc", "sj", "hsj"), never=("sb", "rb", "hbk", "hvo", "htp", "hsi", "hsj", "hho", "hsn", "hsm", "hjw", "hjb", "hut", "ca", "cb", "cc", "wm", "wn", "wo", "wp", "wq", "wa", "wb", "aa", "ab", "ac", "ah", "st"), keep=158)

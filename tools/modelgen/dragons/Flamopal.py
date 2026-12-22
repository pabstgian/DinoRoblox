"""Flamopal – Hybrid Opaline + Flamling, Epic. Flamingo-Drache in Rosa und Perlweiss, steht auf EINEM Bein.

Erkennungsmerkmal: Flamingo-Pose (ein langes Standbein, das andere angezogen), sehr langer S-Hals und eine nach unten gebogene
Schnauze mit schwarzer Spitze. Hoch gestellte Federflügel, innen Opalfarben; Flammenfedern an Kopf und Schwanz.
Gelenke: Neck..Neck4, Wing/WingTip, LegUpper/LegLower/Foot, Tail1..2.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.50, 0.66),             # g   Flamingorosa
    light=(0.52, 0.94, 0.84),      # gl  Opal mint
    dark=(0.93, 0.26, 0.48),       # gd  Himbeer
    darker=(0.98, 0.46, 0.20),     # gdd Flammenorange
    belly=(1.0, 0.96, 0.95),       # b   Perlweiss
    belly_dark=(0.55, 0.72, 1.0),  # bd  Opal himmelblau
    mouth=(0.88, 0.20, 0.36),
    pupil=(0.10, 0.08, 0.13),      # k   schwarze Schnauzenspitze, Krallen
    eye=(1.0, 0.86, 0.34),         # am  Glut
)


def prof(*st):
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def flamme(d, name, a, v, nrm, L, W, th, j, outer="gdd", inner="am"):
    """Flammenfeder: breite Klinge, darin eine kürzere leuchtende."""
    v = norm(v)
    blade(d, name + "o", a, vadd(a, vmul(v, L)), W, nrm, th, outer, j)
    blade(d, name + "i", vadd(a, vmul(v, -0.02)), vadd(a, vmul(v, L * 0.6)), W * 0.55, nrm, th * 1.8, inner, j)


def bein(d, sd, H, K, A, F, w, fd, toe_l=0.62):
    """Flamingobein: kurzer Schenkel, langer dünner Lauf, Schwimmfuss mit drei Zehen und Krallen."""
    ju, jl, jf = f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
    fw, fd = (1, 0, 0), norm(fd)
    d.beam(f"lt{sd}", vadd(H, vmul(norm(vsub(H, K)), 0.2)), vlerp(H, K, 0.7), w * 2.0, w * 2.5, "g", ju, up=fw)
    d.beam(f"lu{sd}", vlerp(H, K, 0.4), K, w * 1.45, w * 1.7, "g", ju, up=fw, extend=w * 0.5)
    d.beam(f"ls{sd}", K, A, w, w * 1.05, "g", jl, up=fw, extend=w * 0.4)
    d.box(f"lk{sd}", (w * 1.4,) * 3, A, "gd", jl)
    d.beam(f"lf{sd}", A, F, w * 0.92, w * 0.95, "gd", jl, up=fw, extend=w * 0.2)
    s = norm(cross((0, 0, 1), fd)) if abs(fd[2]) < 0.9 else (0, 1, 0)
    n = cross(fd, s)
    d.beam(f"lh{sd}", vadd(F, vmul(fd, -0.24)), vadd(F, vmul(fd, 0.22)), 0.44, 0.24, "gd", jf, up=n)
    for i in (-1, 0, 1):
        v = norm(vadd(fd, vmul(s, 0.5 * i)))
        e = vadd(F, vmul(v, toe_l))
        d.beam(f"lz{sd}{i + 1}", F, e, 0.2, 0.2, "gd", jf, up=n)
        d.spike(f"lc{sd}{i + 1}", 0.17, 0.36, e, vadd(v, vmul(n, -0.2)), "k", jf)


def eyes(d, k, W, e=1.2, z=0.36):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "b")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.065 * e, s * (y + 0.065 - 0.045 * e), z), "k")


def build():
    d = Dino("Flamopal", PAL, "Avian", 0.6)
    P = smooth([(-3.3, 0, 4.75), (-2.2, 0, 4.45), (-1.2, 0, 4.5), (-0.2, 0, 4.75), (0.75, 0, 5.15), (1.65, 0, 5.65), (2.1, 0, 6.5), (1.7, 0, 7.45), (1.1, 0, 8.25),
                (1.15, 0, 9.15), (1.85, 0, 9.65)], 16)
    S = serpent(d, P, prof((0, 0.34, 0.34), (0.14, 0.7, 0.68), (0.26, 1.3, 1.32), (0.37, 1.6, 1.75), (0.47, 0.88, 0.98), (0.58, 0.66, 0.72), (1, 0.52, 0.56)),
                body=(0.19, 0.44), tails=2, necks=4, ring=None, fin=None)
    for i, q in enumerate(S):
        if q["w"] > 1.0:                                         # runde Flanken
            d.add(f"rb{i}", "box", (q["L"] + 0.3, q["w"] * 1.18, q["h"] * 0.62), q["c"], cols(q["x"], q["y"], q["z"]), "g", q["j"])
    for i in (2, 4, 6, 8, 10, 12, 14):                                  # Drachenzacken am Nacken
        q = S[i]
        blade(d, f"zn{i}", q["at"](0.1, 0, q["h"] * 0.4), q["at"](-0.32, 0, q["h"] * 0.5 + 0.5), 0.56, q["y"], 0.13, "gd", q["j"])
    # Kopf: Schnauze knickt nach unten ab, Spitze schwarz
    k = dhead(d, vadd(P[-1], (0.05, 0, -0.18)), pitch(-4), 1.38, parent=S[-1]["j"], jaw_open=9, skull=(0.88, 0.8, 0.66), snout=(0.72, 0.5, 0.36), bridge=0.75, taper=0.92,
              nose=None, brow=8, eye=1.3, eye_z=0.55, upper=0, lower=0, cheek=False, top="gd", lip="b", under="b", jaw=(0.94, 0.17))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "su0", "su1", "su2", "su3"))
    eyes(d, k, 0.8, 1.25, 0.38)
    xe = k.a["xe"]
    R1, R2 = pitch(-34), pitch(-62)
    a = (xe - 0.08, 0, 0.19)
    b = vadd(a, mvec(R1, (0.44, 0, 0)))
    k.box("sa", (0.56, 0.47, 0.35), vadd(a, mvec(R1, (0.2, 0, 0))), "b", r=R1)
    k.box("sb", (0.4, 0.44, 0.34), vadd(b, mvec(R2, (0.1, 0, -0.02))), "k", r=R2)
    k.blade("sc", vadd(b, mvec(R2, (0.24, 0, 0))), vadd(b, mvec(R2, (0.62, 0, -0.1))), 0.34, (0, 1, 0), 0.4, "k")
    k.box("sj", (0.42, 0.42, 0.16), (xe + 0.02, 0, -0.22), "b", jaw=True, r=pitch(-34))
    for sd, s in SIDES:
        k.box(f"sn{sd}", (0.14, 0.05, 0.07), vadd(vadd(a, mvec(R1, (0.05, 0, 0.1))), (0, s * 0.24, 0)), "k", r=R1, lod=LOD_DETAIL)
        k.fang(f"sf{sd}", xe - 0.12, s * 0.22, 0.0, 0.2, 0.1, lod=LOD_CORE)
    for i, (y, z, L) in enumerate(((0, 0.5, 1.7), (0.6, 0.22, 1.4), (-0.6, 0.22, 1.4))):       # drei Flammenfedern
        flamme(d, f"hf{i}", k.p((-0.05 - 0.1 * abs(y), y * 0.5, 0.64)), k.dir((-1, y * 0.55, z)), k.dir((0.15, 1 if y == 0 else 0.9, 0 if y == 0 else -0.5 * y)), L, 0.56, 0.15, "Head")
    # Federflügel hoch gestellt: aussen rosa Schwungfedern mit Perlspitze, innen Opal-Deckfedern
    A = [(0.35, 0.6, 5.5), (-0.2, 1.45, 6.7), (0.1, 2.35, 7.85)]
    nr = norm((0.66, 0.6, 0.2))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    top = fit((-0.12, 0.35, 1.0))
    low = fit((-1.0, 0.45, -0.55))
    for sd, s in SIDES:
        M = [mirror(p, s) for p in A]
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M[0]), d.joint(jt, jw, M[2])
        d.beam(f"wa{sd}", M[0], M[1], 0.42, 0.42, "g", jw, extend=0.2)
        d.beam(f"wb{sd}", M[1], M[2], 0.34, 0.34, "g", jw, extend=0.2)
        d.box(f"wk{sd}", (0.46,) * 3, M[2], "gd", jt, rot=rot(roll(45), pitch(35)))
        for i in range(8):                                       # Feder: innen Opal, Mitte rosa, Spitze Perlweiss
            t = i / 7
            v = norm(vadd(vmul(top, 1 - t), vmul(low, t * 1.15)))
            p = A[2] if i < 4 else vlerp(A[2], A[0], (i - 3) * 0.215)
            j = jt if i < 4 else jw
            L = (3.6, 3.95, 3.95, 3.75, 3.6, 3.4, 3.1, 2.7)[i]
            q = vadd(p, vmul(nr, 0.035 * i))
            a, v_, n = mirror(q, s), mirror(v, s), mirror(nr, s)
            m = vadd(a, vmul(v_, L * 0.4))
            plate(d, f"wo{sd}{i}", a, m, 0.92, 0.13, n, ("gl", "bd")[i % 2], j)
            plate(d, f"wf{sd}{i}", vadd(m, vmul(v_, -0.02)), vadd(a, vmul(v_, L * 0.72)), 1.0, 0.1, n, "gd" if i % 2 else "g", j)
            blade(d, f"wt{sd}{i}", vadd(a, vmul(v_, L * 0.722)), vadd(a, vmul(v_, L)), 1.0, n, 0.1, "b", j)
    # Beine: Standbein lang unter dem Schwerpunkt, das andere angezogen
    bein(d, "L", (-0.05, 0.4, 4.4), (0.4, 0.38, 3.45), (-0.3, 0.22, 1.95), (0.05, 0.12, 0.14), 0.38, (1, 0, 0), 0.8)
    bein(d, "R", (0.0, -0.45, 4.45), (1.15, -0.55, 3.75), (0.2, -0.55, 2.75), (1.15, -0.5, 2.35), 0.34, (0.6, 0, -1), 0.52)
    # Schwanz: kurzer Büschel aus Flammenfedern
    e, v = P[0], norm(vsub(P[0], P[1]))
    for i, (y, z, L) in enumerate(((0, 0.55, 2.3), (0.6, 0.35, 1.85), (-0.6, 0.35, 1.85))):
        w = norm(vadd(v, (0, y, z)))
        flamme(d, f"sf{i}", vadd(e, vmul(w, -0.1)), w, (0, 1, 0) if y == 0 else norm((0.3, -0.9 * (1 if y > 0 else -1), 0.8)), L, 0.76, 0.15, S[0]["j"])
    return finish(d, never=("wf", "wo", "wt", "l", "sb", "wa", "wb", "hs", "hf", "sf"))

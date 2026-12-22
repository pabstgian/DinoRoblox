"""Totemurk – Hybrid Personax + Smokrill, Mythic. Lebender Totempfahl: aufrechter Rauchleib mit drei Drachenmasken übereinander.

Erkennungsmerkmal: drei gestapelte, bemalte Masken (Personax), jede mit eigener Schnauze und eigenem Horn. Zwei bemalte
Holzflügel stehen waagrecht ab, unten läuft der Leib als Rauchfahne aus (Smokrill).
Gelenke: Head/Jaw (oberste Maske), H1Head/H1Jaw (Mitte), H2Head/H2Jaw (unten), Neck, Wing/WingTip, Tail1..3 (Rauchfahne).
"""
from dragons._bausteine import *

PAL = palette(
    (0.52, 0.54, 0.66),            # g   Rauchgrau
    light=(0.80, 0.82, 0.92),      # gl  heller Rauch
    dark=(0.55, 0.26, 0.82),       # gd  Violett
    darker=(0.21, 0.19, 0.30),     # gdd Holzkohle
    belly=(0.14, 0.80, 0.76),      # b   Türkis
    belly_dark=(0.32, 0.14, 0.52), # bd  dunkles Violett
    mouth=(0.95, 0.42, 0.48),
    teeth=(1.0, 0.96, 0.86),       # w   Knochenweiss
    eye=(1.0, 0.86, 0.25),         # am  Glutaugen
)


def leib(d, Q, n, hip, chest, bevel=1.0, frole="g", **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), frole, q["j"])
    return S


def ebene(nr, u, w):
    """Flügelebene mit Normale nr (links). v(g) = Richtung: 0 Grad = u (hoch), 90 Grad = w (nach hinten), alles in der Ebene."""
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    u, w = fit(u), fit(w)
    w = norm(vsub(w, vmul(u, dot(u, w))))
    return lambda g: vadd(vmul(u, math.cos(math.radians(g))), vmul(w, math.sin(math.radians(g))))


def maske(d, pre, f, j, jj, sc, A, B, C, tilt, kind, parent):
    """Drachenmaske: Holzgesicht mit Schnauze, Augen, Bemalung. A Gesicht, B Rahmen und Braue, C Bemalung. f = Rahmen, X vorne."""
    d.joint(j, parent, f.p((-0.4 * sc, 0, 0)))
    d.joint(jj, j, f.p((0.15 * sc, 0, -0.42 * sc)))

    def b(n, size, at, role, r=IDENT, jn=j, lod=LOD_CORE):
        d.box(pre + n, vmul(size, sc), vmul(at, sc), role, jn, frame=f, rot=r, lod=lod)
    b("fa", (0.55, 2.0, 1.7), (0, 0, 0.12), A)
    b("fc", (0.95, 1.7, 1.5), (-0.55, 0, 0.1), "gdd")
    b("fb", (0.5, 1.45, 0.45), (-0.02, 0, -0.85), A)
    b("rb", (0.42, 2.3, 1.0), (-0.12, 0, 0.3), B)
    b("br", (0.7, 1.9, 0.26), (0.08, 0, 0.88), B)
    for sd, s in SIDES:
        r = roll(tilt * s)
        b(f"ea{sd}", (0.16, 0.66, 0.46), (0.25, 0.6 * s, 0.38), "gdd", r)
        b(f"eb{sd}", (0.2, 0.44, 0.28), (0.26, 0.6 * s, 0.37), "am", r)
        b(f"ec{sd}", (0.24, 0.15, 0.33), (0.27, 0.54 * s, 0.37), "k", r)
        b(f"ed{sd}", (0.34, 0.76, 0.18), (0.27, 0.6 * s, 0.66), C, r)
        for t in range(2):                                       # Wangenstreifen
            b(f"ef{sd}{t}", (0.12, 0.42, 0.13), (0.26, 0.74 * s, -0.12 - 0.24 * t), C, roll(-16 * s))
        b(f"no{sd}", (0.1, 0.13, 0.13), (1.42, 0.2 * s, 0.03), "k", lod=LOD_DETAIL)
        a = f.p(vmul((1.22, 0.3 * s, -0.3), sc))
        blade(d, f"{pre}za{sd}", a, vadd(a, f.dir((0.04 * sc, 0, -0.42 * sc))), 0.24 * sc, f.dir((0, 1, 0)), 0.14 * sc, "w", j)
    b("sn", (1.15, 0.86, 0.46), (0.82, 0, -0.1), A)
    b("st", (0.98, 0.3, 0.12), (0.76, 0, 0.17), C)
    b("sp", (0.24, 0.94, 0.3), (1.3, 0, 0.03), B)
    jr = pitch(-15 if kind != 1 else -24)
    o = (0.15, 0, -0.42)
    at = lambda q: vadd(o, mvec(jr, q))  # noqa: E731
    b("ja", (1.15, 0.78, 0.24), at((0.55, 0, -0.14)), A, jr, jj)
    b("jb", (0.95, 0.5, 0.08), at((0.52, 0, 0.0)), "p" if kind else "pd", jr, jj)
    b("jc", (0.3, 0.84, 0.3), at((1.0, 0, -0.16)), B, jr, jj)


def build():
    d = Dino("Totemurk", PAL, "Other", 0.6)
    Q = [(-5.0, 0, 2.9, 0.3, 0.3), (-5.2, 0, 1.7, 0.6, 0.6), (-4.0, 0, 0.75, 0.9, 0.85), (-2.2, 0, 0.75, 1.15, 1.1), (-0.8, 0, 1.6, 1.4, 1.35), (-0.45, 0, 3.0, 1.65, 1.6),
         (-0.55, 0, 5.4, 1.6, 1.6), (-0.35, 0, 7.6, 1.35, 1.35), (0.0, 0, 9.3, 1.15, 1.2)]
    S = leib(d, Q, 14, 4, 6, tails=3, necks=1, ring=None, fin="gl", fin_h=0.7, belly=None, bevel=1.35)
    jn = S[-1]["j"]
    F = lambda x, z, a: Frame((x, 0, z), pitch(a))  # noqa: E731
    maske(d, "m", F(0.7, 2.95, 3), "H2Head", "H2Jaw", 1.3, "gd", "gdd", "b", 17, 0, "Body")
    maske(d, "n", F(0.5, 5.8, 0), "H1Head", "H1Jaw", 1.22, "b", "bd", "w", -9, 1, "Body")
    f = F(0.75, 8.9, -5)
    maske(d, "h", f, "Head", "Jaw", 1.4, "w", "gd", "b", 14, 2, jn)
    # Hörner: jede Maske anders
    for sd, s in SIDES:
        horn(d, f"mh{sd}", (0.35, 1.4 * s, 3.35), (0.1, s, 0.1), 1.7, 0.46, 2, 42 * s, (1, 0, 0), "w", "b", "H2Head")
        P = smooth([f.p((-0.1, 0.75 * s, 1.15)), f.p((-0.25, 1.7 * s, 1.7)), f.p((-0.8, 2.25 * s, 2.7)), f.p((-1.5, 1.9 * s, 3.7))], 4)
        for i in range(4):                                       # grosse Schwingenhörner, geringelt
            w = 0.6 - 0.11 * i
            d.beam(f"hh{sd}{i}", P[i], P[i + 1], w, w, "w" if i % 2 == 0 else "b", "Head", extend=w * 0.45)
        d.spike(f"hi{sd}", 0.2, 0.55, P[4], norm(vsub(P[4], P[3])), "w", "Head")
    horn(d, "nh", (2.0, 0, 5.85), (0.45, 0, 1), 1.45, 0.42, 2, -20, (0, 1, 0), "w", "gd", "H1Head")
    # Holzflügel: waagrechter Balken, daran bemalte Bretter
    sp = norm((-0.5, 0.86, 0.1))
    dn = norm((-0.42, -0.02, -1.0))
    nr = norm(cross(sp, dn))
    nr = nr if nr[0] > 0 else vmul(nr, -1)
    A = (-0.45, 0.7, 7.35)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731,B023
        at = lambda a, b, q=0.0: M(vadd(A, vadd(vadd(vmul(sp, a), vmul(dn, b)), vmul(nr, q))))  # noqa: E731,B023
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(A)), d.joint(jt, jw, at(3.1, 0))
        d.beam(f"wa{sd}0", at(-0.3, 0), at(3.1, 0), 0.5, 0.62, "gd", jw, up=M(nr))
        d.beam(f"wa{sd}1", at(3.05, 0), at(6.1, 0), 0.5, 0.56, "gd", jt, up=M(nr))
        d.spike(f"wc{sd}", 0.46, 1.1, at(6.05, 0), M(sp), "w", jt)
        for i, L in enumerate((2.3, 2.75, 3.1, 3.25, 3.05, 2.5)):
            x, j, q = 0.62 + 1.0 * i, jw if i < 3 else jt, 0.03 * (i % 2)
            r = ("w", "b")[i % 2]
            plate(d, f"wb{sd}{i}", at(x, 0.1, q), at(x, L * 0.66, q), 1.0, 0.2, M(nr), r, j)
            plate(d, f"wd{sd}{i}", at(x, L * 0.34, q), at(x, L * 0.5, q), 1.02, 0.27, M(nr), "gd", j)
            blade(d, f"we{sd}{i}", at(x, L * 0.655, q), at(x, L, q), 1.0, M(nr), 0.2, "gdd" if i % 2 == 0 else "bd", j)
        for i, x in enumerate((1.6, 4.4)):                         # gemalte Augen auf dem Balken
            gem(d, f"wg{sd}{i}", at(x, 0, 0.08), M(sp), M(nr), 0.52, 0.62, "am", jw if i == 0 else jt)
    # Rauch: Schwaden am Fuss, geordnet nach hinten
    for i, (x, z, L) in enumerate(((0.35, 1.55, 2.3), (-1.2, 0.95, 2.1), (-2.9, 0.7, 1.7))):
        for sd, s in SIDES:
            a = (x, 0.5 * s, z)
            blade(d, f"ra{sd}{i}", a, vadd(a, vmul(norm((-1, 0.5 * s, -0.12 + 0.14 * i)), L)), 0.85, (0.35, 0.8 * s, 0.25), 0.3, "gl" if i % 2 == 0 else "g", "Body" if i < 2 else "Tail1")
    for i, (v, L) in enumerate((((0.75, 0, 0.75), 1.6), ((0.1, 0, 1), 1.5), ((-0.6, 0, 0.75), 1.1))):   # Schwanzspitze: Rauchzungen
        blade(d, f"rs{i}", vadd(Q[0][:3], (0, 0, -0.15)), vadd(Q[0][:3], vmul(norm(v), L)), 0.55, (0, 1, 0), 0.26 - 0.03 * i, "gl" if i != 1 else "g", S[0]["j"])
    return finish(d, never=("wa", "wb", "wd", "we", "sb", "hh", "hfa", "nfa", "mfa", "hsn", "nsn", "msn", "hrb", "nrb", "mrb", "ra"))

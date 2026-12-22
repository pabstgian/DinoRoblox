"""Obsilynx – Hybrid Obsidile + Frostlynx (Feuer + Eis), Epic, Grösse 6. Katzen-Krokodil, tief geduckt vor dem Sprung.

Erkennungsmerkmal: sehr lange Schnauze mit aussen stehender Zahnreihe und langem weissem Backenbart. Brust fast am Boden, Kruppe hoch,
Hinterbeine gefaltet, gefaltete Glasflügel liegen wie ein Umhang auf dem Rücken, Pinselohren aus Obsidian, Stummelschwanz mit Eisring.
Gelenke: Neck, EarL/R, Leg*/Front*, Wing/WingTip, Tail1.
"""
from dragons._bausteine import *

PAL = palette(
    (0.33, 0.34, 0.44),            # g   Rauchschwarz
    light=(0.50, 0.94, 1.0),       # gl  Eis
    dark=(0.20, 0.20, 0.29),       # gd  Obsidian
    darker=(0.11, 0.10, 0.17),     # gdd
    belly=(0.97, 0.98, 1.0),       # b   Weiss (Tupfen, Bart)
    belly_dark=(0.42, 0.44, 0.74), # bd  Obsidianglanz (Flügelglas)
    mouth=(0.98, 0.45, 0.55), mouth_dark=(0.55, 0.12, 0.25),
    eye=(0.78, 1.0, 0.28),         # am  Luchsgrün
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


def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")


def bein(d, sd, s, H, K, A, F, w, names, pre, fd, main="g", dark="gd", nail="w", claw=1.0):
    """Laufbein: Hüfte, Knie, Ferse, Ballen; fd = Richtung der Zehen."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    up, fd = (0, 0.05, 1), norm(fd)
    m = vlerp(H, K, 0.6)
    d.beam(f"{pre}th{sd}", vadd(H, vmul(norm(vsub(H, K)), w * 0.35)), m, w * 0.95, w * 1.6, main, ju, up=up, extend=w * 0.1)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.4), K, w * 0.76, w * 1.0, main, ju, up=up, extend=w * 0.3)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.56, w * 0.64, main, jl, up=up, extend=w * 0.3)
    d.beam(f"{pre}fe{sd}", A, F, w * 0.5, w * 0.5, dark, jf, up=up, extend=w * 0.26)
    b = vadd(F, vmul(fd, w * 0.6))
    d.beam(f"{pre}fo{sd}", vadd(F, vmul(fd, -w * 0.12)), b, w * 0.8, w * 0.34, dark, jf, up=up)
    for t in (-1, 1):
        d.spike(f"{pre}cl{sd}{t + 1}", w * 0.32 * claw, w * 0.75 * claw, vadd(b, (0, t * w * 0.24, 0)), vadd(fd, (0, t * 0.16, -0.12)), nail, jf)


def build():
    d = Dino("Obsilynx", PAL, "Sprawler", 1.2)
    Q = [(-4.6, 0, 3.75, 0.62, 0.62), (-3.7, 0, 3.45, 0.95, 0.95), (-2.4, 0, 3.15, 1.75, 1.75), (-0.7, 0, 2.35, 1.45, 1.35), (1.0, 0, 1.75, 1.85, 1.75),
         (2.0, 0, 2.35, 1.3, 1.35), (2.7, 0, 3.2, 1.1, 1.15)]
    S = leib(d, Q, 9, 2, 4, tails=1, necks=1, ring=None, fin=None)
    d.remove(lambda p: p.name in ("su0", "su1", "su2"))
    W = 1.0
    k = dhead(d, (2.75, 0, 2.95), pitch(-5), 1.5, parent=S[-1]["j"], jaw_open=13, skull=(0.9, W, 0.64), snout=(1.95, 0.6, 0.3), bridge=0.42, taper=0.82,
              nose="bump", brow=20, eye=1.2, upper=0, lower=0, fang=0, cheek=False, top="gd", lip="gd", under="b", jaw=(0.99, 0.2))
    d.remove(lambda p: p.name in ("hbrt", "hju"))
    eyes(d, k, W, 1.35, 0.38)
    x1, xe = k.a["x1"], k.a["xe"]
    for sd, s in SIDES:                                          # Zähne stehen aussen, oben und unten verzahnt
        for i in range(6):
            x = x1 + 0.12 + (xe - x1 - 0.22) * i / 5
            y = 0.33 if i < 3 else 0.29
            k.fang(f"zo{sd}{i}", x, s * y, 0.08, (0.3, 0.38, 0.3, 0.4, 0.32, 0.44)[i], 0.15, lod=LOD_CORE)
        for i in range(4):
            x = x1 + 0.3 + (xe - x1 - 0.3) * i / 4
            k.fang(f"zu{sd}{i}", x, s * 0.31, -0.08, 0.3 if i < 3 else 0.4, 0.14, down=False, jaw=True, lod=LOD_CORE)
        # Backenbart: lange weisse Klingen
        for i, (a, v, L) in enumerate((((0.05, 0.46, 0.34), (-0.95, 0.75, 0.25), 1.25), ((0.12, 0.48, 0.12), (-0.8, 0.8, -0.35), 1.45), ((0.2, 0.44, -0.08), (-0.5, 0.6, -0.95), 1.15))):
            a = mirror(a, s)
            k.blade(f"bb{sd}{i}", a, vadd(a, vmul(norm(mirror(v, s)), L)), 0.42, (0.75, 0.6 * s, 0.15), 0.13 + 0.02 * i, "b")
        # Pinselohren aus Obsidian
        j = d.joint(f"Ear{sd}", "Head", k.p((-0.12, s * 0.34, 0.58)))
        a, b = k.p((-0.1, s * 0.34, 0.55)), k.p((-0.32, s * 0.66, 1.45))
        n = k.dir((0.8, 0.45 * s, 0.3))
        blade(d, f"oa{sd}", a, b, 0.72, n, 0.3, "gdd", j)
        blade(d, f"ob{sd}", vadd(a, vmul(norm(n), 0.09)), vlerp(a, b, 0.72), 0.42, n, 0.26, "bd", j)
        for i, v in enumerate(((-0.35, 0.3, 1.0), (-0.7, 0.55, 0.75))):
            blade(d, f"op{sd}{i}", vlerp(a, b, 0.86), vadd(b, vmul(norm(k.dir(mirror(v, s))), 0.85)), 0.22, n, 0.16 + 0.03 * i, "gdd" if i else "b", j)
    # Beine: hinten gefaltet, vorne flach nach vorne gelegt
    HL, FL = ("LegUpper", "LegLower", "Foot"), ("FrontUpper", "FrontLower", "FrontFoot")
    for sd, s in SIDES:
        t = 0.25 * s
        bein(d, sd, s, (-2.3, 0.9, 2.9), (-0.95 + t, 1.4, 2.0), (-2.75 + t, 1.45, 0.85), (-2.1 + t, 1.5, 0.22), 1.25, HL, "l", (1, 0.05, 0), dark="gd", nail="gl", claw=1.1)
        bein(d, sd, s, (0.95, 0.95, 1.75), (0.35, 1.5, 0.9), (1.8 + t, 1.5, 0.42), (2.5 + t, 1.5, 0.2), 0.95, FL, "v", (1, 0.05, 0), dark="gd", nail="gl", claw=1.3)
        for i, (x, y, z, w, jj) in enumerate(((-2.05, 1.6, 2.7, 0.62, f"LegUpper{sd}"), (-1.35, 1.92, 2.2, 0.5, f"LegUpper{sd}"), (0.72, 1.68, 1.5, 0.56, f"FrontUpper{sd}"),
                                              (-0.3, 0.95, 2.35, 0.55, "Body"), (0.25, 1.05, 1.85, 0.42, "Body"), (1.75, 0.86, 2.35, 0.5, "Neck"), (-2.95, 1.0, 3.45, 0.55, "Body"))):
            d.box(f"tu{sd}{i}", (w, 0.24, w), (x, y * s, z), "b", jj, rot=pitch(20 + 25 * i), material="Neon")       # weisse Tupfen
    # Umhang aus gefalteten Glasflügeln
    Sh, H, R0 = (0.95, 0.75, 2.6), (1.25, 1.35, 3.95), (0.7, 0.12, 3.05)
    T = [(-4.1, 0.45, 5.6), (-4.2, 1.4, 4.75), (-3.6, 2.1, 3.8), (-2.4, 2.3, 2.95)]
    for sd, s in SIDES:
        m = lambda p: mirror(p, s)  # noqa: E731
        jw, jt = d.joint(f"Wing{sd}", "Body", m(Sh)), d.joint(f"WingTip{sd}", f"Wing{sd}", m(H))
        d.beam(f"wa{sd}", m(Sh), m(H), 0.5, 0.5, "g", jw, extend=0.35)
        d.box(f"wk{sd}", (0.5,) * 3, m(H), "gdd", jt, rot=rot(roll(45), pitch(35)))
        d.spike(f"wd{sd}", 0.34, 0.95, m(H), m((0.55, 0.2, 0.9)), "gl", jt)
        tri(d, f"wm{sd}", m(H), m(R0), m(T[0]), 0.12, "gd", jt)
        tri(d, f"wn{sd}", m(H), m(R0), m(Sh), 0.12, "gd", jw)
        for i in range(3):
            tri(d, f"wg{sd}{i}", m(H), m(T[i]), m(T[i + 1]), 0.12 + 0.02 * (i % 2), "bd" if i % 2 == 0 else "gd", jt)
            c = vlerp(T[i], T[i + 1], 0.5)
            tri(d, f"we{sd}{i}", m(T[i]), m(T[i + 1]), m(vadd(c, vmul(norm(vsub(c, H)), 0.75))), 0.18, "gl", jt)
        for i, p in enumerate(T):
            d.beam(f"wf{sd}{i}", m(H), m(vlerp(H, p, 1.02)), 0.22, 0.22, "gdd", jt)
    # Stummel mit Eisring
    q = S[0]
    R1 = cols(q["x"], q["y"], q["z"])
    for i in range(2):
        d.add(f"zr{i}", "box", (0.4 - 0.04 * i, 1.05, 1.05), q["at"](0.0, 0, 0), mmul(R1, roll(45 * i)), "gl", q["j"], LOD_CORE, "Neon")
    d.add("zs", "box", (0.4, 0.72, 0.72), q["at"](-q["L"] * 0.55, 0, 0), R1, "gdd", q["j"])
    return finish(d, neon_names=("we",), never=("w", "bb", "hbb", "hzo", "oa", "op", "hau", "hsk", "hsn", "hbw", "sb", "lth", "ltk", "lsh", "lfe", "vth", "vtk", "vsh", "vfe", "tu", "zr"))

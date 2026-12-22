"""Vitroglide – Hybrid Glassclaw + Blazeglide (Feuer), Rare, Grösse 4. Flacher Gleiter mit Buntglas-Gleithaut.

Erkennungsmerkmal: von der Hand bis zum Schwanz spannt sich eine Gleithaut aus leuchtenden Sechseck-Glasfeldern (Bernstein, Pink) in
dunkler Bleifassung. Alle vier Beine sind flach ausgestreckt, vorne lange Glasklauen (Glassclaw), am dünnen Schwanzfaden eine Glasraute.
Gelenke: Neck, Neck2, Wing/WingTip (Arm mit Haut, Hand), LegUpper/Foot, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.60, 0.13),             # g   Bernsteinorange
    light=(1.0, 0.42, 0.74),       # gl  Glas Pink
    dark=(0.62, 0.13, 0.45),       # gd  dunkles Pink (Rücken, Braue)
    darker=(0.34, 0.09, 0.32),     # gdd Bleifassung, Pflaume
    belly=(1.0, 0.90, 0.68),       # b   Creme
    belly_dark=(1.0, 0.74, 0.24),  # bd  Glas Bernstein
    mouth=(0.95, 0.36, 0.52),
    teeth=(1.0, 0.86, 0.96),       # w   Glasklaue
    eye=(1.0, 0.93, 0.40),         # am  leuchtendes Gelb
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


def hexa(d, name, c, x, nrm, f, th, role, j, mat=None):
    """Sechseck aus drei gedrehten Quadern: f = Schlüsselweite, x = Richtung einer flachen Seite."""
    x = norm(x)
    y = cross(nrm, x)
    for i in range(3):
        a = math.radians(60 * i)
        v = vadd(vmul(x, math.cos(a)), vmul(y, math.sin(a)))
        plate(d, f"{name}{i}", vadd(c, vmul(v, -f / 2)), vadd(c, vmul(v, f / 2)), f / 3 ** 0.5, th, nrm, role, j, mat=mat)


def build():
    d = Dino("Vitroglide", PAL, "Pterosaur", 0.65)
    f = Frame((0, 0, 3.0), pitch(-20))
    dih = math.tan(math.radians(22))

    def M(x, y, s, h=0.0):                                     # Punkt auf der Gleithaut (leichte V-Stellung)
        return f.p((x, y * s, 0.12 + y * dih + h))
    q = lambda x, z, w, h: f.p((x, 0, z)) + (w, h)  # noqa: E731
    Q = [q(-3.6, 0.1, 0.3, 0.26), q(-2.3, 0.0, 0.8, 0.6), q(-0.7, 0.0, 0.95, 0.66), q(0.9, 0.1, 1.2, 0.95), q(1.7, 0.85, 0.8, 0.78), q(1.95, 2.0, 0.64, 0.66), q(2.35, 2.9, 0.58, 0.6)]
    S = leib(d, Q, 11, 1, 4, tails=1, necks=2, ring=None, fin="gd", fin_h=0.4, fin_every=2, belly="b")
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.12)), pitch(4), 1.35, parent=S[-1]["j"], jaw_open=16, skull=(0.9, 0.8, 0.56), snout=(1.05, 0.5, 0.3), bridge=0.7,
              taper=0.7, nose="bump", brow=16, eye=1.2, upper=2, lower=1, fang=1.3, cheek=False, top="gd", lip="b", under="b")
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "su0", "su1", "su2", "su3") or p.name[:3] in ("sf0", "sf8", "sf1"))
    eyes(d, k, 0.8, 1.25, 0.33)
    for sd, s in SIDES:                                        # zwei flach anliegende Glassplitter
        k.blade(f"ho{sd}", (-0.05, s * 0.3, 0.6), (-1.75, s * 0.62, 0.78), 0.44, (0, 0.35 * s, 1), 0.16, "gl")
    # Gleithaut: dunkle Bleifassung, darauf Sechsecke
    A, B, C, D, E = (1.3, 0.4), (1.75, 3.9), (-0.3, 4.5), (-2.4, 3.6), (-3.5, 0.15)
    O = (-0.6, 0.3)
    poly = [A, B, C, D, E]

    def innen(x, y, m):
        for (x0, y0), (x1, y1) in zip(poly, poly[1:]):
            L = math.hypot(x1 - x0, y1 - y0)
            if ((x1 - x0) * (y - y0) - (y1 - y0) * (x - x0)) / L < m:
                return False
        return y > 0.75
    F, felder = 1.16, []
    for r in range(-3, 3):
        for c in range(6):
            x, y = 0.35 + 1.08 * r, 1.12 + 1.25 * c - (0.0 if r % 2 == 0 else 0.62)
            if innen(x, y, 0.42):
                felder.append((x, y, (c + (r % 2)) % 3))
    for sd, s in SIDES:
        jw, jt, jl, jf = (n + sd for n in ("Wing", "WingTip", "LegUpper", "Foot"))
        n = norm(cross(vsub(M(0, 1, s), M(0, 0, s)), f.dir((-s, 0, 0))))
        d.joint(jw, "Body", M(1.2, 0.4, s)), d.joint(jt, jw, M(1.65, 3.7, s))
        for i, (a, b) in enumerate(zip(poly, poly[1:])):
            tri(d, f"wm{sd}{i}", M(*O, s), M(*a, s), M(*b, s), 0.07, "gdd", jw)
        for i, (a, b) in enumerate(((B, C), (C, D), (D, E))):  # leuchtender Rand
            d.beam(f"wr{sd}{i}", M(*a, s), M(*b, s), 0.17, 0.17, "gl" if i != 1 else "am", jw, extend=0.08, up=n)
        for i, (x, y, c) in enumerate(felder):
            hexa(d, f"wx{sd}{i}", M(x, y, s), f.dir((0, s, dih)), n, F, 0.18, ("am", "gl", "bd")[c], jw, mat="Neon")
        # Vorderbein ist die Flügelkante
        P = [M(1.05, 0.35, s), M(1.35, 2.0, s, 0.05), M(1.75, 3.8, s, 0.03)]
        d.beam(f"wa{sd}", P[0], P[1], 0.5, 0.48, "g", jw, extend=0.15)
        d.beam(f"wb{sd}", P[1], P[2], 0.36, 0.36, "g", jw, extend=0.12)
        d.box(f"wh{sd}", (0.62, 0.56, 0.36), P[2], "gdd", jt, rot=mmul(f.r, yaw(35 * s)))
        for i, a in enumerate((8, 52)):
            v = f.dir((math.cos(math.radians(a)), s * math.sin(math.radians(a)), 0.1))
            b = vadd(P[2], vmul(v, 0.22))
            blade(d, f"wc{sd}{i}", b, vadd(b, vmul(v, 1.2)), 0.36, n, 0.17, "w", jt)
        # Hinterbein flach ausgestreckt
        H, K, L = M(-2.0, 0.35, s, 0.02), M(-1.75, 1.9, s, 0.06), M(-2.4, 3.4, s, 0.04)
        d.joint(jl, "Body", H), d.joint(jf, jl, L)
        d.beam(f"lt{sd}", H, K, 0.62, 0.5, "g", jl, extend=0.2)
        d.beam(f"ls{sd}", K, L, 0.38, 0.36, "g", jl, extend=0.15)
        d.box(f"lf{sd}", (0.56, 0.5, 0.32), L, "gdd", jf, rot=mmul(f.r, yaw(120 * s)))
        for i, a in enumerate((100, 140)):
            v = f.dir((math.cos(math.radians(a)), s * math.sin(math.radians(a)), 0.1))
            d.spike(f"lc{sd}{i}", 0.2, 0.5, vadd(L, vmul(v, 0.22)), v, "w", jf)
    # langer dünner Faden mit Glasraute
    T = smooth([Q[0][:3], (-4.9, 0, 4.5), (-6.3, 0, 5.6), (-7.6, 0, 5.4)], 4)
    d.joint("Tail2", "Tail1", T[0]), d.joint("Tail3", "Tail2", T[2])
    for i in range(4):
        d.beam(f"tf{i}", T[i], T[i + 1], 0.24 - 0.03 * i, 0.24 - 0.03 * i, "gd", "Tail2" if i < 2 else "Tail3", extend=0.08)
    v = (-1.0, 0, 0)
    nr = norm(cross(v, cross(v, (0.35, 1, 0.1))))
    c = vadd(T[4], vmul(v, 0.75))
    gem(d, "tg", c, v, nr, 1.75, 0.16, "gdd", "Tail3"), gem(d, "th", c, v, nr, 1.3, 0.24, "gl", "Tail3", mat="Neon")
    return finish(d, neon_names=("wrL", "wrR"), never=("hsk", "hsn", "hbr", "hbw", "hjw", "wm", "wx", "wa", "wb", "tg", "th", "sb"))

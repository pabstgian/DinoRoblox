"""Frostcerion – Hybrid Pyrocerion + Fenrimor (Feuer + Eis), Legendary, Grösse 8. Wolfs-Drache im weiten Sprung.

Erkennungsmerkmal: ein hohes Geweih aus blauem Feuer. Körper steigt schräg nach vorne auf, Vorderläufe weit gestreckt, Hinterläufe
stossen sich ab. Gepfeilte Federflügel in Weiss und Eisblau, dunkelblaue Maske, Nackenmähne, drei wehende blaue Flammenschwänze.
Gelenke: Antler, Neck, Neck2, Leg*/Front*, Wing/WingTip, Tail1, Tail2, TailL1, TailR1.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 1.0, 1.0),             # g   Silberweiss
    light=(0.56, 0.86, 1.0),       # gl  Eisblau
    dark=(0.17, 0.27, 0.72),       # gd  dunkelblaue Maske
    darker=(0.08, 0.12, 0.38),     # gdd Nacht
    belly=(0.76, 0.86, 1.0),       # b   Brustfell
    belly_dark=(0.12, 0.50, 1.0),  # bd  blaues Feuer
    mouth=(0.93, 0.42, 0.52),
    eye=(0.45, 0.98, 1.0),         # am  Flammenkern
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


def polar(nr):
    """Flügelebene der linken Seite mit Normale nr: f(o, Winkel, r), Winkel 0 = oben, 90 = nach aussen/hinten, 180 = unten."""
    nr = norm(nr)
    e1 = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
    e2 = cross(e1, nr)

    def f(o, a, r, up=0.0):
        a = math.radians(a)
        return vadd(vadd(o, vmul(nr, up)), vadd(vmul(e1, r * math.cos(a)), vmul(e2, r * math.sin(a))))
    return f, nr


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


def feuer(d, name, p, v, L, w, j, nrm=(0, 1, 0)):
    """Flamme: blaue Klinge und heller Kern über Kreuz."""
    v = norm(v)
    n1 = norm(vsub(nrm, vmul(v, dot(nrm, v))))
    blade(d, name + "a", p, vadd(p, vmul(v, L)), w, n1, w * 0.3, "bd", j)
    blade(d, name + "b", p, vadd(p, vmul(v, L * 0.8)), w * 0.62, cross(v, n1), w * 0.36, "am", j)


def build():
    d = Dino("Frostcerion", PAL, "Sauropod", 0.66)
    Q = [(-4.5, 0, 4.5, 0.6, 0.6), (-3.3, 0, 4.1, 0.95, 1.0), (-1.9, 0, 4.5, 1.4, 1.6), (-0.2, 0, 5.4, 1.12, 1.15), (1.6, 0, 6.4, 1.65, 1.9),
         (2.7, 0, 7.6, 1.1, 1.25), (3.1, 0, 8.7, 0.92, 1.02), (3.6, 0, 9.3, 0.84, 0.92)]
    S = leib(d, Q, 11, 2, 4, tails=1, necks=2, ring=None, fin=None)
    d.remove(lambda p: p.name in ("su0", "su1"))
    W = 0.9
    k = dhead(d, (3.7, 0, 9.05), pitch(-6), 1.55, parent=S[-1]["j"], jaw_open=18, skull=(0.95, W, 0.64), snout=(1.05, 0.52, 0.33), bridge=0.6, taper=0.74,
              nose="bump", brow=20, eye=1.15, upper=2, lower=1, fang=1.5, cheek=False, top="gd", lip="gd", under="b")
    d.remove(lambda p: p.name in ("hju", "hroof"))
    k.box("mk", (0.72, W + 0.07, 0.4), (0.28, 0, 0.42), "gd")                                  # Maske
    eyes(d, k, W + 0.07, 1.25, 0.36)
    for sd, s in SIDES:                                          # Wolfsohren, Backenfell
        k.blade(f"oh{sd}", (-0.2, s * 0.36, 0.5), (-0.75, s * 0.72, 1.0), 0.42, (0.7, 0.5 * s, 0.4), 0.16, "gd")
        k.blade(f"wb{sd}", (0.0, s * 0.46, 0.2), (-0.85, s * 0.72, -0.12), 0.46, (0.1, s, 0.2), 0.13, "gl")
    # Geweih aus blauem Feuer
    d.joint("Antler", "Head", k.p((-0.05, 0, 0.62)))
    for sd, s in SIDES:
        P = [k.p(p) for p in ((-0.05, s * 0.2, 0.58), (-0.25, s * 0.62, 1.25), (-0.4, s * 1.2, 1.85), (-0.35, s * 1.45, 2.6))]
        for i in range(3):
            d.beam(f"ga{sd}{i}", P[i], P[i + 1], 0.34 - 0.05 * i, 0.34 - 0.05 * i, "bd", "Antler", extend=0.18)
        feuer(d, f"gt{sd}", P[3], k.dir((-0.1, 0.1 * s, 1)), 1.7, 0.75, "Antler", k.dir((1, 0, 0)))
        for i, (t, v, L) in enumerate(((0.55, (0.55, -0.12 * s, 1), 0.75), (1.3, (0.1, -0.15 * s, 1), 1.05))):
            a = vlerp(P[int(t)], P[int(t) + 1], t % 1)
            b = vadd(a, vmul(norm(k.dir(v)), L))
            d.beam(f"gz{sd}{i}", a, b, 0.24, 0.24, "bd", "Antler", extend=0.12)
            feuer(d, f"gf{sd}{i}", b, k.dir((v[0] * 0.4, v[1] * 0.5, 1)), 1.25, 0.62, "Antler", k.dir((1, 0, 0)))
    # Brustfell und Nackenmähne in geordneten Lagen
    for i, q in enumerate(S):
        if i >= 6:
            v = vadd(vmul(q["z"], -0.3), vmul(q["x"], -1.0))
            p = q["at"](0.35 * q["L"], 0, -q["h"] * 0.42)
            blade(d, f"bf{i}", p, vadd(p, vmul(norm(v), 1.35 if i < 9 else 1.05)), q["w"] * 0.98, vadd(vmul(q["z"], -1), vmul(q["x"], 0.3)), 0.2, "gl" if i % 2 else "b", q["j"])
        if i >= 5:
            p = q["at"](0.3 * q["L"], 0, q["h"] * 0.36)
            blade(d, f"nf{i}", p, vadd(p, vadd(vmul(q["z"], 1.25), vmul(q["x"], -0.9))), 0.9, (0, 1, 0), 0.3 + 0.04 * (i % 2), "gd" if i % 2 else "gl", q["j"])
    # Läufe: vorne gestreckt, hinten abstossend
    HL, FL = ("LegUpper", "LegLower", "Foot"), ("FrontUpper", "FrontLower", "FrontFoot")
    kw = dict(dark="gd", nail="am", claw=1.15)
    bein(d, "L", 1, (-2.0, 0.65, 4.3), (-2.1, 0.95, 3.0), (-3.8, 0.95, 2.2), (-4.3, 0.95, 1.0), 1.0, HL, "l", (-0.25, 0, -1), **kw)
    bein(d, "R", -1, (-2.0, 0.65, 4.3), (-1.7, 0.95, 2.9), (-3.2, 0.95, 1.7), (-3.35, 0.95, 0.4), 1.0, HL, "l", (0.35, 0, -1), **kw)
    bein(d, "L", 1, (1.5, 0.75, 5.9), (2.8, 1.0, 5.6), (4.2, 1.0, 6.2), (5.0, 1.0, 6.3), 0.86, FL, "v", (1, 0, -0.15), **kw)
    bein(d, "R", -1, (1.5, 0.75, 5.9), (2.6, 1.0, 5.0), (4.0, 1.0, 4.98), (4.8, 1.0, 4.75), 0.86, FL, "v", (1, 0, -0.3), **kw)
    # gepfeilte Federflügel
    f, nr = polar((0.62, 0.68, 0.2))
    Sh, E, H = (1.2, 0.8, 7.0), (0.1, 2.1, 8.1), (-0.3, 3.5, 9.3)
    G = ((48, H, 5.6), (62, H, 5.5), (76, H, 5.0), (90, vlerp(H, E, 0.25), 4.5), (103, vlerp(H, E, 0.6), 4.0), (118, vlerp(E, Sh, 0.15), 3.6))
    for sd, s in SIDES:
        jw, jt = d.joint(f"Wing{sd}", "Body", mirror(Sh, s)), d.joint(f"WingTip{sd}", f"Wing{sd}", mirror(H, s))
        nm = mirror(nr, s)
        d.beam(f"wa{sd}", mirror(Sh, s), mirror(E, s), 0.54, 0.54, "g", jw, extend=0.3)
        d.beam(f"wb{sd}", mirror(E, s), mirror(H, s), 0.44, 0.44, "g", jw, extend=0.3)
        blade(d, f"wc{sd}", mirror(H, s), mirror(f(H, 34, 2.4), s), 0.8, nm, 0.3, "gd", jt)
        for i, (a, o, L) in enumerate(G):
            j, z = jt if i < 3 else jw, 0.045 * i
            p, q, m, t = (mirror(f(o, a, r, z), s) for r in (0.0, L * 0.45, L * 0.72, L))
            plate(d, f"wi{sd}{i}", p, vlerp(p, q, 1.02), 1.1, 0.15, nm, "g", j)
            plate(d, f"wm{sd}{i}", q, vlerp(q, m, 1.02), 1.1, 0.17, nm, "gl", j)
            blade(d, f"wt{sd}{i}", m, t, 1.1, nm, 0.15, "bd", j)
    # drei Flammenschwänze
    e = Q[0][:3]
    d.joint("Tail2", "Tail1", e), d.joint("TailL1", "Tail1", e), d.joint("TailR1", "Tail1", e)
    for q, y, j, zz in (("m", 0.0, "Tail2", 0.9), ("l", 1.0, "TailL1", 0.0), ("r", -1.0, "TailR1", 0.0)):
        B = smooth([vadd(e, p) for p in ((0.3, 0.12 * y, 0), (-1.0, 0.7 * y, 0.35 + 0.6 * zz), (-2.4, 1.3 * y, -0.15 + 0.9 * zz), (-3.7, 1.8 * y, 0.6 + 1.2 * zz),
                                         (-4.6, 2.3 * y, 1.8 + zz))], 5)
        nm = norm((0.15, 1, 0.4 * y))
        for i in range(4):
            v = vsub(B[i + 1], B[i])
            plate(d, f"z{q}{i}", B[i], vadd(B[i + 1], vmul(v, 0.08)), (0.6, 0.8, 0.75, 0.62)[i], 0.3 + 0.03 * (i % 2), nm, "bd", j)
            if i in (0, 2):                                            # Flammenzungen am oberen Rand
                up = norm(cross(v, nm))
                up = up if up[2] > 0 else vmul(up, -1)
                a = vadd(B[i + 1], vmul(v, -0.4))
                blade(d, f"y{q}{i}", a, vadd(B[i + 1], vadd(vmul(norm(v), -0.95), vmul(up, 1.25))), 1.0, nm, 0.24, "am" if i == 2 else "gl", j)
        blade(d, f"x{q}", B[4], vadd(B[4], vmul(norm(vsub(B[5], B[4])), 1.7)), 0.85, nm, 0.28, "am", j)
    glow(d, (), ("zm", "zl", "zr", "ym", "yl", "yr", "xm", "xl", "xr", "ga", "gz", "gf", "gt"))
    for p in d.parts:                                            # heller Flammenkern fällt in der vereinfachten Ansicht weg
        if p.name[:2] in ("gf", "gt") and p.name[-2] == "b":
            p.lod = LOD_DETAIL
    return finish(d, never=("wa", "wb", "wi", "wm", "wt", "g", "zm", "zl", "zr", "x", "hau", "hsk", "hsn", "hbw", "sb", "lth", "ltk", "lsh", "lfe", "vth", "vtk", "vsh", "vfe", "lfo", "vfo"))

"""Polarch – Hybrid Glaciakhan + Hoarfang, Secret. Eisbär-Kaiser auf vier mächtigen Pranken, Brust hoch, Kopf breit und gesenkt.

Erkennungsmerkmal: ein königsblauer Kaisermantel mit dickem weissem Pelz und Goldschliessen. Dazu eine hohe Eiskrone aus neun Zacken,
schwere Flügel mit Pelzrand und Eishaut, der Schwanz ist ein goldenes Eiszepter.
Gelenke: Neck, Neck2, Crown, Cape, Wing/WingTip, Leg*/Front*, Tail1..4, Scepter.
"""
from dragons._bausteine import *

PAL = palette(
    (0.80, 0.89, 1.0),             # g   Schneeweiss
    light=(0.56, 0.86, 1.0),       # gl  Eis
    dark=(0.16, 0.42, 0.92),       # gd  Polarblau (Mantel)
    darker=(0.07, 0.18, 0.52),     # gdd tiefes Polarblau
    belly=(1.0, 1.0, 1.0),         # b   Pelz
    belly_dark=(1.0, 0.76, 0.20),  # bd  Gold
    mouth=(0.86, 0.42, 0.62),
    eye=(0.30, 0.95, 1.0),         # am  Leuchteis
)


def leib(d, Q, n, hip, chest, bevel=1.0, round_role="g", **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), round_role, q["j"])
    return S

def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13, shine=False):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")
        if shine:
            k.box(f"ax{sd}", (0.07 * e, 0.06 * e, 0.07 * e), (x + 0.08 - pw / 2 * e, s * (y + 0.085 - 0.03 * e), z + 0.05 * e), "w", lod=LOD_DETAIL)

def polar(nr):
    """Flügelebene der linken Seite mit Normale nr: f(o, Winkel, r), Winkel 0 = oben, 90 = nach aussen/hinten, 180 = unten."""
    nr = norm(nr)
    e1 = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
    e2 = cross(e1, nr)

    def f(o, a, r, up=0.0):
        a = math.radians(a)
        return vadd(vadd(o, vmul(nr, up)), vadd(vmul(e1, r * math.cos(a)), vmul(e2, r * math.sin(a))))
    return f, nr

def ferse(d):
    """Ferse minimal schmaler: kein Flackern gegen den Lauf."""
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)


def build():
    d = Dino("Polarch", PAL, "Ceratopsian", 0.5)
    Q = [(-7.4, 0, 4.7, 0.5, 0.5), (-6.7, 0, 3.3, 0.62, 0.62), (-5.4, 0, 2.95, 0.85, 0.85), (-4.0, 0, 3.5, 1.35, 1.4), (-2.6, 0, 4.2, 2.7, 2.7), (-0.8, 0, 4.4, 2.6, 2.6), (1.1, 0, 5.2, 3.2, 3.2),
         (2.8, 0, 6.0, 2.2, 2.3), (3.8, 0, 5.9, 1.7, 1.75), (4.5, 0, 5.55, 1.5, 1.55)]
    S = leib(d, Q, 13, 4, 7, bevel=1.5, tails=4, necks=2, ring=None, fin=None, belly=None)
    # Kopf: breiter Bärenschädel, kräftige kurze Schnauze
    k = dhead(d, (4.6, 0, 5.05), pitch(-9), 2.05, parent=S[-1]["j"], jaw_open=14, skull=(1.0, 1.12, 0.74), snout=(0.92, 0.66, 0.42), bridge=0.66, taper=0.84,
              nose="bump", brow=18, eye=1.15, upper=3, lower=1, fang=1.5, cheek=False, top="gd", lip="gd", under="b", jaw=(0.95, 0.24))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "hsktop"))
    eyes(d, k, 1.12, 1.3, 0.38, "gdd")
    for sd, s in SIDES:                                          # Backenbart 
        k.blade(f"bb{sd}", (0.05, s * 0.5, 0.18), (-0.62, s * 0.98, -0.3), 0.72, (0.55, 0.65 * s, 0.1), 0.2, "b")
    # Eiskrone: Goldreif, neun hohe Zacken im Bogen
    d.joint("Crown", "Head", k.p((-0.05, 0, 0.74)))
    k.box("kr", (0.86, 1.18, 0.2), (-0.02, 0, 0.8), "bd")
    gem(d, "ks", k.p((0.44, 0, 0.84)), k.dir((0, 0, 1)), k.dir((1, 0, 0.1)), 0.62, 0.2, "am", "Crown")
    for i in range(9):
        q = (i - 4) / 4
        a = math.radians(90 * q)
        x, y = -0.38 + 0.72 * math.cos(a), 0.52 * math.sin(a)
        L = 1.95 - 1.0 * abs(q) ** 1.1
        k.blade(f"kz{i}", (x, y, 0.82), (x - 0.28, y * 1.75, 0.9 + L), 0.42, (math.cos(a), math.sin(a), 0.12), 0.16, "am" if i % 2 == 0 else "gl")
    for p in d.parts:
        if p.name[:3] in ("hkr", "hkz", "pr"):
            p.joint = "Crown"
    # Kaisermantel: blaue Bahnen über Rücken und Flanken, unten breiter Pelzrand
    d.joint("Cape", "Body", (0.6, 0, 6.6))
    top = smooth([(2.1, 0, 7.35), (0.9, 0, 7.1), (-0.8, 0, 6.05), (-2.6, 0, 5.8), (-4.1, 0, 4.9)], 4)
    ty, by, bz = (1.2, 1.4, 1.3, 1.25, 1.0), (2.3, 2.5, 2.4, 2.3, 1.75), (4.5, 3.7, 3.35, 3.2, 3.5)
    for i in range(4):
        a, b = top[i], top[i + 1]
        w = 0.03 * (i % 2)
        plate(d, f"ca{i}", a, vlerp(a, b, 1.06), ty[i] + ty[i + 1] + 0.2, 0.3 + w, norm(cross(vsub(b, a), (0, -1, 0))), "gd", "Cape")
        for sd, s in SIDES:
            p, q = (vadd(t, (0, s * y, -0.02)) for t, y in ((a, ty[i]), (b, ty[i + 1])))
            u, v = ((t[0] - 0.15, s * y, z) for t, y, z in ((a, by[i], bz[i]), (b, by[i + 1], bz[i + 1])))
            m0, m1 = vlerp(p, u, 0.5), vlerp(q, v, 0.5)
            n = norm(cross(vsub(vlerp(q, v, 0.5), m0), vsub(vlerp(u, v, 0.5), vlerp(p, q, 0.5))))
            n = n if n[1] * s > 0 else vmul(n, -1)
            h = 0.5 * (vlen(vsub(u, p)) + vlen(vsub(v, q)))
            x = vmul(norm(vsub(m1, m0)), 0.1)
            plate(d, f"cb{sd}{i}", vsub(m0, x), vadd(m1, x), h, 0.24 + w, n, "gd", "Cape")
            d.beam(f"cd{sd}{i}", u, v, 0.6, 0.66 + w, "b", "Cape", extend=0.18)                      # Pelzrand
            o = vmul(n, 0.1)
            d.beam(f"cy{sd}{i}", vadd(vlerp(u, p, 0.2), o), vadd(vlerp(v, q, 0.2), o), 0.3, 0.26 + w, "bd", "Cape", extend=0.1)      # Goldborte
            gem(d, f"ce{sd}{i}", vadd(vlerp(m0, m1, 0.5), vmul(n, 0.14)), vsub(vlerp(p, q, 0.5), vlerp(u, v, 0.5)), n, 0.95, 0.24, "bd", "Cape")
    e = top[-1]
    d.beam("cf", vadd(e, (-0.05, -1.05, 0)), vadd(e, (-0.05, 1.05, 0)), 0.6, 0.66, "b", "Cape", up=(-0.6, 0, 1), extend=0.1)
    for sd, s in SIDES:
        d.beam(f"cg{sd}", vadd(e, (-0.05, 1.0 * s, 0)), (e[0] - 0.15, by[4] * s, bz[4]), 0.6, 0.62, "b", "Cape", up=(-1, 0, 0.3), extend=0.1)
    # Pelzkragen: Kranz dicker Zotteln um den Halsansatz
    q = next(q for q in S if q["j"] == "Neck")
    x = norm(vadd(q["x"], (0, 0, 0.1)))
    z = norm(vsub((0, 0, 1), vmul(x, x[2])))
    pr = lambda a, r, t: vadd(q["c"], vadd(vmul(x, t), vadd((0, r * math.cos(a), 0), vmul(z, r * 1.06 * math.sin(a)))))  # noqa: E731
    for i in range(10):
        a, b = (math.radians(36 * (i + e) - 18) for e in (0, 1))
        d.beam(f"pr{i}", pr(a, 1.3, 0.05), pr(b, 1.3, 0.05), 0.95, 0.85 + 0.03 * (i % 2), "b", "Neck", up=vsub(pr((a + b) / 2, 1, 0), q["c"]), extend=0.12)
    for i in range(10):                                          # zweiter, weiterer Pelzring über dem Mantelrand
        a, b = (math.radians(36 * (i + e)) for e in (0, 1))
        d.beam(f"ps{i}", pr(a, 1.62, -0.75), pr(b, 1.62, -0.75), 1.0, 0.8 + 0.03 * (i % 2), "b", "Neck", up=vsub(pr((a + b) / 2, 1, 0), q["c"]), extend=0.12)
    # Goldschliesse auf der Brust
    g = pr(math.radians(-90), 1.62, 0.42)
    gn = norm(vadd(x, vmul(z, -0.8)))
    for sd, s in SIDES:
        d.beam(f"kt{sd}", vadd(g, (0, 0.1 * s, 0)), pr(math.radians(-90 + 50 * s), 1.66, 0.42), 0.34, 0.34, "bd", "Neck", extend=0.05)
    gem(d, "kg", vadd(g, vmul(gn, 0.1)), z, gn, 1.5, 0.36, "bd", "Neck")
    gem(d, "kh", vadd(g, vmul(gn, 0.18)), z, gn, 0.95, 0.36, "am", "Neck")
    # schwere Flügel: Arm mit Pelz, Eishaut mit vier Fingern
    f, nr = polar((0.7, 0.58, 0.2))
    Sh, E, W = (0.5, 1.3, 6.8), (-0.5, 2.8, 8.2), (0.0, 3.8, 9.7)
    AN, LN = (28, 60, 94, 128), (5.0, 5.9, 5.6, 4.6)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        n = M(nr)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(vadd(Sh, (0.15, -0.5, -0.4))), M(E), 0.8, 0.8, "g", jw, extend=0.25)
        d.beam(f"wb{sd}", M(E), M(W), 0.66, 0.66, "g", jw, extend=0.25)
        d.box(f"wk{sd}", (0.78,) * 3, M(W), "bd", jt, rot=rot(roll(45), pitch(35)))
        d.spike(f"wc{sd}", 0.4, 1.2, M(vadd(W, (0.1, 0, 0.35))), M((0.5, 0.1, 1)), "bd", jt)
        T = [f(W, a, L) for a, L in zip(AN, LN)] + [f(Sh, 122, 3.2)]
        for i in range(4):
            d.beam(f"wf{sd}{i}", M(W), M(T[i]), 0.3, 0.3, "gd", jt, up=n, extend=0.05)
            hub, jn = (W, jt) if i < 3 else (E, jw)
            a, b = T[i], T[i + 1]
            tri(d, f"wm{sd}{i}", M(hub), M(a), M(b), 0.12, "gl", jn)
            x = vmul(norm(vsub(b, a)), 0.12)
            plate(d, f"wr{sd}{i}", M(vsub(a, x)), M(vadd(b, x)), 0.62, 0.4 + 0.03 * (i % 2), n, "b", jn)      # Pelzrand
        tri(d, f"wo{sd}", M(W), M(T[3]), M(E), 0.12, "gl", jw)
        tri(d, f"wq{sd}", M(E), M(T[4]), M(Sh), 0.12, "gl", jw)
        for i, (p, L) in enumerate(((vlerp(Sh, E, 0.55), 1.5), (vlerp(E, W, 0.1), 1.6), (vlerp(E, W, 0.65), 1.5))):   # Pelz am Flügelarm
            blade(d, f"wp{sd}{i}", M(f(p, 90, -0.35, 0.05 * i)), M(f(p, 112, L, 0.05 * i)), 1.55, n, 0.9 - 0.04 * i, "b", jw)
        # Pranken
        drake_leg(d, sd, s, (-2.7, 1.05, 3.9), (-2.7, 1.3, 2.2), (-2.75, 1.45, 0.28), 1.8, dark="b", nail="gdd", claw=0.32, foot=1.05, toes=2)
        drake_leg(d, sd, s, (1.15, 1.35, 4.5), (1.2, 1.55, 2.4), (1.35, 1.7, 0.29), 1.95, ("FrontUpper", "FrontLower", "FrontFoot"), dark="b", nail="gdd", claw=0.32, pre="v", front=True, foot=1.05)
        d.box(f"vr{sd}", (1.5, 1.5, 0.4), M((1.24, 1.67, 1.35)), "bd", f"FrontLower{sd}")
    ferse(d)
    # Eiszepter
    e, v = Q[0][:3], norm(vsub(Q[0][:3], Q[1][:3]))
    d.joint("Scepter", "Tail4", e)
    d.beam("za", vadd(e, vmul(v, -0.1)), vadd(e, vmul(v, 1.3)), 0.36, 0.36, "bd", "Scepter")
    d.add("zb", "box", (0.72, 0.72, 0.3), e, rot_to_dir(v), "bd", "Scepter")
    d.add("zc", "box", (0.98, 0.98, 0.28), vadd(e, vmul(v, 1.3)), rot_to_dir(v), "bd", "Scepter")
    c = vadd(e, vmul(v, 2.15))
    d.add("zd", "box", (0.86, 0.86, 1.5), c, rot_to_dir(v), "am", "Scepter")
    d.add("ze", "box", (0.84, 0.84, 1.46), c, mmul(rot_to_dir(v), yaw(45)), "gl", "Scepter")
    d.add("zf", "pyramid", (0.86, 0.86, 1.0), vadd(c, vmul(v, 1.2)), rot_to_dir(v), "am", "Scepter")
    for i in range(3):
        o = mvec(mmul(rot_to_dir(v), yaw(120 * i)), (1, 0, 0))
        a = vadd(e, vadd(vmul(v, 1.35), vmul(o, 0.35)))
        blade(d, f"zg{i}", a, vadd(a, vadd(vmul(o, 0.55), vmul(v, 1.35))), 0.42, norm(vsub(o, vmul(v, 0.3))), 0.18, "bd", "Scepter")
    return finish(d, keep=155, never=("wa", "wb", "wf", "wm", "wr", "wo", "wq", "hjw", "hjb", "zb", "zc", "ca", "cb", "cc", "cd", "ps", "hau", "hav", "haw", "hbw", "hsk", "hsn", "hkr", "hkz", "pr", "sb", "lth", "ltk", "lsh", "lfe", "vth", "vtk", "vsh", "zd", "zf", "za"))

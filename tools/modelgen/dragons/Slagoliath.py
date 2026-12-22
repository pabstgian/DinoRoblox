"""Slagoliath – Hybrid Moltenarch + Slagback, Mythic. Koloss in Gorilla-Haltung: riesige Lavaarme auf die Fäuste gestützt.

Erkennungsmerkmal: zwei gewaltige Arme aus glühender Lava unter Schlackeplatten, die Fäuste grösser als der Kopf. Kurze Hinterbeine,
flache Hornplatte über den Augen, zwei kleine zerklüftete Basaltflügel hoch am Rücken, kurzer Lavastumpf als Schwanz.
Gelenke: Neck, Neck2, FrontUpper/FrontLower/FrontFoot (Arme), Leg*, Wing/WingTip, Tail1, Tail2.
"""
from dragons._bausteine import *

PAL = palette(
    (0.50, 0.48, 0.56),            # g   Dunkelgrau
    light=(0.68, 0.66, 0.74),      # gl  helle Schlacke
    dark=(0.34, 0.32, 0.40),       # gd  Schlacke dunkel
    darker=(0.16, 0.14, 0.19),     # gdd Basalt
    belly=(1.0, 0.45, 0.06),       # b   Lava orange
    belly_dark=(0.88, 0.20, 0.05), # bd  Lava rot
    mouth=(1.0, 0.58, 0.16),
    mouth_dark=(0.62, 0.14, 0.06),
    eye=(1.0, 0.80, 0.20),         # am  Glut gelb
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
    d = Dino("Slagoliath", PAL, "Ceratopsian", 0.8)
    Q = [(-4.3, 0, 2.5, 0.8, 0.8), (-3.3, 0, 2.35, 1.2, 1.2), (-2.2, 0, 2.95, 1.7, 1.8), (-0.8, 0, 4.1, 1.9, 2.0), (0.7, 0, 5.5, 2.9, 2.7), (2.2, 0, 6.2, 1.8, 1.8), (3.2, 0, 6.15, 1.35, 1.4), (4.0, 0, 5.9, 1.25, 1.3)]
    S = leib(d, Q, 10, 2, 5, tails=2, necks=2, ring=None, fin=None, belly="b")
    for p in d.parts:                                            # glühender Bauch breiter
        if p.name[:2] == "su":
            p.size = (p.size[0] * 0.8, p.size[1] * 0.95, p.size[2] + 0.22)
    # Schlackeplatten auf dem Rücken, dazwischen Glut
    for i in range(1, 9):
        q = S[i]
        w = q["w"]
        d.add(f"gl{i}", "box", (q["L"] * 0.34, w * 0.92, 0.3), q["at"](-q["L"] * 0.42, 0, q["h"] * 0.52), cols(q["x"], q["y"], q["z"]), "b", q["j"])
        if i % 2 == 0:
            R0 = mmul(cols(q["x"], q["y"], q["z"]), pitch(-13))
            d.add(f"sp{i}", "box", (q["L"] * 1.25, w * 1.02, 0.5), q["at"](0.05, 0, q["h"] * 0.56 + 0.1), R0, "gdd", q["j"])
            blade(d, f"sz{i}", q["at"](0.05, 0, q["h"] * 0.6 + 0.2), q["at"](-0.75, 0, q["h"] * 0.6 + 1.05), 0.95, q["y"], 0.4, "gdd", q["j"])
    # Lavastumpf
    e, v = Q[0][:3], norm(vsub(Q[0][:3], Q[1][:3]))
    d.beam("ts0", vsub(e, vmul(v, 0.1)), vadd(e, vmul(v, 0.55)), 0.95, 0.95, "gdd", "Tail2")
    d.beam("ts1", vadd(e, vmul(v, 0.4)), vadd(e, vmul(v, 0.95)), 0.7, 0.7, "b", "Tail2")
    for i, (y, z) in enumerate(((0.45, 0.35), (-0.45, 0.35), (0, -0.5))):
        blade(d, f"tt{i}", vadd(e, vadd(vmul(v, 0.35), (0, y * 0.7, z * 0.7))), vadd(e, vadd(vmul(v, 1.55), (0, y * 1.5, z * 1.6))), 0.55, norm((0, y, z)), 0.24, "gdd" if i < 2 else "gd", "Tail2")
    # Kopf mit flacher Hornplatte
    k = dhead(d, (4.05, 0, 5.55), pitch(-5), 1.85, parent=S[-1]["j"], jaw_open=17, skull=(0.98, 0.98, 0.66), snout=(0.92, 0.66, 0.38), bridge=0.75, taper=0.84,
              nose="bump", brow=None, eye=1.1, upper=3, lower=2, fang=1.3, tooth=0.16, cheek=False, top="gdd", lip="gdd", under="b", jaw=(1.0, 0.26))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "hsktop"))
    eyes(d, k, 0.98, 1.3, 0.34, "k", pw=0.12)
    k.box("pl", (1.15, 1.42, 0.2), (0.12, 0, 0.72), "gdd", r=pitch(5))
    k.box("pm", (0.6, 0.9, 0.16), (-0.02, 0, 0.86), "gd", r=pitch(5))
    for sd, s in SIDES:
        k.blade(f"pn{sd}", (0.25, s * 0.62, 0.74), (-0.35, s * 1.32, 1.02), 0.72, (0.1, -0.35 * s, 1), 0.2, "gdd")
        k.blade(f"pf{sd}", (0.5, s * 0.42, 0.76), (1.05, s * 0.5, 0.9), 0.44, (0.1, 0, 1), 0.19, "gdd")
        k.box(f"ck{sd}", (0.5, 0.12, 0.14), (-0.02, s * 0.47, 0.08), "b", r=pitch(12))
        k.fang(f"hz{sd}", 0.95, s * 0.36, -0.12, 0.42, 0.16, down=False, jaw=True, lod=LOD_CORE)      # Hauer unten
    # Arme: Lavakern, darüber Schlackeplatten mit glühenden Fugen
    FN = ("FrontUpper", "FrontLower", "FrontFoot")
    A, B, C, F = (0.95, 1.75, 5.7), (0.75, 2.75, 3.6), (1.95, 2.75, 1.75), (2.25, 2.7, 0.95)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        ju, jl, jf = (n + sd for n in FN)
        d.joint(ju, "Body", M(A)), d.joint(jl, ju, M(B)), d.joint(jf, jl, M(C))
        d.box(f"vs{sd}", (2.0, 1.5, 1.6), M((0.85, 1.85, 5.75)), "g", ju, rot=mmul(roll(-20 * s), pitch(-10)))       # Schulter
        d.box(f"vt{sd}", (1.7, 1.7, 0.42), M((0.8, 2.1, 6.5)), "gdd", ju, rot=mmul(roll(-26 * s), pitch(-6)))
        blade(d, f"vu{sd}", M((0.8, 2.3, 6.5)), M((0.35, 3.05, 7.6)), 0.95, M((0.9, 0.2, 0.3)), 0.4, "gdd", ju)
        d.beam(f"vc{sd}", M(A), M(B), 1.35, 1.45, "b", ju, up=(1, 0, 0), extend=0.1)
        x = norm(vsub(M(B), M(A)))
        z = norm(vsub((1, 0, 0), vmul(x, x[0])))
        y = cross(z, x)
        R0 = cols(x, y, z)
        for i, t in enumerate((0.4, 0.78)):                      # zwei Schuppenreihen am Oberarm
            c = vlerp(M(A), M(B), t)
            d.add(f"va{sd}{i}", "box", (0.72, 1.66 - 0.08 * i, 1.0), c, R0, "g", ju)
            d.add(f"vb{sd}{i}", "box", (0.66, 1.0, 1.78 - 0.08 * i), c, R0, "gd", ju)
        # Unterarm: wird zur Faust hin dicker
        x = norm(vsub(M(C), M(B)))
        z = norm(vsub((1, 0, 0.3), vmul(x, dot((1, 0, 0.3), x))))
        y = cross(z, x)
        R0 = cols(x, y, z)
        L = vlen(vsub(C, B))
        d.add(f"ve{sd}", "box", (L + 0.7, 1.55, 1.55), vlerp(M(B), M(C), 0.5), R0, "b", jl)
        d.box(f"vk{sd}", (1.3, 1.5, 1.3), M(vadd(B, (-0.12, 0, 0.02))), "gdd", jl, rot=pitch(38))                     # Ellbogen
        for i, (t, q) in enumerate(((0.38, 1.95), (0.86, 2.3))):
            c = vlerp(M(B), M(C), t)
            d.add(f"vg{sd}{i}", "box", (0.78, q, q * 0.62), c, R0, ("g", "gl")[i], jl)
            d.add(f"vh{sd}{i}", "box", (0.72, q * 0.62, q), c, R0, "gd", jl)
        blade(d, f"vz{sd}", vadd(vlerp(M(B), M(C), 0.55), (0, 0.85 * s, 0.2)), vadd(vlerp(M(B), M(C), 0.1), (-0.3, 1.75 * s, 0.75)), 0.85, norm((0.5, 0, 0.9)), 0.36, "gdd", jl)
        # Faust
        d.box(f"vf{sd}", (1.7, 2.15, 1.5), M((2.2, 2.7, 0.86)), "g", jf)
        d.box(f"vm{sd}", (1.45, 2.35, 0.5), M((2.1, 2.7, 0.95)), "b", jf)
        for i in range(4):
            yy = 2.7 + (i - 1.5) * 0.55
            d.box(f"vq{sd}{i}", (0.72, 0.47, 0.86), M((3.15, yy, 0.98)), "gl", jf)
            d.box(f"vr{sd}{i}", (0.66, 0.44, 0.62), M((2.95, yy, 0.34)), "gd", jf)
            d.box(f"vn{sd}{i}", (0.3, 0.3, 0.3), M((3.4, yy, 1.34)), "am", jf, rot=pitch(45))
        d.box(f"vd{sd}", (0.95, 0.5, 0.55), M((2.55, 1.45, 0.85)), "gl", jf, rot=pitch(-18))                          # Daumen
        # kurze Hinterbeine
        drake_leg(d, sd, s, (-2.1, 1.0, 2.75), (-2.05, 1.3, 1.6), (-1.95, 1.4, 0.2), 1.25, dark="gdd", nail="b", claw=0.34, foot=1.05)
        d.box(f"ln{sd}", (0.34, 1.0, 0.26), M((-1.5, 1.32, 1.5)), "b", f"LegLower{sd}")
    ferse(d)
    # kleine zerklüftete Basaltflügel hoch am Rücken
    f, nr = polar((0.66, 0.62, 0.2))
    O = (-0.45, 0.8, 6.3)
    W = f(O, 48, 1.6)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        n = M(nr)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(O)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(vadd(O, (0.2, -0.3, -0.4))), M(W), 0.62, 0.62, "gdd", jw, extend=0.2)
        T = []
        for i, (a, L, w) in enumerate(((2, 3.6, 0.8), (30, 3.3, 0.85), (58, 3.0, 0.85), (88, 2.5, 0.8), (122, 1.9, 0.8))):
            u = 0.06 * i
            m, t = f(W, a, L * 0.55, u), f(W, a + 5, L, u)
            plate(d, f"wf{sd}{i}", M(f(W, a, -0.1, u)), M(m), w, 0.3, n, "gd" if i % 2 else "gdd", jt)
            blade(d, f"wg{sd}{i}", M(vlerp(m, t, -0.02)), M(t), w * 1.25, n, 0.26, "gdd" if i % 2 else "gd", jt)
            T.append(f(W, a, L * 0.74))
        for i in range(4):
            tri(d, f"wm{sd}{i}", M(W), M(T[i]), M(T[i + 1]), 0.1 + 0.02 * (i % 2), "bd" if i % 2 else "b", jt)
    # Lavaadern auf Brust und Hüfte
    for sd, s in SIDES:
        for i, (a, b) in enumerate((((-0.5, 1.12, 4.9), (-0.9, 1.12, 4.1)), ((-0.9, 1.12, 4.15), (-0.6, 1.1, 3.6)))):
            plate(d, f"ad{sd}{i}", mirror(a, s), mirror(b, s), 0.2, 0.2 + 0.03 * i, (0, s, 0), "b", "Body")
    return finish(d, neon=("am", "b", "bd"), keep=158, never=("wf", "wg", "wm", "v", "hau", "hav", "haw", "hpl", "hpn", "hsk", "hsn", "hjw", "hjb", "sb", "lth", "ltk", "lsh", "lfe"))

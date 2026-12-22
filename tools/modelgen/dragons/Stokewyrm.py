"""Stokewyrm – Hybrid Stokehorn + Smokrill (Feuer), Epic, Grösse 5. Kesselwurm: dicker Dampfkessel auf eingerolltem Schlangenleib.

Erkennungsmerkmal: runder Kesselbauch mit Messingreifen und glühender Ofentür. Zwei Auspuffrohre als Hörner, zwei Klauenarme,
Fächerflügel aus Messingrippen mit rauchgrauer Haut, am Schwanz ein Dampfventil mit rotem Handrad.
Gelenke: Neck, Neck2, ArmUpper/ArmLower, Wing/WingTip, Tail1..4, Valve (Handrad).
"""
from dragons._bausteine import *

PAL = palette(
    (0.44, 0.54, 0.76),            # g   Eisenblau
    light=(0.80, 0.82, 0.90),      # gl  Rauchgrau (Fächer)
    dark=(0.27, 0.34, 0.54),       # gd  Eisen dunkel
    darker=(0.13, 0.14, 0.22),     # gdd Russ
    belly=(1.0, 0.86, 0.46),       # b   Messing hell
    belly_dark=(0.95, 0.65, 0.18), # bd  Messing
    mouth=(0.95, 0.22, 0.20),      # p   Ventilrot
    mouth_dark=(0.50, 0.10, 0.10),
    eye=(1.0, 0.60, 0.10),         # am  Glut
)


def eyes(d, k, W, e=1.2, z=0.36):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.1 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.05 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def okto(d, name, c, r, h, role, j="Body"):
    """Achteckige Trommel (4 gedrehte Quader)."""
    for i in range(4):
        d.box(f"{name}{i}", (2 * r, 2 * r * math.tan(math.pi / 8), h), c, role, j, rot=yaw(45 * i))


def build():
    d = Dino("Stokewyrm", PAL, "Pterosaur", 0.6)
    # Schlangenleib: Schwanz hinten hoch, dann anderthalb Windungen am Boden, oben unter dem Kessel
    C = [(-4.3, -1.5, 3.0), (-4.0, -1.8, 1.7), (-3.1, -1.9, 0.7)]
    for i in range(9):
        t = i / 8
        a, r = math.radians(-120 + 450 * t), 2.7 - 1.15 * min(1, max(0, t - 0.3) / 0.3) - 0.35 * max(0, t - 0.6) / 0.4
        C.append((r * math.cos(a), r * math.sin(a), 0.55 + 1.2 * max(0, t - 0.3) / 0.7))
    P = smooth(C, 16)
    S = serpent(d, P, lambda u: (0.42 + 0.78 * min(1, u * 1.9) ** 0.8, 0.4 + 0.72 * min(1, u * 1.9) ** 0.8), body=(0.62, 1.0), tails=4, necks=0,
                ring=None, belly=None, fin="gd", fin_h=0.45, fin_every=3, extend=0.36)
    for i in (2, 5, 8, 10):                                      # Messingschellen
        q = S[i]
        d.add(f"ms{i}", "box", (0.24, q["w"] * 1.14, q["h"] * 1.12), q["at"](-q["L"] * 0.4, 0, 0), cols(q["x"], q["y"], q["z"]), "bd", q["j"])
    for i in range(1, 16, 2):                                    # dunkle Schlangenstreifen
        next(p for p in d.parts if p.name == f"sb{i}").role = "gd"
    n0 = len(d.parts)
    # Kessel
    for n1, (z, h, r, c1) in enumerate(((1.75, 0.6, 1.2, "gd"), (2.2, 0.6, 1.65, "g"), (3.05, 1.3, 1.98, "g"), (3.9, 0.6, 1.65, "g"), (4.35, 0.6, 1.2, "gd"))):
        okto(d, "kabcde"[n1 + 1] + "k", (0, 0, z), r, h, c1)
    okto(d, "rx", (0, 0, 2.42), 2.05, 0.2, "bd"), okto(d, "ry", (0, 0, 3.68), 2.05, 0.2, "bd")
    # Ofentür
    d.box("ot", (0.3, 1.5, 1.34), (2.0, 0, 3.05), "bd"), d.box("og", (0.34, 1.16, 1.0), (2.03, 0, 3.05), "am")
    for i in range(3):
        d.box(f"os{i}", (0.12, 0.13, 1.0), (2.2, -0.32 + 0.32 * i, 3.05), "gdd")
    d.box("oh", (0.26, 0.14, 0.4), (2.2, 0.62, 3.05), "b")
    # Hals und Kopf
    N = smooth([(0.0, 0, 4.4), (-0.15, 0, 5.3), (0.15, 0, 6.2), (0.85, 0, 6.85)], 4)
    J = ["Neck", "Neck", "Neck2", "Neck2"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    for i, w in enumerate((1.12, 0.98, 0.88, 0.82)):
        a, b = N[i], N[i + 1]
        f = norm(cross((0, 1, 0), vsub(b, a)))
        d.beam(f"ne{i}", a, b, w * 0.96, w, "g", J[i], up=f, extend=0.26 * w)
        d.beam(f"nb{i}", vadd(a, vmul(f, w * 0.5)), vadd(b, vmul(f, w * 0.5)), w * 0.62, 0.15, "bd" if i % 2 else "b", J[i], up=f)
        q = vadd(vlerp(a, b, 0.5), vmul(f, -0.42 * w))
        if i < 3:
            blade(d, f"nz{i}", q, vadd(q, vadd(vmul(f, -0.6), (-0.1, 0, -0.35))), 0.6, (0, 1, 0), 0.16, "gd", J[i])
    k = dhead(d, (0.98, 0, 6.65), pitch(-7), 1.5, parent="Neck2", jaw_open=17, skull=(0.92, 0.88, 0.66), snout=(1.0, 0.58, 0.36), bridge=0.7, taper=0.8, nose="bump",
              brow=20, eye=1.2, upper=3, lower=1, tooth=0.13, fang=1.3, cheek=False, lip="bd", under="bd", top="bd")
    d.remove(lambda p: p.name in ("hroof", "hju", "hbrt", "hnosL", "hnosR"))
    eyes(d, k, 0.88, 1.2, 0.36)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        # Auspuffrohre: Krümmer, Rohr, Messingring, dunkle Öffnung
        R = [k.p((x, s * y, z)) for x, y, z in ((-0.1, 0.3, 0.58), (-0.35, 0.48, 0.92), (-1.0, 0.56, 1.05), (-1.6, 0.6, 1.45))]
        tube(d, f"ro{sd}", R, [(0.42, 0.42), (0.36, 0.36), (0.36, 0.36)], "gd", "Head", extend=0.2)
        v = norm(vsub(R[3], R[2]))
        d.beam(f"rm{sd}", vadd(R[3], vmul(v, -0.12)), vadd(R[3], vmul(v, 0.22)), 0.58, 0.58, "bd", "Head")
        d.beam(f"rk{sd}", vadd(R[3], vmul(v, 0.1)), vadd(R[3], vmul(v, 0.26)), 0.38, 0.38, "am", "Head")
        # Arme
        A, B, F = M((0.75, 1.55, 3.95)), M((1.45, 2.5, 3.2)), M((2.7, 2.1, 3.35))
        ju, jl = f"ArmUpper{sd}", f"ArmLower{sd}"
        d.joint(ju, "Body", A), d.joint(jl, ju, B)
        d.box(f"ap{sd}", (0.85, 0.5, 0.85), A, "bd", ju, rot=pitch(45))
        d.beam(f"aa{sd}", A, B, 0.56, 0.62, "g", ju, extend=0.25)
        d.beam(f"ab{sd}", B, F, 0.44, 0.48, "g", jl, extend=0.2)
        d.box(f"ah{sd}", (0.5, 0.56, 0.36), F, "gd", jl)
        for t in range(3):
            d.spike(f"ac{sd}{t}", 0.2, 0.5, vadd(F, (0.2, (t - 1) * 0.19, -0.04)), (1, (t - 1) * 0.3, -0.45), "w", jl)
    # Fächerflügel
    nr = norm((0.68, 0.58, 0.18))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    u, w = fit((0.0, 0.3, 1.0)), fit((-1.0, 0.9, 0.0))
    G = (-14, 14, 42, 70, 98, 126)
    A, E, W = (-0.55, 0.95, 4.35), (-1.0, 1.9, 5.0), (-0.75, 2.6, 5.8)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt, n = f"Wing{sd}", f"WingTip{sd}", M(nr)
        d.joint(jw, "Body", M(A)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(A), M(E), 0.44, 0.44, "g", jw, extend=0.3), d.beam(f"wb{sd}", M(E), M(W), 0.38, 0.38, "g", jw, extend=0.3)
        T = []
        for i, g in enumerate(G):
            a = math.radians(g)
            v = vadd(vmul(u, math.cos(a)), vmul(w, math.sin(a)))
            L = (3.5, 3.9, 4.0, 3.8, 3.4, 2.9)[i]
            T.append(vadd(W, vmul(v, L)))
            d.beam(f"wr{sd}{i}", M(W), M(vadd(W, vmul(v, L * 1.1))), 0.22, 0.24, "bd", jt, up=n)
        for i in range(5):
            tri(d, f"wm{sd}{i}", M(W), M(T[i]), M(T[i + 1]), 0.09 + 0.02 * (i % 2), "gl" if i % 2 == 0 else "w", jt)
        d.box(f"wh{sd}", (0.6, 0.6, 0.6), M(W), "b", jt, rot=rot(roll(45), pitch(35)))
        R0 = (-1.2, 0.8, 3.7)
        tri(d, f"wo{sd}", M(W), M(T[5]), M(E), 0.08, "gl", jw), tri(d, f"wp{sd}", M(E), M(T[5]), M(R0), 0.08, "gl", jw), tri(d, f"wq{sd}", M(E), M(R0), M(A), 0.08, "gl", jw)
    for p in d.parts[n0:]:                                       # alles ab dem Kessel sitzt auf der oberen Windung
        p.pos = vadd(p.pos, (0, 0, 0.45))
    for jn in d.joints.values():
        if jn.name[:4] in ("Neck", "Head", "ArmU", "ArmL", "Wing") or jn.name == "Jaw":
            jn.pivot = vadd(jn.pivot, (0, 0, 0.45))
    # Dampfventil: Stutzen, rotes Handrad
    v = norm(vsub(P[0], P[1]))
    c = vadd(P[0], vmul(v, 0.55))
    d.joint("Valve", S[0]["j"], P[0])
    d.beam("vs", vadd(P[0], vmul(v, -0.15)), c, 0.62, 0.62, "bd", "Valve")
    d.beam("vt", c, vadd(c, vmul(v, 0.3)), 0.34, 0.34, "gdd", "Valve")
    c = vadd(c, vmul(v, 0.3))
    nv = norm((0.55, -0.6, 0.6))
    e1 = norm(cross(nv, (0, 0, 1)))
    e2 = cross(e1, nv)
    pt = lambda a, r: vadd(c, vadd(vmul(e1, r * math.cos(math.radians(a))), vmul(e2, r * math.sin(math.radians(a)))))  # noqa: E731
    for i in range(6):
        d.beam(f"vr{i}", pt(60 * i, 0.8), pt(60 * i + 60, 0.8), 0.22, 0.24, "p", "Valve", up=nv, extend=0.08)
    for i in range(2):
        d.beam(f"vk{i}", pt(90 * i, 0.8), pt(90 * i + 180, 0.8), 0.13, 0.14 + 0.02 * i, "p", "Valve", up=nv)
    return finish(d, never=("ak", "bk", "ck", "dk", "ek", "rx", "ry", "wm", "wo", "wp", "wq", "wr", "sb"))

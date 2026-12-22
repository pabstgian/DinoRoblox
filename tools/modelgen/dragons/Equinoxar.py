"""Equinoxar – Hybrid Eclipsar + Helionox (Kristall + Feuer), Mythic, Grösse 9. Schwebt frontal, genau in Tag und Nacht geteilt.

Erkennungsmerkmal: linker Flügel ist eine goldene Sonne mit Strahlen, rechter Flügel ein runder Nachthimmel mit silberner Mondsichel.
Der schlanke Leib ist in der Mitte geteilt (links Gold, rechts Nachtblau), links ein Strahlenhorn, rechts ein Sichelhorn, am
gegabelten Schwanz eine helle und eine dunkle Kugel. Gelenke: Neck, Neck2, Arm*, Leg*, Wing/WingTip, Tail1..3, OrbL/OrbR.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.72, 0.16),             # g   Sonnengold
    light=(1.0, 0.50, 0.12),       # gl  Sonnenorange (Flughaut)
    dark=(0.84, 0.30, 0.10),       # gd  Abendrot
    darker=(0.17, 0.20, 0.52),     # gdd Nachtblau
    belly=(0.88, 0.92, 1.0),       # b   Mondsilber
    belly_dark=(0.36, 0.36, 0.86), # bd  Dämmerblau
    mouth=(0.93, 0.36, 0.40),
    teeth=(1.0, 0.97, 0.88),       # w   Elfenbein
    eye=(1.0, 0.92, 0.45),         # am  Sonnenlicht
)
NACHT = dict(g="gdd", gd="bd", gl="bd", am="b")              # Tag-Rolle -> Nacht-Rolle


def teilen(d, parts):
    """Teilt Teile auf der Mittelebene in eine Tag- (links) und eine Nachthälfte (rechts); rechte Teile werden umgefärbt."""
    for p in parts:
        nacht = "bd" if p.name[:2] in ("tb", "nb") else NACHT.get(p.role)      # Bauchplatten: Elfenbein / Dämmerblau
        y = (p.rot[0][1], p.rot[1][1], p.rot[2][1])
        if abs(p.pos[1]) < 0.02 and p.shape in ("box", "wedge") and abs(y[1]) > 0.98 and p.size[1] > 0.06 and nacht:
            w = p.size[1]
            p.size = (p.size[0], w / 2, p.size[2])
            c = p.pos
            p.pos = vadd(c, (0, w / 4, 0))
            d.add(p.name + "n", p.shape, p.size, vadd(c, (0, -w / 4, 0)), p.rot, nacht, p.joint, p.lod)
        elif p.pos[1] < -0.02:
            if p.role == "am":
                p.material = "Neon"
            p.role = nacht or p.role


def build():
    d = Dino("Equinoxar", PAL, "Pterosaur", 0.8)
    d.joint("Body", "Root", (-0.3, 0, 5.0))
    torso(d, [(-0.95, 0, 3.6), (-0.6, 0, 4.45), (0.15, 0, 5.75), (0.6, 0, 6.7)], [(0.98, 0.95), (0.84, 0.8), (1.36, 1.3), (0.84, 0.86)], n=5, belly="w", keel=0.16)
    N = smooth([(0.5, 0, 6.55), (1.05, 0, 7.4), (0.95, 0, 8.4), (1.55, 0, 9.1)], 4)
    J = ["Neck", "Neck", "Neck2", "Neck2"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    for i in range(4):
        a, b, w = N[i], N[i + 1], (0.84, 0.74, 0.66, 0.62)[i]
        f = norm(cross((0, 1, 0), vsub(b, a)))
        d.beam(f"ne{i}", a, b, w * 0.94, w, "g", J[i], up=f, extend=0.28 * w)
        o = vmul(f, w * 0.5)
        d.beam(f"nb{i}", vadd(a, o), vadd(b, o), w * 0.6, 0.13, "w", J[i], up=f)
    k = dhead(d, (1.7, 0, 8.88), pitch(-9), 1.35, parent="Neck2", jaw_open=15, skull=(0.95, 0.84, 0.62), snout=(1.1, 0.52, 0.32), bridge=0.6, taper=0.74,
              nose="bump", brow=18, eye=1.2, upper=3, lower=2, tooth=0.13, fang=1.2, cheek=False, top="gd", lip="gd", under="w", jaw=(0.95, 0.18))
    T = smooth([(-1.0, 0, 3.45), (-1.75, 0, 2.5), (-2.0, 0, 1.3), (-1.2, 0, 0.35), (0.0, 0, 0.3)], 5)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3"]
    for i, t in enumerate((0, 2, 4)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    for i, w in enumerate((0.78, 0.64, 0.52, 0.42, 0.34)):
        d.beam(f"ta{i}", T[i], T[i + 1], w, w, "g", J[i], up=(1, 0, 0.3), extend=0.25 * w)
    for i, (p, v) in enumerate((((-0.75, 0, 5.3), (-0.6, 0, 0.35)), ((-1.2, 0, 4.4), (-0.65, 0, 0.2)), ((-1.65, 0, 3.1), (-0.65, 0, 0.0)))):
        z = norm(v)
        x = norm(vsub((0.35, 0, 1), vmul(z, dot((0.35, 0, 1), z))))
        d.add(f"rz{i}", "wedge", (0.75, 0.24, 0.65), vadd(p, vmul(v, 0.25)), cols(x, cross(z, x), z), "gd", "Tail1" if i == 2 else "Body")
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-0.75, 0.5, 3.65), (-0.3, 0.85, 2.75), (-1.0, 1.05, 1.95), 0.72, claw=0.36, dark="gd", toes=2, foot=1.1)
        A, B, C = (0.45, 0.62 * s, 5.7), (0.65, 1.15 * s, 4.8), (1.55, 1.05 * s, 4.75)
        ju, jl = f"ArmUpper{sd}", f"ArmLower{sd}"
        d.joint(ju, "Body", A), d.joint(jl, ju, B)
        d.beam(f"au{sd}", A, B, 0.44, 0.5, "g", ju, extend=0.2)
        d.beam(f"al{sd}", B, C, 0.34, 0.36, "g", jl, extend=0.15)
        d.box(f"ah{sd}", (0.36, 0.42, 0.26), C, "gd", jl, rot=pitch(15))
        for i in range(2):
            d.spike(f"ak{sd}{i}", 0.17, 0.46, vadd(C, (0.14, (i - 0.5) * 0.24, -0.05)), (0.8, (i - 0.5) * 0.4, -0.6), "w", jl)
    teilen(d, list(d.parts))

    # Hörner: links drei Sonnenstrahlen, rechts eine Mondsichel
    for i, (v, L) in enumerate((((-0.45, 0.35, 1.0), 1.55), ((-0.9, 0.55, 0.6), 1.35), ((-0.95, 0.75, 0.1), 1.0))):
        a = k.p((-0.12, 0.26 + 0.06 * i, 0.55 - 0.14 * i))
        blade(d, f"hs{i}", a, vadd(a, vmul(norm(k.dir(v)), L * 1.35)), 0.46, k.dir((0.8, 0.5, 0.5)), 0.2, "am" if i % 2 == 0 else "gl", "Head")
    c, r0 = k.p((-0.5, -0.42, 1.0)), 0.88
    e1, e2 = norm(k.dir((-0.45, -0.75, 0.0))), k.dir((0, 0, 1))
    nr = norm(cross(e1, e2))
    pt = lambda a, r: vadd(c, vadd(vmul(e1, r * math.cos(math.radians(a))), vmul(e2, r * math.sin(math.radians(a)))))  # noqa: E731
    for i in range(5):
        a0, a1, w = -115 + 38 * i, -115 + 38 * (i + 1), (0.42, 0.52, 0.5, 0.4, 0.28)[i]
        plate(d, f"hm{i}", vlerp(pt(a0, r0), pt(a1, r0), -0.08), vlerp(pt(a0, r0), pt(a1, r0), 1.08), w, 0.3, nr, "b", "Head", mat="Neon")
    blade(d, "hmt", pt(75, r0), pt(118, r0 * 0.98), 0.3, nr, 0.26, "b", "Head", mat="Neon")

    # Flügel: gemeinsame Ebene, frontal gestellt, leicht nach hinten gepfeilt
    S, W = (0.1, 0.6, 6.25), (-0.35, 3.0, 7.6)
    e1 = norm((-0.46, 0.9, 0.0))
    e2 = norm(vsub((-0.22, 0, 1), vmul(e1, dot((-0.22, 0, 1), e1))))
    n = cross(e1, e2)

    def F(a, r, s, h=0.0, c=W):
        a = math.radians(a)
        return mirror(vadd(c, vadd(vmul(vadd(vmul(e1, math.cos(a)), vmul(e2, math.sin(a))), r), vmul(n, h))), s)
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        E = (-0.35, 1.7, 7.5)
        d.joint(jw, "Body", mirror(S, s)), d.joint(jt, jw, mirror(W, s))
        r1, r2 = ("g", "gl") if s > 0 else ("gdd", "bd")
        d.beam(f"wa{sd}", mirror(S, s), mirror(E, s), 0.38, 0.38, r1, jw, extend=0.2)
        d.beam(f"wb{sd}", mirror(E, s), mirror(W, s), 0.32, 0.32, r1, jw, extend=0.2)
        Q = mirror((-0.75, 0.45, 4.3), s)
        L = F(-112, 3.5, s)
        tri(d, f"wq{sd}", mirror(E, s), L, Q, 0.1, r2, jw), tri(d, f"wr{sd}", mirror(E, s), Q, mirror(S, s), 0.1, r2, jw)
        tri(d, f"wp{sd}", mirror(W, s), L, mirror(E, s), 0.1, r2, jw)
    # Tag: Sonnenscheibe mit sieben Strahlen, dazwischen Flughaut
    A = [112 - 37.3 * i for i in range(7)]
    for i, a in enumerate(A):
        L = 4.5 if i % 2 == 0 else 3.8
        d.beam(f"sf{i}", W, F(a, L * 0.8, 1), 0.2, 0.22, "gd", "WingTipL", up=n)
        blade(d, f"sb{i}", F(a, L * 0.68, 1), F(a, L * 1.05, 1), 0.72, n, 0.2, "am", "WingTipL")
        if i < 6:
            tri(d, f"sm{i}", W, F(a, L * 0.78, 1), F(A[i + 1], (3.8 if i % 2 == 0 else 4.5) * 0.78, 1), 0.1, "gl" if i % 2 else "g", "WingTipL")
    for i in range(4):
        g = 45 * i
        plate(d, f"sc{i}", F(g, -0.98, 1), F(g, 0.98, 1), 1.96 * math.tan(math.pi / 8), 0.5, n, "am", "WingTipL")
    # Nacht: runder Flügel mit grosser Mondsichel und Sternen
    A = [112 - 32 * i for i in range(8)]
    n2 = mirror(n, -1)
    for i in range(7):
        tri(d, f"nm{i}", mirror(W, -1), F(A[i], 3.75, -1), F(A[i + 1], 3.75, -1), 0.1, "gdd" if i % 2 == 0 else "bd", "WingTipR")
    for i in (2, 5):
        d.beam(f"nf{i}", mirror(W, -1), F(A[i], 3.75, -1), 0.16, 0.2, "gdd", "WingTipR", up=n2)
    for i in range(7):
        a0, a1 = 96 - 28 * i, 96 - 28 * (i + 1)
        w = (0.6, 0.95, 1.2, 1.28, 1.2, 0.95, 0.6)[i]
        p, q = F(a0, 3.6 - w / 2, -1), F(a1, 3.6 - w / 2, -1)
        plate(d, f"mo{i}", vlerp(p, q, -0.09), vlerp(p, q, 1.09), w, 0.3, n2, "b", "WingTipR", mat="Neon")
    for i, (a0, a1) in enumerate(((94, 124), (-98, -128))):
        blade(d, f"mp{i}", F(a0, 3.36, -1), F(a1, 3.5, -1), 0.5, n2, 0.28, "b", "WingTipR", mat="Neon")
    for i, (a, r, z) in enumerate(((60, 1.45, 0.42), (-20, 1.2, 0.34), (-80, 1.6, 0.36))):
        c = F(a, r, -1)
        for g in (0, 90):
            o = vsub(F(g, z, -1), mirror(W, -1))
            plate(d, f"st{i}{g}", vsub(c, o), vadd(c, o), z * 0.42, 0.24 + g * 0.0004, n2, "b", "WingTipR", mat="Neon")
    # Schwanzgabel mit heller und dunkler Kugel
    for sd, s in SIDES:
        c = vadd(T[5], (0.65, 1.75 * s, 0.35))
        j = f"Orb{sd}"
        d.joint(j, "Tail3", T[5])
        d.beam(f"og{sd}", vadd(T[5], (-0.05, 0.15 * s, 0)), c, 0.28, 0.28, "g" if s > 0 else "gdd", j)
        ball(d, f"ob{sd}", c, 0.72, "am" if s > 0 else "gdd", j)
    return finish(d, first=("st", "nf", "hut", "hlt", "lto", "lcl", "ak", "rz", "tb", "nb"),
                  never=("sm", "sb", "nm", "mo", "mp", "ta", "og", "wa", "wb", "ne", "hsi", "hmo", "lsh", "lth", "lfe", "au", "al"))

"""Keelbreaker – Hybrid Narwyrm + Slidewyrm (Eis), Legendary, Grösse 8. Eisbrecher-Drache mit einer Brust wie ein Schiffsbug.

Erkennungsmerkmal: scharfer Stahlkiel an der hohen Brust, davor aufgebrochene Eisschollen. Rot-weisse Segelflügel an Rahen, gedrehter
Anker als Stirnhorn (vom Narwyrm), Schwanz endet in einer Schiffsschraube, der flache Hinterleib gleitet auf Kufen (vom Slidewyrm).
Gelenke: Neck..Neck3, Horn, Wing/WingTip, Leg*/Front*, Tail1..4, Prop (Schraube, dreht um die Schwanzachse).
"""
from dragons._bausteine import *

PAL = palette(
    (0.92, 0.20, 0.17),            # g   Signalrot
    light=(0.66, 0.93, 1.0),       # gl  Eis
    dark=(0.62, 0.10, 0.14),       # gd  Dunkelrot
    darker=(0.44, 0.53, 0.66),     # gdd Stahl
    belly=(0.99, 0.99, 1.0),       # b   Schiffsweiss
    belly_dark=(1.0, 0.76, 0.30),  # bd  Messing
    mouth=(0.93, 0.50, 0.55),
    eye=(1.0, 0.88, 0.36),         # am  Positionslicht
)


def quad3(d, name, A, B, C, D, th, role, j):
    """Viereck A-B-C-D aus zwei Dreiecken."""
    tri(d, name + "p", A, B, C, th, role, j)
    tri(d, name + "q", A, C, D, th, role, j)


def build():
    d = Dino("Keelbreaker", PAL, "Sauropod", 0.85)
    d.joint("Body", "Root", (-0.4, 0, 1.9))
    torso(d, [(-2.8, 0, 1.15), (-1.5, 0, 1.3), (0.0, 0, 2.2), (0.75, 0, 3.1)], [(1.7, 0.8), (1.5, 0.85), (1.6, 1.42), (0.9, 0.9)], n=5, belly="b", keel=0.18)
    # Bug: zwei Bordwände je Seite, treffen sich am Stahlkiel
    O, M, U = (1.85, 0, 3.55), (2.55, 0, 2.4), (1.6, 0, 0.35)
    for sd, s in SIDES:
        A, B, C, E = (mirror(p, s) for p in ((0.25, 1.1, 3.25), (-0.1, 1.2, 2.2), (-0.7, 0.95, 1.1), (-0.3, 0.05, 0.55)))
        tri(d, f"bu{sd}0", O, M, A, 0.16, "g"), tri(d, f"bu{sd}1", M, A, B, 0.16, "b")
        tri(d, f"bu{sd}2", M, B, U, 0.16, "g"), tri(d, f"bu{sd}3", U, B, C, 0.16, "g"), tri(d, f"bu{sd}4", U, C, E, 0.16, "g")
        for i in range(2):                                     # Bullaugen
            c = vlerp(vlerp(M, A, 0.62), vlerp(M, B, 0.62), 0.5) if i == 0 else vlerp(vlerp(M, A, 0.86), vlerp(M, B, 0.86), 0.5)
            nr = norm(cross(vsub(A, M), vsub(B, M)))
            gem(d, f"bo{sd}{i}", c, (0, 0, 1), nr, 0.42, 0.26, "am")
    for i, (a, b, w) in enumerate((((1.6, 0, 3.8), M, 0.4), (M, (1.6, 0, 0.3), 0.46), ((1.65, 0, 0.32), (-0.6, 0, 0.42), 0.34))):
        R0 = mmul(rot_x_to_dir(vsub(b, a), (1, 0, 0) if i < 2 else (0, 0, 1)), roll(45))
        d.add(f"ki{i}", "box", (vlen(vsub(b, a)) + 0.25, w, w), vlerp(a, b, 0.5), R0, "gdd")
    tri(d, "ks", (2.2, 0, 3.05), (1.75, 0, 0.35), (3.25, 0, 1.7), 0.16, "gdd")                     # scharfe Schneide
    # Eisschollen, die der Kiel zur Seite drückt
    for sd, s in SIDES:
        for i, (x, y, z, L, w, r) in enumerate(((2.2, 0.6, 0.3, 1.45, 1.05, 26), (1.1, 1.05, 0.22, 1.1, 0.9, 16))):
            R0 = rot(yaw(-32 * s), roll(-r * s))
            d.box(f"ei{sd}{i}", (L, w, 0.26), (x, y * s, z), "gl", rot=R0)
            d.box(f"ej{sd}{i}", (L * 0.84, w * 0.84, 0.12), vadd((x, y * s, z), mvec(R0, (0, 0, 0.17))), "b", rot=R0)
    # Hals: aus dem Bug aufsteigend
    N = smooth([(0.8, 0, 3.1), (1.45, 0, 4.05), (1.5, 0, 5.2), (2.0, 0, 6.0), (2.7, 0, 6.3)], 5)
    J = ["Neck", "Neck", "Neck2", "Neck2", "Neck3"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2]), d.joint("Neck3", "Neck2", N[4])
    for i in range(5):
        a, b, w = N[i], N[i + 1], (1.05, 0.95, 0.86, 0.8, 0.76)[i]
        f = norm(cross((0, 1, 0), vsub(b, a)))
        d.beam(f"ne{i}", a, b, w * 0.92, w, "b" if i == 2 else "g", J[i], up=f, extend=0.28 * w)
        o = vmul(f, w * 0.5)
        d.beam(f"nb{i}", vadd(a, o), vadd(b, o), w * 0.6, 0.15, "b" if i != 2 else "g", J[i], up=f)
        if i % 2:
            continue
        p = vadd(vlerp(a, b, 0.5), vmul(o, -0.85))
        blade(d, f"nz{i}", p, vadd(p, vadd(vmul(f, -0.6), vmul(norm(vsub(b, a)), -0.45))), 0.55, (0, 1, 0), 0.16, "gdd", J[i])
    k = dhead(d, (2.85, 0, 6.05), pitch(-6), 1.42, parent="Neck3", jaw_open=13, skull=(0.95, 0.88, 0.66), snout=(1.05, 0.58, 0.36), bridge=0.7, taper=0.78,
              nose="bump", brow=18, eye=1.1, upper=3, lower=1, tooth=0.14, fang=1.3, cheek=False, top="gd", lip="b", under="b", jaw=(0.95, 0.2))
    for sd, s in SIDES:
        k.blade(f"oh{sd}", (-0.15, s * 0.4, 0.4), (-1.0, s * 0.95, 0.45), 0.45, (0.3, 0, 1), 0.12, "b")
        k.blade(f"oi{sd}", (-0.15, s * 0.42, 0.15), (-0.75, s * 0.85, -0.05), 0.36, (0.3, 0, 1), 0.12, "gdd")
    for p in d.parts:                                          # weisser Unterkiefer und weisse Schnauzenspitze
        if p.name in ("hjw", "hjb", "hsnb"):
            p.role = "b"
    # Anker-Horn: gedrehter Schaft, Ankerstock, zwei Arme mit Flunken
    a, v = k.p((0.22, 0, 0.62)), norm(k.dir((0.85, 0, 0.85)))
    d.joint("Horn", "Head", a)
    sw = (0, 1, 0)
    bk = norm(cross(sw, v))                                    # quer zum Schaft, in der Mittelebene
    L = 2.0
    R0 = cols(v, sw, cross(v, sw))
    d.add("aw", "box", (0.34, 0.5, 0.5), a, R0, "bd", "Horn")
    for i in range(5):
        w = 0.36 - 0.02 * i
        d.add(f"as{i}", "box", (L / 5 + 0.04, w, w), vadd(a, vmul(v, L * (i + 0.5) / 5)), mmul(R0, roll(30 * i)), "b" if i % 2 == 0 else "gdd", "Horn")
    c = vadd(a, vmul(v, 0.62))
    d.beam("at", vadd(c, (0, -0.62, 0)), vadd(c, (0, 0.62, 0)), 0.22, 0.22, "bd", "Horn")
    e = vadd(a, vmul(v, L))
    d.add("ac", "box", (0.34, 0.4, 0.34), e, R0, "gdd", "Horn")
    d.spike("ap", 0.26, 0.42, vadd(e, vmul(v, 0.1)), v, "b", "Horn")
    for sd, s in SIDES:
        p1, p2 = vadd(e, vadd((0, 0.62 * s, 0), vmul(v, -0.16))), vadd(e, vadd((0, 1.05 * s, 0), vmul(v, -0.66)))
        d.beam(f"aa{sd}", e, p1, 0.34, 0.34, "gdd", "Horn", up=v, extend=0.12)
        d.beam(f"ab{sd}", p1, p2, 0.3, 0.3, "gdd", "Horn", up=v, extend=0.12)
        blade(d, f"af{sd}", vadd(p2, vmul(v, 0.18)), vadd(p2, vadd((0, 0.1 * s, 0), vmul(v, -0.6))), 0.7, bk, 0.34, "b", "Horn")
    # Segelflügel: der Arm ist der Mast, quer dazu drei Rahen, dazwischen rot-weisse Segelbahnen
    S = (0.15, 0.95, 3.2)
    u = norm((-0.12, 0.72, 0.7))
    q = (-0.9, 0.12, -0.45)
    q = norm(vsub(q, vmul(u, dot(u, q))))
    n = cross(u, q)

    def P(a, b, s, h=0.0):
        return mirror(vadd(S, vadd(vmul(u, a), vadd(vmul(q, b), vmul(n, h)))), s)
    rahen = ((1.0, -0.4, 3.75), (3.6, -0.5, 3.75), (5.8, -0.4, 2.35))
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", P(0, 0, s)), d.joint(jt, jw, P(3.6, 0, s))
        d.beam(f"wm{sd}", P(-0.3, 0, s), P(3.6, 0, s), 0.42, 0.42, "gdd", jw, extend=0.15)
        d.beam(f"wn{sd}", P(3.6, 0, s), P(6.2, 0, s), 0.3, 0.3, "gdd", jt, extend=0.1)
        d.spike(f"wt{sd}", 0.28, 0.8, P(6.2, 0, s), mirror(u, s), "bd", jt)
        for i, (a, b0, b1) in enumerate(rahen):
            d.beam(f"wr{sd}{i}", P(a, b0, s), P(a, b1, s), 0.26, 0.26, "bd", jw if i == 0 else jt, extend=0.1)
        for i, (m, w) in enumerate(((5, 0.66), (3, 0.66))):    # Hauptsegel und Topsegel: rot-weisse Bahnen, hinten geschwungen
            a, b = rahen[i][0], rahen[i + 1][0]
            jn = jw if i == 0 else jt
            for t in range(m):
                x = 0.08 + w * (t + 0.5)
                plate(d, f"se{sd}{i}{t}", P(a, x, s), P(b, x, s), w, 0.1, mirror(n, s), "g" if t % 2 else "b", jn)
            x = 0.08 + w * m
            tri(d, f"sg{sd}{i}", P(a, x, s), P(b, x, s), P(a + 0.25, x + 0.75, s), 0.1, "g", jn)
        quad3(d, f"sf{sd}", P(-0.1, 0.05, s), P(1.0, 0.0, s), P(1.0, 3.3, s), mirror((-1.6, 0.7, 1.75), s), 0.1, "g", jw)
    # Beine: vorne kräftig neben dem Bug, hinten tief auf Kufen
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-0.3, 1.0, 2.2), (-0.35, 1.5, 1.35), (0.1, 1.7, 0.12), 0.86, names=("FrontUpper", "FrontLower", "FrontFoot"), pre="v", front=True,
                  claw=0.32, main="b", dark="g", nail="gdd", toes=2)
        drake_leg(d, sd, s, (-2.85, 0.95, 1.6), (-2.75, 1.3, 0.95), (-2.6, 1.45, 0.3), 0.66, claw=0.3, main="b", dark="g", nail="gdd", toes=2, bend=0.9, foot=1.2)
        K = [(-3.6, 1.45, 0.12), (-2.0, 1.45, 0.12), (-1.5, 1.45, 0.34), (-1.3, 1.45, 0.75)]
        for i in range(3):
            d.beam(f"ku{sd}{i}", mirror(K[i], s), mirror(K[i + 1], s), 0.22, 0.2, "gdd", f"Foot{sd}", extend=0.1)
    # Schwanz mit Schiffsschraube
    T = smooth([(-3.0, 0, 1.15), (-4.2, 0, 0.95), (-5.4, 0, 1.2), (-6.4, 0, 2.1), (-7.0, 0, 3.1)], 5)
    J = [f"Tail{i}" for i in (1, 2, 3, 3, 4)]
    for i, t in enumerate((0, 1, 2, 4)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    for i, (w, h) in enumerate(((1.2, 0.8), (0.95, 0.72), (0.74, 0.62), (0.56, 0.52), (0.42, 0.42))):
        d.beam(f"ta{i}", T[i], T[i + 1], w, h, "b" if i == 3 else "g", J[i], extend=0.2 * h)
    for i, (x, z, h, j) in enumerate(((-1.2, 2.0, 0.6, "Body"), (-2.4, 1.6, 0.55, "Body"), (-3.7, 1.4, 0.5, "Tail1"))):
        blade(d, f"tz{i}", (x + 0.2, 0, z - 0.2), (x - 0.45, 0, z + h), 0.62, (0, 1, 0), 0.18, "gdd", j)
    t = norm(vsub(T[5], T[4]))
    c = vadd(T[5], vmul(t, 0.15))
    d.joint("Prop", "Tail4", c)
    e1, e2 = (0, 1, 0), cross(t, (0, 1, 0))
    d.add("pn", "box", (0.5, 0.5, 0.62), c, rot_to_dir(t), "gdd", "Prop")
    d.spike("pk", 0.4, 0.5, vadd(c, vmul(t, 0.28)), t, "am", "Prop")
    for i in range(4):
        g = math.radians(45 + 90 * i)
        o = vadd(vmul(e1, math.cos(g)), vmul(e2, math.sin(g)))
        w = norm(vadd(vmul(cross(t, o), 0.85), vmul(t, 0.5)))
        p0, p1, p2 = vadd(c, vmul(o, 0.1)), vadd(c, vadd(vmul(o, 1.5), vmul(w, 0.6))), vadd(c, vadd(vmul(o, 1.2), vmul(w, -0.6)))
        tri(d, f"pb{i}", p0, p1, p2, 0.16, "bd", "Prop")
    return finish(d, never=("bu", "ki", "ks", "se", "wm", "wr", "ta", "ne", "pb", "aa", "ab", "as", "ku"))

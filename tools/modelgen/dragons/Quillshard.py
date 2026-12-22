"""Quillshard – Hybrid Shatterhorn + Shardling, Legendary. Halb zusammengerollter Igel-Drache, der Kopf schaut heraus.

Erkennungsmerkmal: dichter Mantel aus langen Kristallnadeln mit pinken Spitzen über dem ganzen Rücken. Der Bauch ist geschützt, die
Pfoten sind angezogen, zwei kleine Flügel aus gebündelten Nadeln stehen seitlich heraus, der Schwanz rollt sich um den Leib.
Gelenke: Neck, Neck2, Wing/WingTip, LegUpper/Foot, ArmUpper, Tail1..3, Quills (Nadelmantel, zum Aufstellen).
"""
from dragons._bausteine import *

PAL = palette(
    (0.26, 0.80, 0.80),            # g   Aquamarin
    light=(0.62, 0.97, 0.94),      # gl  helles Aquamarin
    dark=(0.12, 0.56, 0.66),       # gd  dunkles Aquamarin
    darker=(0.08, 0.30, 0.42),     # gdd Tiefblau
    belly=(1.0, 0.98, 0.96),       # b   Perlweiss
    belly_dark=(1.0, 0.40, 0.72),  # bd  Pink
    mouth=(0.96, 0.42, 0.55),
    eye=(1.0, 0.55, 0.85),         # am  leuchtendes Rosa
)


def eyes(d, k, W, e=1.2, z=0.36, pre="h"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:len(pre) + 2] in tuple(pre + q for q in ("so", "ey", "pu", "sh")))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.065 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def build():
    d = Dino("Quillshard", PAL, "Avian", 0.9)
    c = (-0.7, 0, 2.35)
    d.joint("Body", "Root", c)
    ball(d, "ku", c, 1.75, "gd", stretch=(1.15, 0.92, 1.05))
    # Bauch und Brust, halb eingerollt
    B = [(0.75, 0, 0.75), (1.35, 0, 1.45), (1.6, 0, 2.3), (1.55, 0, 3.0)]
    for i in range(3):
        d.beam(f"bb{i}", B[i], B[i + 1], (1.7, 1.75, 1.5)[i], 0.7, "b", up=(1, 0, 0), extend=0.2)
    # Hals und Kopf
    N = [(0.6, 0, 3.0), (1.6, 0, 3.75), (2.4, 0, 4.15)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    d.beam("ne0", N[0], N[1], 1.35, 1.35, "g", "Neck", extend=0.4), d.beam("ne1", N[1], N[2], 1.1, 1.15, "g", "Neck2", extend=0.3)
    d.beam("nb1", (1.75, 0, 3.12), (2.5, 0, 3.5), 0.8, 0.2, "b", "Neck2", extend=0.1)
    k = dhead(d, (2.5, 0, 3.85), pitch(-5), 1.7, parent="Neck2", jaw_open=12, skull=(0.95, 0.92, 0.7), snout=(1.05, 0.52, 0.34),
              bridge=0.8, taper=0.66, nose="bump", brow=8, eye=1.2, upper=2, lower=1, fang=1.1, top="gd", lip="gl", under="b", cheek=False)
    d.remove(lambda p: p.name in ("hroof", "hbrt", "hju"))
    eyes(d, k, 0.92, 1.35, 0.4)
    k.horn("hv", (0.62, 0, 0.55), (0.35, 0, 1), 0.85, 0.24, 2, 8, (0, -1, 0), "b", "bd")
    k.horn("hw", (0.95, 0, 0.42), (0.55, 0, 1), 0.6, 0.18, 2, 8, (0, -1, 0), "b", "bd")
    for sd, s in SIDES:
        k.blade(f"oh{sd}", (-0.1, s * 0.42, 0.45), (-0.55, s * 1.05, 0.75), 0.5, (0.7, 0, 0.6), 0.12, "gd")
        k.blade(f"oi{sd}", (-0.06, s * 0.46, 0.47), (-0.42, s * 0.92, 0.68), 0.28, (0.7, 0, 0.6), 0.18, "bd")
    # Nadelmantel: Ringe um die Achse nach hinten oben
    ax = norm((-0.62, 0, 0.78))
    e1, e2 = norm(cross((0, 1, 0), ax)), (0, 1, 0)
    d.joint("Quills", "Body", c)
    q = 0
    for t, n, L, o in ((0, 1, 3.0, 0), (24, 6, 2.9, 0), (48, 11, 2.8, 0.5), (71, 14, 2.7, 0), (94, 16, 2.4, 0.5)):
        for i in range(n):
            a = 2 * math.pi * (i + o) / n
            m = vadd(vmul(e1, math.cos(a)), vmul(e2, math.sin(a)))
            v = vadd(vmul(ax, math.cos(math.radians(t))), vmul(m, math.sin(math.radians(t))))
            p = vadd(c, (v[0] * 1.75, v[1] * 1.5, v[2] * 1.65))
            w = norm(vadd(v, vadd(vmul(ax, 0.3), (-0.25, 0, 0))))
            if p[2] < 0.75 or (p[0] > 0.45 and p[2] < 3.6) or (p[0] > 0.2 and p[2] > 3.6 and w[0] > 0.35):
                continue
            crystal(d, f"qn{q}", vadd(p, vmul(w, -0.25)), w, L * (1.0 if i % 2 == 0 else 0.84), 0.4, "g" if i % 2 == 0 else "gl", "Quills", tip_role="bd", cut=0.42, spin=45 + 90 * i)
            q += 1
    for i, (x, y, z, L) in enumerate(((0.35, 1.4, 3.05, 2.3), (0.3, 1.5, 2.35, 2.3), (-0.45, 1.6, 1.75, 2.4))):      # Flanken
        for sd, s in SIDES:
            crystal(d, f"qf{i}{sd}", (x, y * s, z), (-0.78, 0.5 * s, 0.36), L, 0.4, "gl" if i % 2 == 0 else "g", "Quills", tip_role="bd", cut=0.42)
    # Nackennadeln
    for i, (x, z, L) in enumerate(((0.95, 4.15, 1.5), (1.8, 4.35, 1.3))):
        for y in (-0.35, 0.35):
            crystal(d, f"nn{i}{'L' if y > 0 else 'R'}", (x, y, z), (-0.75, y * 1.2, 1), L, 0.28, "gl", "Neck" if i == 0 else "Neck2", tip_role="bd", cut=0.42)
    # Flügel aus Nadelbündeln
    nr = norm((0.72, 0.5, 0.25))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    for sd, s in SIDES:
        Sh, W = (0.75, 1.35, 3.3), (0.6, 2.5, 3.95)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", mirror(Sh, s)), d.joint(jt, jw, mirror(W, s))
        d.beam(f"wa{sd}", mirror(Sh, s), mirror(W, s), 0.5, 0.5, "gd", jw, extend=0.3)
        d.box(f"wh{sd}", (0.66, 0.7, 0.66), mirror(vadd(W, vmul(nr, 0.06)), s), "gd", jt, rot=rot(roll(-30 * s), pitch(45)))
        for i in range(6):
            t = i / 5
            v = fit((-0.25 - 0.4 * t, 0.45 + 0.75 * t, 1.0 - 1.25 * t))
            p = vadd(W, vmul(nr, 0.03 * i))
            L = (3.0, 3.3, 3.3, 3.0, 2.6, 2.1)[i]
            m = vadd(p, vmul(v, L * 0.62))
            n = mirror(nr, s)
            plate(d, f"wn{sd}{i}", mirror(vadd(p, vmul(v, 0.1)), s), mirror(m, s), 0.5, 0.26, n, "gl" if i % 2 == 0 else "g", jt)
            blade(d, f"wt{sd}{i}", mirror(vadd(m, vmul(v, -0.02)), s), mirror(vadd(p, vmul(v, L)), s), 0.5, n, 0.26, "bd", jt)
        # Hinterbeine: Füsse nach vorne gestreckt
        H, K, F = (mirror(p, s) for p in ((-0.35, 1.3, 1.05), (0.95, 1.7, 1.6), (1.35, 1.7, 0.3)))
        a, b = f"LegUpper{sd}", f"Foot{sd}"
        d.joint(a, "Body", H), d.joint(b, a, F)
        d.beam(f"lt{sd}", H, K, 0.95, 1.2, "g", a, extend=0.3), gem(d, f"lg{sd}", vadd(vlerp(H, K, 0.55), (0, 0.5 * s, 0)), (1, 0, 0.45), (0, 1, 0), 0.8, 0.16, "gl", a), d.beam(f"ls{sd}", K, F, 0.7, 0.75, "g", a, up=(1, 0, 0), extend=0.2)
        d.box(f"lf{sd}", (1.25, 0.85, 0.42), vadd(F, (0.4, 0, -0.08)), "gd", b)
        for i in range(3):
            d.spike(f"lc{sd}{i}", 0.26, 0.55, vadd(F, (1.0, (i - 1) * 0.27, -0.12)), (1, (i - 1) * 0.15, -0.1), "b", b)
        # Arme halten den Bauch
        A, B2, C = (mirror(p, s) for p in ((1.05, 0.95, 2.6), (1.7, 1.25, 2.0), (2.35, 0.6, 2.05)))
        j = f"ArmUpper{sd}"
        d.joint(j, "Body", A)
        d.beam(f"au{sd}", A, B2, 0.5, 0.55, "g", j, extend=0.2), d.beam(f"al{sd}", B2, C, 0.42, 0.44, "gd", j, extend=0.2)
        for i in range(3):
            d.spike(f"ac{sd}{i}", 0.17, 0.42, vadd(C, (0.05, 0, 0.12 - 0.14 * i)), (0.7, -0.7 * s, -0.1), "b", j)
    # Schwanz rollt sich rechts um den Leib
    T = smooth([(-2.3, 0, 0.9), (-2.7, -1.3, 0.6), (-1.6, -2.4, 0.45), (0.1, -2.75, 0.4), (1.6, -2.6, 0.38), (2.6, -1.9, 0.4)], 7)
    J = ["Tail1"] * 2 + ["Tail2"] * 3 + ["Tail3"] * 2
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2]), d.joint("Tail3", "Tail2", T[5])
    tube(d, "ta", T, [(q, q) for q in (0.95, 0.86, 0.76, 0.66, 0.56, 0.46, 0.36)], "g", J)
    crystal(d, "tz", T[-1], vsub(T[-1], T[-2]), 1.2, 0.4, "gl", "Tail3", tip_role="bd", cut=0.5)
    return finish(d, never=("ku", "hau", "qn", "qf", "wn", "wt", "wa", "bb", "ne", "lt", "ls", "ta"))

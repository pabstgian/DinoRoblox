"""Perlathan – Ei "Shell", Secret, Grösse 10. Majestätischer Seedrache aus Türkis, Koralle und Perlmutt.

Erkennungsmerkmal: Schwingen, die wie zwei riesige Jakobsmuscheln aufgefächert sind (gewölbter Rand, viele Rippen), und ein
Muschel-Fächerkamm hinter dem Kopf; in der Brust sitzt die grosse Perle. Langer Leib in Wellen am Boden, Vorderleib hoch
aufgerichtet, zwei Krallenflossen, am Schwanz eine Doppelflosse.
Gelenke zusätzlich: Wing/WingTip, FlipperFront L/R (Krallenflossen), Crest (Fächerkamm, am Head), Pearl, Neck..Neck3, Tail1..4, FlukeL/R.
"""
from dragons._bausteine import *

PAL = palette(
    (0.13, 0.70, 0.76),            # g   Lagunen-Türkis
    light=(1.0, 0.56, 0.52),       # gl  Koralle hell
    dark=(0.05, 0.48, 0.60),       # gd  tiefes Türkis
    darker=(0.04, 0.27, 0.40),     # gdd Meeresgrund
    belly=(1.0, 0.90, 0.90),       # b   Perlmutt
    belly_dark=(0.96, 0.34, 0.40), # bd  Koralle kräftig
    mouth=(0.98, 0.46, 0.52),
    eye=(1.0, 0.90, 0.74),         # am  Perlglanz (leuchtet)
)


def prof(*st):
    """Körperdicke: Stützstellen (u, Breite, Höhe), dazwischen linear."""
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = max(0, (u - a) / (b - a))
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def muschel(d, name, c, A, R0, roles, rib_role, jt, th, rw, bulge=-0.12, rim=None):
    """Muschelfächer: Rippen von c zu den Punkten R0, dazwischen Felder mit gewölbtem Rand. A = Funktion für Spiegelung."""
    for i, t in enumerate(R0):
        d.beam(f"{name}r{i}", A(c), A(vlerp(c, t, 1.02)), rw, rw, rib_role, jt, extend=0.02)
    for i in range(len(R0) - 1):
        a, b = R0[i], R0[i + 1]
        m = vlerp(vlerp(a, b, 0.5), c, bulge)
        r = roles[i % len(roles)]
        tri(d, f"{name}m{i}", A(c), A(a), A(b), th, r, jt)
        tri(d, f"{name}n{i}", A(a), A(m), A(b), th, rim or r, jt)


def build():
    d = Dino("Perlathan", PAL, "MarineReptile", 0.51)
    P = smooth([(-9.0, 0.6, 2.6), (-7.9, 1.0, 1.0), (-6.2, 0.9, 0.62), (-4.4, -0.75, 0.72), (-2.6, -0.5, 1.0), (-0.9, 0, 2.0), (0.45, 0, 3.6),
                (1.0, 0, 5.4), (0.75, 0, 7.2), (0.95, 0, 8.8), (1.9, 0, 9.6)], 16)
    S = serpent(d, P, prof((0, 0.4, 0.4), (0.3, 1.05, 1.0), (0.48, 1.6, 1.55), (0.6, 2.05, 2.05), (0.72, 1.3, 1.35), (0.85, 0.98, 1.0), (1, 0.86, 0.88)),
                body=(0.4, 0.66), tails=4, necks=3, ring=None, fin="gl", fin_h=0.5, fin_every=2, belly="b", extend=0.36)
    k = dhead(d, vadd(P[-1], (0.1, 0, -0.26)), pitch(-8), 1.65, parent=S[-1]["j"], jaw_open=15, skull=(0.98, 0.84, 0.62), snout=(1.15, 0.54, 0.33),
              bridge=0.75, taper=0.72, nose="flat", brow=16, eye=1.2, upper=3, lower=1, fang=1.2, cheek=False, top="gd", lip="gl", under="b")
    # Muschel-Fächerkamm
    jc = d.joint("Crest", "Head", k.p((-0.3, 0, 0.3)))
    R = []
    for a in range(-15, 196, 35):
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        R.append(k.p((-0.75 - 0.1 * abs(ca), 1.75 * ca, 0.3 + 1.75 * sa)))
    muschel(d, "cr", k.p((-0.28, 0, 0.3)), lambda q: q, R, ("gl", "bd"), "b", jc, 0.16, 0.17, -0.13)
    for sd, s in SIDES:                                          # kurze Perlmutt-Hörner vor dem Kamm
        k.horn(f"ho{sd}", (0.02, s * 0.27, 0.58), (-0.55, s * 0.25, 0.85), 1.15, 0.2, 2, -14, (0, 1, 0), "b", "am")
    # Muschelschwingen
    SH, E, W = (0.3, 0.95, 4.7), (-0.5, 2.3, 5.9), (-0.2, 3.5, 7.0)
    u = norm((-0.5, 0.87, 0))
    Rw = []
    for r, a in ((5.3, 96), (5.9, 68), (6.1, 40), (5.8, 12), (5.0, -17), (3.9, -48)):
        Rw.append(vadd(W, vadd(vmul(u, r * math.cos(math.radians(a))), (0, 0, r * math.sin(math.radians(a))))))
    Ro = (-1.1, 0.7, 3.2)
    for sd, s in SIDES:
        A = lambda q: mirror(q, s)  # noqa: E731, B023
        jw, jt = d.joint(f"Wing{sd}", "Body", A(SH)), d.joint(f"WingTip{sd}", f"Wing{sd}", A(W))
        d.beam(f"wa{sd}", A(SH), A(E), 0.6, 0.6, "g", jw, extend=0.3)
        d.beam(f"wf{sd}", A(E), A(W), 0.48, 0.48, "g", jw, extend=0.25)
        d.box(f"wk{sd}", (0.72,) * 3, A(W), "gd", jt, rot=rot(roll(30 * s), pitch(30)))
        d.spike(f"wc{sd}", 0.3, 0.95, A(vadd(W, (0.15, 0, 0.2))), A((0.9, 0.1, 0.7)), "b", jt)
        muschel(d, f"wm{sd}", W, A, Rw, ("gl", "bd"), "b", jt, 0.1, 0.21, -0.13, rim="b")
        tri(d, f"wx{sd}", A(W), A(Rw[-1]), A(E), 0.1, "gd", jw)
        tri(d, f"wy{sd}", A(E), A(Rw[-1]), A(Ro), 0.1, "gd", jw)
        tri(d, f"wz{sd}", A(E), A(Ro), A(SH), 0.1, "gd", jw)
        # Krallenflossen
        H, K, F = A((0.75, 0.95, 3.3)), A((0.7, 1.7, 2.1)), A((1.75, 1.95, 1.25))
        jf = d.joint(f"FlipperFront{sd}", "Body", H)
        d.beam(f"fa{sd}", H, K, 0.72, 0.95, "g", jf, up=(1, 0, 0), extend=0.25)
        d.beam(f"fb{sd}", K, F, 0.55, 0.6, "gd", jf, extend=0.25)
        for i in range(3):
            y = (i - 1) * 0.3
            d.spike(f"fk{sd}{i}", 0.28, 0.8, vadd(F, (0.1, y, -0.05)), (1, y * 1.2, -0.5), "b", jf)
    # Perle in der Brust, von einer kleinen Muschelfassung gehalten
    q = [x for x in S if x["j"] == "Body"][-1]
    z = vmul(q["z"], -1)
    c = vadd(q["c"], vmul(z, q["h"] * 0.52))
    jp = d.joint("Pearl", "Body", c)
    for i in range(5):
        a = math.radians(-60 + 75 * i - 90)
        o = vadd(vmul(q["y"], math.cos(a)), vmul(q["x"], math.sin(a)))
        blade(d, f"pf{i}", vadd(c, vmul(o, 0.35)), vadd(vadd(c, vmul(o, 1.3)), vmul(z, 0.3)), 0.95, z, 0.16, "bd", jp)
    ball(d, "pe", vadd(c, vmul(z, 0.35)), 0.74, "am", jp)
    # Doppelflosse am Schwanz
    e = P[0]
    for sd, s in SIDES:
        jf = d.joint(f"Fluke{sd}", S[0]["j"], e)
        R = [vadd(e, v) for v in ((0.35, 0.5 * s, 2.3), (-0.8, 1.9 * s, 2.5), (-1.9, 2.5 * s, 1.5), (-2.0, 1.4 * s, 0.35))]
        muschel(d, f"fl{sd}", vadd(e, (0.1, 0, -0.2)), lambda x: x, R, ("gl", "bd"), "b", jf, 0.12, 0.16, -0.1)
    for x in d.parts:                                            # DinoArt malt auf Rumpfteile namens s<Zahl>
        if x.joint == "Body" and x.name[:1] == "s" and x.name[1:].isdigit():
            x.name = "rumpf" + x.name[1:]
    return finish(d, never=("sb", "wm", "wa", "wf", "cr", "pe", "fl"))

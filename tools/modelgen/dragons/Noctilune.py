"""Noctilune – Kristall-Insel, Epic, Grösse 5. Nachtwyvern mit riesigen Mondaugen.

Erkennungsmerkmal: zwei grosse runde Vollmond-Augen, die nach vorne schauen, unter V-Brauen und geschwungenen Hörnern;
dahinter hoch aufgestellte runde Flughaut-Flügel. Von der Eule bleiben Augen, aufrechte Haltung und Federkragen.
Der Kopf dreht sich um Head (Drehpunkt mittig im Hals).
"""
from dragons._bausteine import *

PAL = palette(
    (0.30, 0.36, 0.76),            # g   Nachtblau
    light=(0.64, 0.72, 1.0),       # gl  Mondblau (Flughaut)
    dark=(0.19, 0.22, 0.54),       # gd  tiefes Blau
    darker=(0.09, 0.10, 0.28),     # gdd
    belly=(0.93, 0.94, 1.0),       # b   Mondweiss
    belly_dark=(0.70, 0.75, 0.96), # bd
    mouth=(0.92, 0.46, 0.60),
    eye=(1.0, 0.86, 0.30),         # am  Vollmond
)


def at(q, dx, dy, dz):
    """Punkt am Körperstück q (serpent): dx vorwärts, dy links, dz zum Rücken."""
    return vadd(q["c"], vadd(vmul(q["x"], dx), vadd(vmul(q["y"], dy), vmul(q["z"], dz))))


def prof(*st):
    """Körperdicke: Stützstellen (u, Breite, Höhe), dazwischen linear."""
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def sichel(d, name, c, u, v, r, w, a0, a1, n, th, role, j="Body", mat=None):
    """Flache Mondsichel: Aussenradius r, grösste Breite w, Winkel a0..a1 in der Ebene u/v, n Streifen + 2 Spitzen."""
    nr = cross(u, v)
    A = [math.radians(a0 + (a1 - a0) * i / (n + 2)) for i in range(n + 3)]

    def pt(a, q):
        return vadd(c, vadd(vmul(u, q * math.cos(a)), vmul(v, q * math.sin(a))))
    for i in range(1, n + 1):
        q = w * math.sin(math.pi * (i + 0.5) / (n + 2)) ** 0.7
        a, b = pt(A[i], r - q / 2), pt(A[i + 1], r - q / 2)
        e = vmul(norm(vsub(b, a)), q * 0.14)
        plate(d, f"{name}{i}", vsub(a, e), vadd(b, e), q, th, nr, role, j, mat=mat)
    q = w * math.sin(math.pi * 1.5 / (n + 2)) ** 0.7 * 0.95
    for nm, i, t in (("x", 1, 0), ("y", n + 1, n + 2)):
        blade(d, name + nm, pt(A[i], r - q / 2), pt(A[t], r), q, nr, th * 0.95, role, j, mat=mat)


def build():
    d = Dino("Noctilune", PAL, "Avian", 0.86)
    # aufrechter Rumpf, langer Drachenschwanz
    P = smooth([(-4.3, 0, 1.75), (-3.4, 0, 0.95), (-2.3, 0, 0.85), (-1.2, 0, 1.35), (-0.45, 0, 2.2), (-0.05, 0, 3.0), (0.1, 0, 3.55)], 9)
    S = serpent(d, P, prof((0, 0.24, 0.24), (0.35, 0.55, 0.5), (0.6, 1.35, 1.25), (0.8, 1.5, 1.3), (0.92, 1.05, 1.0), (1, 0.9, 0.9)),
                body=(0.5, 0.86), tails=3, necks=1, ring=None, fin="gdd", fin_h=0.34)
    q = S[0]
    sichel(d, "ts", vadd(P[0], (-0.42, 0, 0.36)), norm((0.75, 0, -0.65)), norm((0.65, 0, 0.75)), 0.62, 0.3, -115, 115, 3, 0.15, "am", q["j"])
    mane(d, "kr", vadd(P[-1], (0, 0, -0.15)), (0.1, 0, 1), (1, 0, 0), 0.42, 0.85, 6, 0.8, ("gl", "bd"), "Neck", back=0.8, th=0.1)
    k = dhead(d, (0.1, 0, 3.6), pitch(-4), 1.2, parent="Neck", jaw_open=14, skull=(0.95, 1.2, 0.95), snout=(0.85, 0.56, 0.34),
              bridge=0.75, taper=0.78, nose="bump", brow=None, upper=3, lower=1, fang=1.2, cheek=False, lip="bd", pivot=(0.1, 0, 3.4))
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    for sd, s in SIDES:
        # Mondauge: helle Fassung, Vollmond, Pupille; leicht nach aussen gedreht
        f = Frame(k.p((0.62, s * 0.42, 0.62)), mmul(k.f.r, yaw(26 * s)))
        for i in range(4):
            d.box(f"fa{sd}{i}", (0.3, 1.1, 0.455), (0, 0, 0), "b", "Head", roll(45 * i), f)
            d.box(f"ir{sd}{i}", (0.3, 0.86, 0.356), (0.07, 0, 0), "am", "Head", roll(45 * i), f)
            d.box(f"pp{sd}{i}", (0.3, 0.42, 0.174), (0.11, -0.05 * s, 0), "k", "Head", roll(45 * i), f)
        d.box(f"sh{sd}", (0.3, 0.13, 0.13), (0.135, 0.06, 0.13), "w", "Head", IDENT, f)
        d.box(f"bw{sd}", (0.56, 1.15, 0.26), (0.08, 0.02 * s, 0.52), "gd", "Head", roll(22 * s), f)
        k.horn(f"ho{sd}", (0.05, s * 0.42, 0.92), (-0.5, s * 0.75, 0.75), 1.6, 0.3, 3, -26 * s, (1, 0, 0), "gd", "b")
    bat_wing(d, (-0.45, 0.6, 2.75), (-0.7, 1.55, 3.9), (-0.5, 2.2, 5.0), [(-1.0, 3.6, 5.9), (-1.35, 4.3, 4.4), (-1.5, 3.9, 2.9), (-1.4, 2.6, 2.0)],
             (-1.0, 0.55, 1.7), bone=0.19, sag=0.16, membrane="gl", membrane2="bd", bone_role="g", finger_role="gd", inner_sag=0.15)
    sichel(d, "mo", at(S[6], 0.2, 0, -0.76), (0, 1, 0), norm((-0.4, 0, 0.9)), 0.42, 0.22, 170, 370, 3, 0.12, "am")
    for sd, s in SIDES:
        stump_leg(d, sd, s, (-0.35, 0.55, 1.5), (0.0, 0.68, 0.85), (-0.2, 0.68, 0.15), 0.62, dark="gd", nail="b", claw=0.36, foot=1.1)
    return finish(d, never=("hbw", "wm"))

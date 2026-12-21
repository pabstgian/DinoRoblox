"""Selendrake – Kristall-Insel, Legendary, Grösse 8. Stolzer Silberdrache auf 4 Beinen.

Erkennungsmerkmal: jeder Flügel ist eine riesige Mondsichel (Silberklinge aussen, saphirblaue Haut innen), dazu Sichelhörner,
hoch getragener Hals und leuchtende Mondkrater auf Brust und Flanken.
"""
from dragons._bausteine import *

PAL = palette(
    (0.76, 0.81, 0.92),            # g   Silber
    light=(0.97, 0.98, 1.0),       # gl  Mondweiss
    dark=(0.22, 0.36, 0.74),       # gd  Saphir
    darker=(0.12, 0.17, 0.42),     # gdd
    belly=(0.95, 0.90, 0.98),      # b   Perle
    belly_dark=(0.50, 0.58, 0.78), # bd  Stahl
    mouth=(0.88, 0.40, 0.58),
    eye=(0.42, 0.95, 1.0),         # am  kaltes Mondlicht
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


def disc(d, name, c, nr, R, th, role, j="Body", n=4, mat=None):
    """Achteck-Scheibe aus n Streifen. Rückgabe: die zwei Achsen der Scheibe."""
    nr = norm(nr)
    u = norm(cross(nr, (0, 0, 1) if abs(nr[2]) < 0.9 else (1, 0, 0)))
    v = cross(nr, u)
    for i in range(n):
        a = math.pi * i / n
        w = vadd(vmul(u, math.cos(a) * R), vmul(v, math.sin(a) * R))
        plate(d, f"{name}{i}", vsub(c, w), vadd(c, w), 2 * R * math.tan(math.pi / 2 / n), th, nr, role, j, mat=mat)
    return u, v


def build():
    d = Dino("Selendrake", PAL, "Sauropod", 1.12)
    P = smooth([(-6.0, 0, 2.3), (-5.0, 0, 1.2), (-3.6, 0, 1.3), (-2.2, 0, 2.3), (-0.8, 0, 2.65), (0.7, 0, 2.75), (1.75, 0, 3.5),
                (1.75, 0, 4.7), (2.2, 0, 5.6)], 14)
    S = serpent(d, P, prof((0, 0.24, 0.24), (0.3, 0.68, 0.66), (0.45, 1.35, 1.25), (0.62, 1.45, 1.45), (0.74, 1.0, 1.1), (1, 0.6, 0.62)),
                body=(0.42, 0.68), tails=3, necks=3, ring=None, fin="gd", fin_h=0.4)
    for i, q in enumerate(S):                                           # Silberschuppen an den Seiten
        if i in (3, 5, 7):
            for sd, s in SIDES:
                gem(d, f"su{i}{sd}", at(q, 0.05, s * (q["w"] * 0.5 + 0.02), q["h"] * 0.12), q["x"], q["y"], q["h"] * 0.55, 0.1, "gl", q["j"])
    # Schwanzspitze: Sichel
    sichel(d, "ts", vadd(P[0], (-0.62, 0, 0.62)), norm((0.7, 0, -0.7)), norm((0.7, 0, 0.7)), 0.95, 0.46, -120, 120, 4, 0.18, "gl", S[0]["j"])
    k = dhead(d, vadd(P[-1], (0.12, 0, -0.12)), pitch(-8), 1.25, parent=S[-1]["j"], jaw_open=17, skull=(1.0, 0.86, 0.66),
              snout=(1.05, 0.58, 0.36), bridge=0.6, taper=0.82, brow=18, upper=3, lower=2, fang=1.2, top="bd", lip="gd", socket="gdd")
    k.box("st", (0.24, 0.24, 0.08), (0.7, 0, 0.6), "am", r=rot(pitch(-24), yaw(45)))
    for sd, s in SIDES:
        # Sichelhorn: aus der Schläfe, Bogen nach hinten oben und wieder nach vorne
        sichel(d, f"si{sd}", k.p((-0.05, s * 0.52, 1.25)), k.dir((1, 0, 0)), k.dir(norm((0, s * 0.35, 1))), 0.78 * 1.25, 0.42, 75, 288, 4, 0.2,
               "gl", "Head")
        k.blade(f"oh{sd}", (-0.2, s * 0.42, 0.35), (-0.95, s * 1.0, 0.3), 0.42, (0.3, 0, 1), 0.1, "gd")
        for i, x in enumerate((0.05,)):
            k.blade(f"kb{sd}{i}", (x, s * 0.36, -0.12), (x - 0.35, s * 0.55, -0.6), 0.26, (0, 1, 0), 0.1, "bd", jaw=True)
    # Mondkrater: Brust und Flanken
    for i, (q, r) in enumerate(((S[9], 0.42), (S[11], 0.26))):
        disc(d, f"ka{i}", at(q, 0.12, 0, -q["h"] / 2 - 0.06), q["z"], r, 0.14, "bd", q["j"])
        disc(d, f"kb{i}", at(q, 0.12, 0, -q["h"] / 2 - 0.1), q["z"], r * 0.62, 0.14, "am", q["j"], n=2)
    for sd, s in SIDES:
        q = S[8]
        disc(d, f"kc{sd}", at(q, 0.25, s * (q["w"] / 2 + 0.02), 0.1), (0, 1, 0), 0.4, 0.14, "bd", q["j"])
        disc(d, f"kd{sd}", at(q, 0.25, s * (q["w"] / 2 + 0.06), 0.1), (0, 1, 0), 0.24, 0.14, "am", q["j"], n=2)
    # Sichelflügel
    for sd, s in SIDES:
        A, B = (0.35, 0.6 * s, 3.15), (0.25, 1.35 * s, 4.1)
        j, t = d.joint(f"Wing{sd}", "Body", A), d.joint(f"WingTip{sd}", f"Wing{sd}", B)
        d.beam(f"wa{sd}", A, B, 0.42, 0.42, "g", j, extend=0.3)
        v = norm((-0.25, 0.75 * s, 0.85))                                # Hochachse der Sichel (nach aussen oben)
        u = norm(vsub((1, 0.18 * s, 0), vmul(v, dot((1, 0.18 * s, 0), v))))
        c = vadd(B, vadd(vmul(u, -2.15), vmul(v, 1.0)))
        sichel(d, f"wm{sd}", vadd(c, vmul(u, -0.32)), u, v, 2.35, 1.35, -88, 98, 5, 0.08, "gd", t)
        sichel(d, f"wk{sd}", c, u, v, 2.6, 0.72, -92, 104, 7, 0.2, "gl", t)
        for i, a in enumerate((-22, 32)):                        # Rippen
            a = math.radians(a)
            o = vadd(vmul(u, math.cos(a)), vmul(v, math.sin(a)))
            p, e = vadd(c, vmul(o, 2.1)), vadd(vadd(c, vmul(u, -0.3)), vmul(o, 1.0))
            d.beam(f"wr{sd}{i}", p, e, 0.13, 0.13, "bd", t, up=cross(u, v))
        gem(d, f"wg{sd}", vadd(B, vmul(u, 0.05)), v, cross(u, v), 0.5, 0.5, "am", t)
    for sd, s in SIDES:
        e = 0.2 * s
        drake_leg(d, sd, s, (-1.6 - e, 0.72, 2.1), (-1.4 - e, 0.86, 1.15), (-1.75 - e, 0.86, 0.15), 0.84, dark="bd", nail="gdd")
        drake_leg(d, sd, s, (0.8 + e, 0.66, 2.2), (0.65 + e, 0.78, 1.15), (0.8 + e, 0.78, 0.15), 0.72,
                  names=("FrontUpper", "FrontLower", "FrontFoot"), pre="v", dark="bd", nail="gdd", front=True)
    return finish(d, never=("wk", "wm", "si", "ts"))

"""Starwhelp – Kristall-Insel, Rare, Grösse 3. Junger Sternendrache mitten im Sprung.

Erkennungsmerkmal: sonnengelber Körper in Sprunghaltung, nachtblaue Flügel mit leuchtenden Sternen und ein grosser Stern
an der Schwanzspitze.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.78, 0.24),             # g   Sterngelb
    light=(1.0, 0.92, 0.55),       # gl
    dark=(0.96, 0.50, 0.24),       # gd  Orange
    darker=(0.16, 0.17, 0.48),     # gdd Nachtblau
    belly=(1.0, 0.96, 0.84),       # b
    belly_dark=(0.28, 0.30, 0.74), # bd  Himmelblau dunkel
    mouth=(0.95, 0.45, 0.56),
    eye=(0.55, 1.0, 1.0),          # am  Sternenlicht
)


def prof(*st):
    """Körperdicke: Stützstellen (u, Breite, Höhe), dazwischen linear."""
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def star(d, name, c, nr, up, R, th, role, j="Body", n=5, mat=None):
    """Stern mit n Zacken (je 2 Keile) und Kern."""
    nr = norm(nr)
    v = norm(vsub(up, vmul(nr, dot(up, nr))))
    u = cross(v, nr)
    for i in range(n):
        a = math.radians(90 + 360 * i / n)
        o = vadd(vmul(u, math.cos(a)), vmul(v, math.sin(a)))
        blade(d, f"{name}{i}", vadd(c, vmul(o, R * 0.2)), vadd(c, vmul(o, R)), R * 0.62, nr, th, role, j, mat=mat)


def build():
    d = Dino("Starwhelp", PAL, "Ceratopsian", 0.7)
    P = smooth([(-3.7, 0, 2.7), (-3.2, 0, 1.75), (-2.3, 0, 1.45), (-1.3, 0, 1.75), (-0.2, 0, 2.35), (0.45, 0, 2.95), (0.8, 0, 3.45)], 9)
    S = serpent(d, P, prof((0, 0.22, 0.22), (0.35, 0.5, 0.48), (0.55, 1.0, 0.98), (0.78, 1.08, 1.05), (1, 0.72, 0.74)),
                body=(0.4, 0.84), tails=2, necks=1, ring=None, fin="gd", fin_h=0.36)
    v = norm(vsub(P[0], P[1]))
    star(d, "st", vadd(P[0], vmul(v, 0.55)), (0, 1, 0), v, 0.95, 0.3, "am", S[0]["j"])
    d.box("sk", (0.5, 0.34, 0.5), vadd(P[0], vmul(v, 0.55)), "am", S[0]["j"], rot=pitch(20))
    k = dhead(d, (0.85, 0, 3.35), pitch(6), 1.25, parent="Neck", jaw_open=17, skull=(0.88, 1.02, 0.8), snout=(0.62, 0.62, 0.36), bridge=0.75,
              taper=0.85, nose="bump", brow=None, eye=1.45, eye_x=0.22, eye_z=0.5, round_eye=True, upper=3, lower=0, tooth=0.1, fang=1.1,
              jaw=(0.92, 0.17), cheek=False, top="gd", socket="gdd")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.3, 0.76), (-0.75, s * 0.35, 0.65), 1.0, 0.24, 2, 20, (0, 1, 0), "gdd", "gl")
        k.blade(f"oh{sd}", (-0.15, s * 0.46, 0.4), (-0.75, s * 1.05, 0.5), 0.44, (0.4, 0, 1), 0.11, "gd")
        # Flügel mit Sternenhimmel
        A, B, C = (0.0, 0.4 * s, 2.85), (-0.35, 1.25 * s, 3.9), (-0.75, 2.05 * s, 4.95)
        E, F, G = (-2.0, 2.45 * s, 4.1), (-1.95, 1.55 * s, 2.95), (-1.0, 0.4 * s, 2.35)
        j, t = d.joint(f"Wing{sd}", "Body", A), d.joint(f"WingTip{sd}", f"Wing{sd}", B)
        d.beam(f"wa{sd}", A, B, 0.26, 0.26, "g", j, extend=0.15)
        d.beam(f"wb{sd}", B, C, 0.2, 0.2, "g", t, extend=0.15)
        d.beam(f"wc{sd}", B, E, 0.12, 0.12, "gd", t)
        d.beam(f"wd{sd}", B, F, 0.12, 0.12, "gd", t)
        tri(d, f"we{sd}", B, C, E, 0.09, "gdd", t)
        tri(d, f"wf{sd}", B, E, F, 0.09, "bd", t)
        tri(d, f"wg{sd}", B, F, G, 0.09, "gdd", j)
        tri(d, f"wh{sd}", A, B, G, 0.09, "gdd", j)
        n = norm(cross(vsub(C, B), vsub(E, B)))
        for i, (p, r, q) in enumerate(((C, E, 0.5), (E, F, 0.45), (F, G, 0.5))):
            c = vlerp(B, vlerp(p, r, q), 0.62)
            gem(d, f"wi{sd}{i}", c, (0, 0, 1), n, 0.42 - 0.07 * i, 0.2, "am", t if i < 2 else j)
        # Sprung: Hinterbeine gestreckt nach hinten, Vorderbeine nach vorne
        stump_leg(d, sd, s, (-1.25, 0.42, 1.65), (-1.55, 0.6, 1.0), (-2.05, 0.6, 0.35), 0.52, toes=2, dark="gd", knee=False, foot=1.15)
        stump_leg(d, sd, s, (0.15, 0.42, 2.15), (0.75, 0.58, 1.75), (1.35, 0.58, 1.65), 0.46, ("FrontUpper", "FrontLower", "FrontFoot"), toes=2,
                  dark="gd", pre="v", knee=False, foot=1.1)
    return finish(d)

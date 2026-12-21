"""Serafyr – Feuer-Insel, Legendary, Grösse 7. Festival-Drache in Rot und Gold, steigt in einer Spirale auf.

Erkennungsmerkmal: der Körper windet sich wie eine Feuersäule hoch, drei Paare kleiner Flügel, Kranz aus Flammen um den
Löwentanz-Kopf. Gelenke: Tail1..4, Neck, Neck2, Flügelpaare WingFrontL/R, WingMidL/R, WingBackL/R.
"""
from dragons._bausteine import *

PAL = palette(
    (0.90, 0.16, 0.13),            # g   Festrot
    light=(1.0, 0.78, 0.22),       # gl  Gold hell
    dark=(0.70, 0.07, 0.12),       # gd  Karmin
    darker=(0.40, 0.04, 0.10),     # gdd
    belly=(1.0, 0.93, 0.72),       # b   Seide creme
    belly_dark=(0.95, 0.60, 0.12), # bd  Gold dunkel
    mouth=(1.0, 0.46, 0.10),       # p   Flammenorange
    mouth_dark=(0.55, 0.05, 0.08),
    eye=(1.0, 0.90, 0.40),
)


def at(q, dx, dy, dz):
    """Punkt am Schlangenstück q (vor, links, oben)."""
    return vadd(q["c"], vadd(vmul(q["x"], dx), vadd(vmul(q["y"], dy), vmul(q["z"], dz))))


def build():
    d = Dino("Serafyr", PAL, "Other", 1.0)
    # Spirale: unten weit, oben eng, dann biegt der Hals nach vorne
    C = []
    for i in range(12):
        t = i / 11
        a = math.radians(-250 + 505 * t)
        r = 2.5 - 0.95 * t
        C.append((r * math.cos(a) * 1.0 - 0.3, r * math.sin(a), 0.75 + 4.3 * t ** 1.1))
    C += [(0.35, -1.05, 5.5), (1.25, -0.25, 6.2), (1.95, 0, 6.85)]
    P = smooth(C, 21)
    S = serpent(d, P, lambda u: (0.36 + 0.62 * min(1, u * 1.9) ** 0.8, 0.36 + 0.62 * min(1, u * 1.9) ** 0.8),
                body=(0.45, 0.72), tails=4, necks=2, fin="gl", fin_h=0.45, fin_every=2, ring="bd", side=None)
    # Schwanzflamme
    v = norm(vsub(P[0], P[1]))
    for i, (a, L) in enumerate(((0, 1.7), (30, 1.25), (-30, 1.25), (58, 0.8), (-58, 0.8))):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        w = norm(vadd(vmul(v, c), (0, 0, s)))
        blade(d, f"qu{i}", vadd(P[0], vmul(v, -0.1)), vadd(P[0], vmul(w, L)), 0.5, norm(cross(v, (0, 0, 1))), 0.16,
              ("am", "p", "p", "gl", "gl")[i], S[0]["j"])
    # Kopf
    N = P[-1]
    k = dhead(d, vadd(N, (0.3, 0, -0.1)), pitch(-2), 1.5, parent=S[-1]["j"], jaw_open=22, skull=(0.95, 1.05, 0.74),
              snout=(0.85, 0.84, 0.42), bridge=0.7, taper=0.95, nose=None, brow=None, eye=1.4, eye_z=0.6, round_eye=True,
              upper=4, lower=2, fang=1.5, jaw=(0.94, 0.24), lip="gl", cheek=False, top="gd")
    xe = k.a["xe"]
    k.box("nz", (0.32, 0.6, 0.32), (xe - 0.12, 0, 0.52), "gl")
    k.blade("sm", (0.42, 0, 0.72), (0.3, 0, 1.35), 0.4, (1, 0, 0.1), 0.16, "am")       # Stirnflamme
    for sd, s in SIDES:
        k.box(f"nf{sd}", (0.24, 0.22, 0.22), (xe - 0.14, s * 0.4, 0.42), "bd")
        k.box(f"bb{sd}", (0.66, 0.26, 0.18), (0.32, s * 0.42, 0.86), "gl", r=pitch(-16))
        antler(d, f"ge{sd}", k.p((-0.1, s * 0.3, 0.74)), (-0.7, 0.42 * s, 0.85), 1.75, 0.22, "bd", "gl", side=s)
        a = k.p((xe - 0.2, s * 0.45, 0.25))
        whisker(d, f"bt{sd}", smooth([a, vadd(a, (0.55, 0.6 * s, 0.3)), vadd(a, (0.35, 1.3 * s, 0.0)),
                                      vadd(a, (-0.4, 1.7 * s, -0.75)), vadd(a, (-0.6, 1.4 * s, -1.4))], 4), 0.15, "gl")
    # Flammenkranz: aussen rot-orange, innen leuchtend gold
    kc = k.p((-0.28, 0, 0.34))
    mane(d, "ma", kc, k.dir((1, 0, 0)), (0, 0, 1), 0.62, 1.95, 12, 0.7, ("p", "am"), "Head", back=0.55)
    mane(d, "mi", vadd(kc, (0.12, 0, 0)), k.dir((1, 0, 0)), (0, 0, 1), 0.6, 1.05, 8, 0.5, ("gl",), "Head", back=0.55, arc=(-30, 210))
    # drei Flügelpaare, nach aussen und oben gestellt
    for i, nm, L in ((18, "WingFront", 2.7), (13, "WingMid", 2.45), (8, "WingBack", 2.2)):
        q = S[i]
        for sd, s in SIDES:
            j = f"{nm}{sd}"
            y = norm((q["y"][0], q["y"][1], 0))
            f = norm((q["x"][0], q["x"][1], 0))
            A = at(q, 0.05, s * q["w"] * 0.42, q["h"] * 0.25)
            d.joint(j, q["j"], A)
            o = norm(vadd(vmul(y, s), (0, 0, 0.75)))
            nr = norm(cross(o, f))
            E = vadd(A, vmul(o, L * 0.5))
            d.beam(f"fa{i}{sd}", A, E, 0.2, 0.2, "bd", j, extend=0.15)
            for n, (bk, ln, w, r) in enumerate(((0.12, 1.0, 0.66, "gl"), (0.65, 0.88, 0.72, "p"), (1.35, 0.7, 0.72, "bd"))):
                dv = norm(vadd(o, vmul(f, -bk)))
                blade(d, f"fe{i}{sd}{n}", vadd(A, vmul(o, L * (0.36 - 0.1 * n))), vadd(vadd(A, vmul(o, L * (0.36 - 0.1 * n))), vmul(dv, L * ln * 0.85)),
                      w, nr, 0.12 - 0.02 * n, r, j)
    return finish(d, never=("ge", "ma", "fe", "fa", "bt"))

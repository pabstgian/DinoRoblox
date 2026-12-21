"""Fissuron – Feuer-Insel, Epic, Grösse 6. Langer geduckter Spaltendrache auf 4 Krallenbeinen.

Erkennungsmerkmal: niedriger langer Leib mit Lavaplatten und dunkler Kruste vom Nacken bis zur Schwanzspitze, glühende Risse an
den Flanken, zwei schmale gezackte Flügel aus Krustenschollen mit leuchtenden Spalten. Gelenke: Tail1..4, Neck, Neck2, Wing/WingTip.
"""
from dragons._bausteine import *

PAL = palette(
    (0.46, 0.20, 0.16),            # g   dunkles Rostbraun
    light=(1.0, 0.74, 0.26),       # gl  Bernstein
    dark=(0.27, 0.11, 0.12),       # gd  Kruste
    darker=(0.15, 0.08, 0.10),     # gdd
    belly=(1.0, 0.86, 0.52),       # b
    belly_dark=(0.86, 0.44, 0.14), # bd
    mouth=(0.95, 0.42, 0.30),
    eye=(1.0, 0.45, 0.06),         # am  Lava
)


def size(u):
    k = min(1, u * 2)
    v = max(0, u - 0.72) / 0.28
    return (0.45 + 1.2 * k) * (1 - 0.34 * v), (0.4 + 0.85 * k) * (1 - 0.18 * v)


def scholle(d, name, A, B, C, j):
    """Glühendes Dreieck mit kleinerer dunkler Krustenscholle darauf: rundum bleibt ein Lavarand sichtbar."""
    M = vmul(vadd(vadd(A, B), C), 1 / 3)
    tri(d, "fl" + name, A, B, C, 0.08, "am", j)
    a, b, c = (vlerp(M, p, 0.68) for p in (A, B, C))
    tri(d, "fk" + name, a, b, c, 0.2, "gdd", j)


def build():
    d = Dino("Fissuron", PAL, "Sprawler", 1.1)
    P = smooth([(-6.6, 1.0, 1.2), (-5.4, 0.1, 0.75), (-3.9, -0.45, 0.85), (-2.4, -0.05, 1.3), (-0.8, 0.05, 1.55), (0.8, 0, 1.7),
                (1.9, 0, 2.15), (2.7, 0, 2.95)], 11)
    S = serpent(d, P, size, body=(0.44, 0.74), tails=4, necks=2, ring=None, fin=None, belly="b", extend=0.12)
    for i, q in enumerate(S):
        w, h, L, at, j = q["w"], q["h"], q["L"], q["at"], q["j"]
        Rm = cols(q["x"], q["y"], q["z"])
        d.add(f"lp{i}", "box", (L * 0.8, w * 0.6, 0.18), at(0, 0, h / 2 + 0.02), Rm, "am", j)              # Lavaplatte
        d.spike(f"za{i}", 0.4, 0.3 + 0.6 * h, at(0, 0, h / 2 + 0.05), vadd(q["z"], vmul(q["x"], -0.75)), "gdd", j)
        for sd, s in SIDES:                                                                              # Krustenrand
            d.add(f"kr{i}{sd}", "box", (L * 0.84, w * 0.3, h * 0.46), at(0, s * w * 0.44, h * 0.34), Rm, "gd", j)
            if 3 <= i <= 7:                                                                              # Riss an der Flanke
                e = 0.18 * (1 if i % 2 else -1)
                d.beam(f"ri{i}{sd}", at(-L * 0.42, s * (w * 0.5 + 0.02), -0.08 * h - e), at(L * 0.42, s * (w * 0.5 + 0.02), -0.08 * h + e),
                       0.08, 0.12, "am", j, up=q["y"], extend=0.05)
    # vier kräftige, abgespreizte Beine
    for sd, s in SIDES:
        for x, nm, pre, fx in ((-1.75, ("LegUpper", "LegLower", "Foot"), "l", -1.7),
                               (0.95, ("FrontUpper", "FrontLower", "FrontFoot"), "v", 1.35)):
            stump_leg(d, sd, s, (x, 0.8, 1.35), ((x + fx) / 2 - 0.1, 1.75, 1.35), (fx, 1.95, 0.13), 0.74, nm, toes=3, claw=0.42,
                      pre=pre, nail="gl")
    # Schwanzspitze: Klinge aus Kruste mit glühendem Kern
    v = norm(vsub(P[0], P[1]))
    y = norm(cross((0, 0, 1), v))
    n = cross(v, y)
    blade(d, "sg", vadd(P[0], vmul(v, -0.1)), vadd(P[0], vmul(v, 1.5)), 0.66, n, 0.2, "am", S[0]["j"])
    for sd, s in SIDES:
        blade(d, f"sh{sd}", vadd(P[0], vmul(y, 0.15 * s)), vadd(P[0], vadd(vmul(v, 0.75), vmul(y, 0.75 * s))), 0.5, n, 0.28, "gdd", S[0]["j"])
    # schmale gezackte Flügel
    for sd, s in SIDES:
        A = [mirror(p, s) for p in ((0.75, 0.6, 2.05), (0.1, 1.35, 3.1), (0.15, 2.1, 4.1), (-0.6, 3.1, 5.2), (-1.9, 4.1, 6.1))]
        Q = [mirror(p, s) for p in ((-0.95, 0.75, 2.2), (-1.7, 1.75, 2.65), (-2.0, 2.55, 3.45), (-2.5, 3.4, 4.45))]
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", A[0]), d.joint(jt, jw, A[2])
        for i, (w, j) in enumerate(((0.36, jw), (0.3, jw), (0.24, jt), (0.17, jt))):
            d.beam(f"fa{sd}{i}", A[i], A[i + 1], w, w, "gd", j, extend=w * 0.5)
            scholle(d, f"{sd}{i}", A[i], A[i + 1], Q[i], j)
            if i:                                                          # Zwickel zwischen den Zacken
                tri(d, f"fz{sd}{i}", A[i], Q[i - 1], vlerp(A[i], Q[i], 0.72), 0.07, "bd", j)
        for i, w, j in ((2, 0.34, jt), (3, 0.26, jt)):
            d.spike(f"fd{sd}{i}", w, 0.8, A[i], (0.7, 0.25 * s, 0.7), "gl", j)
    # Kopf
    k = dhead(d, vadd(P[-1], (0.2, 0, -0.15)), pitch(4), 1.45, parent=S[-1]["j"], jaw_open=22, skull=(0.95, 1.05, 0.62),
              snout=(1.0, 0.72, 0.36), bridge=0.75, taper=0.8, nose="flat", brow=22, eye=1.1, eye_z=0.6, upper=4, lower=3,
              tooth=0.15, top="gd", cheek=False)
    k.box("lk", (0.5, 0.3, 0.08), (0.05, 0, 0.7), "am")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.34, 0.55), (-0.9, s * 0.4, 0.45), 1.6, 0.28, 3, 20, (0, 1, 0), "gdd", "gl", 0.5)
    return finish(d, never=("fl", "fk", "fz"))

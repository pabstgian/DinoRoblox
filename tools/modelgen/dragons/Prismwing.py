"""Prismwing – Kristall-Insel, Epic, Grösse 5. Schlanker Wyvern auf 2 Beinen, Flügel aus grossen Glasprismen.

Erkennungsmerkmal: statt Flughaut trägt jeder Flügel fünf riesige zweifarbige Prismen, durch die Lichtstrahlen laufen;
Dreieckskamm vom Kopf bis zum Schwanz. Gelenke: Wing/WingTip, Neck, Neck2, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.16, 0.46, 0.96),            # g   Kobaltblau
    light=(0.66, 0.94, 1.0),       # gl  Glas hell
    dark=(0.10, 0.27, 0.72),       # gd  Königsblau
    darker=(0.08, 0.13, 0.40),     # gdd
    belly=(0.94, 0.97, 1.0),       # b   Weiss
    belly_dark=(1.0, 0.52, 0.80),  # bd  Glas Rosa
    mouth=(0.95, 0.42, 0.60),
    eye=(0.86, 1.0, 0.42),         # am  Lichtstrahl
)


def prism(d, name, a, v, L, w, nrm, j, r1="gl", r2="bd", th=0.16):
    """Grosses Drachenviereck aus zwei verschiedenfarbigen Hälften mit Lichtstrahl in der Mitte. Gibt die Mitte zurück."""
    v = norm(v)
    nrm = norm(vsub(nrm, vmul(v, dot(nrm, v))))
    side = cross(nrm, v)
    e, m = vadd(a, vmul(v, L)), vadd(a, vmul(v, L * 0.62))
    tri(d, name + "u", a, e, vadd(m, vmul(side, w / 2)), th, r1, j)
    tri(d, name + "d", a, e, vadd(m, vmul(side, -w / 2)), th, r2, j)
    plate(d, name + "n", a, vadd(a, vmul(v, L * 0.93)), 0.1, th * 1.5, nrm, "am", j)
    return m


def build():
    d = Dino("Prismwing", PAL, "Avian", 0.72)
    P = [(-0.55, 0, 2.55), (0.25, 0, 2.85), (0.85, 0, 3.25)]
    d.joint("Body", "Root", (0, 0, 2.75))
    d.beam("bo0", P[0], P[1], 0.9, 0.95, "g", extend=0.3)
    d.beam("bo1", P[1], P[2], 1.1, 1.15, "g", extend=0.3)
    for i, (x, z, w) in enumerate(((1.12, 2.82, 0.72), (0.72, 2.45, 0.76), (0.2, 2.25, 0.66))):
        d.box(f"bu{i}", (0.44, w, 0.18), (x, 0, z), "b", rot=pitch((52, 32, 20)[i]))
    # S-Hals
    N = [(1.0, 0, 3.35), (1.5, 0, 3.95), (1.55, 0, 4.7), (1.95, 0, 5.3)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    tube(d, "ne", N, [(0.72, 0.74), (0.56, 0.58), (0.46, 0.48)], "g", ["Neck", "Neck2", "Neck2"], extend=0.2)
    for i in range(3):
        a, b = N[i], N[i + 1]
        n = norm(cross((0, 1, 0), vsub(b, a)))                  # zeigt nach vorne/unten
        d.beam(f"nu{i}", vadd(a, vmul(n, 0.34 - 0.05 * i)), vadd(b, vmul(n, 0.32 - 0.05 * i)), 0.4 - 0.05 * i, 0.14, "b", "Neck" if i == 0 else "Neck2",
               up=n)
    k = dhead(d, (2.08, 0, 5.18), pitch(-8), 1.0, parent="Neck2", jaw_open=15, skull=(0.95, 0.84, 0.62), snout=(1.15, 0.52, 0.32),
              bridge=0.6, taper=0.72, nose="bump", brow=20, eye=1.1, upper=4, lower=3, tooth=0.12, fang=1.6)
    # Dreieckskamm am Kopf, kurze Seitenhörner
    for i, (x, z, L, w) in enumerate(((0.35, 0.6, 0.7, 0.5), (0.0, 0.62, 1.15, 0.6), (-0.28, 0.5, 0.95, 0.5))):
        k.blade(f"km{i}", (x, 0, z), (x - 0.55 - 0.15 * i, 0, z + L * (0.9 - 0.25 * i)), w, (0, 1, 0), 0.14, "bd" if i % 2 else "gl")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.2, s * 0.36, 0.42), (-1, s * 0.5, 0.15), 1.1, 0.19, 2, 12, (0, -1, 0), role="b", tip_role="bd")
        k.blade(f"wk{sd}", (-0.05, s * 0.4, 0.1), (-0.5, s * 0.75, -0.12), 0.3, (0.3, 0, 1), 0.1, "gl")
    # Schwanz
    T = [(-0.8, 0, 2.5), (-1.7, 0, 2.05), (-2.7, 0, 1.75), (-3.7, 0, 1.75), (-4.6, 0, 2.1)]
    for i in range(4):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[i])
        w = 0.74 - 0.14 * i
        d.beam(f"ta{i}", T[i], T[i + 1], w, w, "g" if i % 2 == 0 else "gd", f"Tail{i + 1}", extend=0.14)
    prism(d, "tk", (-4.4, 0, 2.02), (-1, 0, 0.42), 1.9, 0.95, (0, 1, 0), "Tail4")
    # Dreieckskamm Rücken: Hals, Rumpf, Schwanz
    for i, (x, z, h, j) in enumerate(((1.28, 4.75, 0.45, "Neck2"), (1.12, 4.05, 0.5, "Neck"), (0.35, 3.5, 0.6, "Body"), (-0.3, 3.15, 0.55, "Body"),
                                      (-1.15, 2.65, 0.5, "Tail1"), (-2.1, 2.15, 0.45, "Tail2"), (-3.1, 1.95, 0.4, "Tail3"))):
        blade(d, f"rk{i}", (x, 0, z - 0.12), (x - 0.42, 0, z + h * 0.85), 0.55, (0, 1, 0), 0.13, "bd" if i % 2 else "gl", j)
    # Flügel: Armknochen + fünf Prismen
    for sd, s in SIDES:
        S, E, W = [mirror(p, s) for p in ((0.55, 0.5, 3.5), (0.05, 1.45, 4.35), (0.55, 2.35, 4.95))]
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", S), d.joint(jt, jw, W)
        d.beam(f"wa{sd}", S, E, 0.36, 0.38, "g", jw, extend=0.15)
        d.beam(f"wb{sd}", E, W, 0.28, 0.3, "gd", jw, extend=0.12)
        d.box(f"wk{sd}", (0.4, 0.4, 0.4), W, "gdd", jt, rot=rot(yaw(45), roll(35)))
        d.box(f"we{sd}", (0.42, 0.42, 0.42), E, "gdd", jw, rot=rot(yaw(45), roll(35)))
        n = (1, -0.25 * s, -0.35)
        M = []
        for i, (a, v, L, w, j) in enumerate(((W, (-0.05, 0.42, 1), 2.5, 0.85, jt), (W, (-0.3, 1, 0.5), 3.0, 0.95, jt), (W, (-0.45, 1, -0.3), 2.8, 0.95, jt),
                                             (E, (-0.6, 0.75, -0.55), 2.6, 0.9, jw), (E, (-0.8, 0.12, -0.55), 1.9, 0.75, jw))):
            r = ("gl", "bd") if i % 2 == 0 else ("bd", "gl")
            M.append(prism(d, f"wp{sd}{i}", a, mirror(v, s), L, w, n, j, *r))
        for i in range(4):                                      # Lichtstrahl springt von Prisma zu Prisma
            d.beam(f"wl{sd}{i}", M[i], M[i + 1], 0.09, 0.09, "am", jt if i < 2 else jw)
        d.spike(f"wc{sd}", 0.2, 0.6, W, (1, 0.15 * s, 0.25), "b", jt)
    # Vogelbeine
    for sd, s in SIDES:
        H, K, A, F = (-0.1, 0.45 * s, 2.55), (0.4, 0.6 * s, 1.65), (-0.25, 0.62 * s, 0.85), (0.02, 0.62 * s, 0.14)
        ju, jl, jf = f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
        d.beam(f"lt{sd}", H, K, 0.62, 0.75, "g", ju, extend=0.3)
        d.beam(f"ls{sd}", K, A, 0.38, 0.4, "g", jl, extend=0.15)
        blade(d, f"lk{sd}", vadd(K, (0.1, 0, -0.1)), vadd(K, (0.3, 0.05 * s, 0.5)), 0.36, (1, 0, 0), 0.12, "gl", jl)
        d.beam(f"lm{sd}", A, F, 0.28, 0.3, "gd", jf, extend=0.12)
        d.box(f"lf{sd}", (0.55, 0.52, 0.22), vadd(F, (0.12, 0, -0.02)), "gd", jf)
        for i in range(3):
            d.spike(f"lc{sd}{i}", 0.17, 0.42, vadd(F, (0.32, (i - 1) * 0.17, -0.01)), (1, (i - 1) * 0.3, -0.12), "b", jf)
    return finish(d, never=("w", "t", "l", "h"))

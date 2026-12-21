"""Helionox – Feuer-Insel, Mythic, Grösse 9. Fast nur Flügel: der ganze Drache ist eine aufgehende Sonne.

Erkennungsmerkmal: riesige Spannweite mit vielen Fingern wie Sonnenstrahlen, leuchtende Bahnen in der Flughaut und auf
jedem Flügel eine Sonne, dünner Körper, Strahlenkranz am Kopf. Gelenke: Neck, Neck2, Tail1..3, WingL/R, WingTipL/R.
"""
from dragons._bausteine import *

PAL = palette(
    (0.98, 0.66, 0.14),            # g   Sonnengold
    light=(1.0, 0.50, 0.12),       # gl  Flughaut orange
    dark=(0.74, 0.20, 0.08),       # gd  Finger rot
    darker=(0.38, 0.10, 0.08),     # gdd
    belly=(1.0, 0.94, 0.74),       # b
    belly_dark=(0.93, 0.33, 0.10), # bd  Flughaut rot
    mouth=(0.95, 0.35, 0.25), mouth_dark=(0.55, 0.10, 0.08),
    eye=(1.0, 0.88, 0.36),         # am  Sonnenlicht
)


def sun(d, name, c, n, u, r, j, rays=8):
    """Sonne auf der Flughaut: Achteck + Strahlen (von beiden Seiten sichtbar)."""
    n, v = norm(n), None
    u = norm(vsub(u, vmul(n, dot(u, n))))
    v = cross(n, u)
    for i, a in enumerate((0, 45)):
        ca, sa = math.cos(math.radians(a)), math.sin(math.radians(a))
        x = vadd(vmul(u, ca), vmul(v, sa))
        d.add(f"{name}c{i}", "box", (r * 1.5, r * 1.5, 0.2 - 0.02 * i), c, cols(x, cross(n, x), n), "am", j)
    d.add(f"{name}m", "box", (r * 0.7, r * 0.7, 0.28), c, cols(u, v, n), "b", j)
    for i in range(rays):
        a = math.radians(360 * i / rays + 22.5)
        o = vadd(vmul(u, math.cos(a)), vmul(v, math.sin(a)))
        blade(d, f"{name}r{i}", vadd(c, vmul(o, r * 0.92)), vadd(c, vmul(o, r * (2.0 if i % 2 else 1.65))), r * 0.55, n, 0.14, "g", j)


def build():
    d = Dino("Helionox", PAL, "Pterosaur", 0.75)
    d.joint("Body", "Root", (0, 0, 3.2))
    B = [(-1.3, 0, 2.95), (-0.4, 0, 3.1), (0.6, 0, 3.35), (1.3, 0, 3.6)]
    tube(d, "bo", B, [(0.72, 0.72), (0.98, 0.98), (0.94, 0.98)], "g", "Body")
    tube(d, "bu", [vadd(p, (0.08, 0, -0.46)) for p in B], [(0.4, 0.14), (0.56, 0.2), (0.56, 0.2)], "b", "Body")
    N = [B[-1], (1.9, 0, 4.15), (2.35, 0, 4.85), (2.85, 0, 5.3)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    tube(d, "ne", N, [(0.72, 0.74), (0.62, 0.64), (0.56, 0.58)], "g", ["Neck", "Neck2", "Neck2"])
    tube(d, "nu", [vadd(p, (0.22, 0, -0.24)) for p in N], [(0.4, 0.12), (0.34, 0.12), (0.3, 0.12)], "b", ["Neck", "Neck2", "Neck2"])
    # Kopf: schmal, mit Strahlenkranz
    k = dhead(d, vadd(N[-1], (0.1, 0, -0.12)), pitch(-10), 1.3, parent="Neck2", jaw_open=16, skull=(0.95, 0.78, 0.6),
              snout=(1.15, 0.46, 0.3), bridge=0.6, taper=0.75, brow=14, eye=1.1, upper=4, lower=3, top="gd", lip="b")
    kc = k.p((-0.25, 0, 0.42))
    X = k.dir((1, 0, 0))
    for i in range(9):                                            # Strahlenkranz (Fächer hinter dem Kopf)
        a = math.radians(-12 + 204 * i / 8)
        o = vadd(vmul((0, 1, 0), math.cos(a)), vmul(k.dir((0, 0, 1)), math.sin(a)))
        L = 1.55 if i % 2 == 0 else 1.05
        blade(d, f"st{i}", vadd(kc, vmul(o, 0.3)), vadd(kc, vadd(vmul(o, L), vmul(X, -0.35))), 0.4, X, 0.14, "g" if i % 2 == 0 else "am", "Head")
    # Schwanz mit Sonnenscheibe
    T = [(-1.2, 0, 2.95), (-2.3, 0, 2.6), (-3.4, 0, 2.45), (-4.5, 0, 2.6), (-5.4, 0, 3.0)]
    for i, n in enumerate(("Tail1", "Tail2", "Tail3")):
        d.joint(n, "Body" if i == 0 else f"Tail{i}", T[i])
    tube(d, "ta", T, [(0.58, 0.58), (0.46, 0.46), (0.35, 0.35), (0.25, 0.25)], "g", ["Tail1", "Tail2", "Tail3", "Tail3"])
    sun(d, "ts", (-5.75, 0, 3.15), (0, 1, 0), (1, 0, 0.4), 0.42, "Tail3")
    for i, (x, z, h, j) in enumerate(((-1.7, 3.0, 0.4, "Tail1"), (-2.8, 2.65, 0.35, "Tail2"), (-0.7, 3.4, 0.45, "Body"), (0.3, 3.7, 0.45, "Body"))):
        blade(d, f"za{i}", (x, 0, z), (x - 0.4, 0, z + h), 0.5, (0, 1, 0), 0.12, "gd", j)
    # Flügel: Finger wie Strahlen, abwechselnd leuchtende und farbige Bahnen
    bat_wing(d, (0.9, 0.35, 3.7), (0.6, 1.5, 4.5), (0.7, 2.6, 5.1),
             [(-0.95, 4.4, 8.9), (-0.65, 6.9, 8.4), (-0.2, 8.4, 6.8), (-0.15, 8.5, 4.9), (-0.2, 7.1, 3.2), (-0.1, 4.8, 2.5)],
             (-1.2, 0.3, 3.1), bone=0.24, th=0.06, sag=0.24, membrane="gl", membrane2="am", bone_role="g", finger_role="gd",
             claw="b", two=True, inner_sag=0.25)
    for q in d.parts:                                             # innere Bahn rot
        if q.name.startswith(("wmd", "wme", "wmf")):
            q.role = "bd"
    for sd, s in SIDES:
        W, a, b = (0.7, 2.6, 5.1), (-0.65, 6.9, 8.4), (-0.15, 8.5, 4.9)
        n = norm(cross(vsub(a, W), vsub(b, W)))
        c = vadd(vlerp(W, (-0.2, 8.4, 6.8), 0.52), (0, 0, 0))
        sun(d, f"so{sd}", mirror(c, s), mirror(n, s), (0, 1, 0), 0.78, f"WingTip{sd}")
        # kleine Füsse, an den Bauch gezogen
        d.beam(f"fu{sd}", (-0.7, 0.3 * s, 2.85), (-1.2, 0.42 * s, 2.45), 0.26, 0.28, "g", extend=0.1)
        d.box(f"fz{sd}", (0.42, 0.26, 0.16), (-1.15, 0.42 * s, 2.35), "gd")
        d.spike(f"fk{sd}", 0.14, 0.3, (-0.98, 0.42 * s, 2.33), (1, 0, -0.4), "w")
    return finish(d, keep=155, never=("st", "soLc", "soRc", "wm", "wf", "tsc", "tsm", "ne", "ta", "hjw", "hey", "hsk"))

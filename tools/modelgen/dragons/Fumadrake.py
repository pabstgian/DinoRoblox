"""Fumadrake – Feuer-Insel, Epic, Grösse 6. Kräftiger Vierbeiner mit weiten Flügeln und Schornsteinen als Rückenstacheln.

Erkennungsmerkmal: drei Backstein-Schlote auf dem Rücken, aus denen dicke Rauchballen steigen (Gelenke Smoke1..3).
"""
from dragons._bausteine import *

PAL = palette(
    (0.88, 0.62, 0.30),            # g   Ocker
    light=(0.92, 0.91, 0.94),      # gl  Rauch hell
    dark=(0.62, 0.27, 0.18),       # gd  Backstein
    darker=(0.27, 0.20, 0.23),     # gdd Russ
    belly=(1.0, 0.90, 0.68),       # b   Sand
    belly_dark=(0.72, 0.70, 0.76), # bd  Rauch dunkel
    mouth=(0.92, 0.40, 0.34),
    eye=(1.0, 0.60, 0.10),         # am  Glut
)


def build():
    d = Dino("Fumadrake", PAL, "Ceratopsian", 0.8)
    d.joint("Body", "Root", (-0.4, 0, 2.4))
    B = [(-2.75, 0, 2.3), (-1.2, 0, 2.35), (0.2, 0, 2.5), (1.2, 0, 2.85)]
    for i, (w, h) in enumerate(((1.35, 1.35), (1.45, 1.4), (1.6, 1.65))):
        d.beam(f"bo{i}", B[i], B[i + 1], w, h * 0.76, "g", extend=0.35)
        d.beam(f"bp{i}", B[i], B[i + 1], w * 0.72, h, "g", extend=0.3)
        d.beam(f"bu{i}", vadd(B[i], (0.05, 0, -h / 2)), vadd(B[i + 1], (0.0, 0, -h / 2)), w * 0.6, 0.18, "b")
    # Schlote
    for n, (x, z, h, w, a) in enumerate(((1.0, 3.2, 1.6, 0.64, 6), (-0.7, 2.95, 2.2, 0.72, -2), (-2.4, 2.8, 1.5, 0.6, -14))):
        f = Frame((x, 0, z), pitch(a))
        for i, (y0, hh, ww, r) in enumerate(((0.0, 0.4, 1.12, "gdd"), (0.32, h - 0.4, 0.9, "gd"), (h - 0.12, 0.26, 1.14, "gdd"))):
            d.box(f"so{n}{i}", (w * ww, w * ww, hh + 0.04), (0, 0, y0 + hh / 2), r, frame=f)
        d.box(f"sm{n}", (w * 0.95, w * 0.95, 0.09), (0, 0, 0.3 + (h - 0.3) * 0.5), "b", frame=f)    # Fugenring
        d.box(f"sg{n}", (w * 0.72, w * 0.72, 0.12), (0, 0, h + 0.15), "am", frame=f)
        j = f"Smoke{n + 1}"
        q = f.p((0, 0, h + 0.2))
        d.joint(j, "Body", q)
        for i, (dx, dy, dz, s) in enumerate(((0.0, 0, 0.22, 0.52), (-0.05, 0.08, 0.68, 0.72), (-0.2, -0.08, 1.22, 0.5))):
            d.box(f"ra{n}{i}", (s, s * 0.95, s * 0.9), vadd(q, (dx, dy, dz)), "bd" if i == 0 else "gl", j, rot=rot(yaw(25 * i + 15), pitch(18 * i), roll(12 * n)))

    # Hals und Kopf
    N = smooth([(1.1, 0, 2.95), (1.9, 0, 3.4), (2.3, 0, 4.2), (2.75, 0, 4.75)], 4)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    for i in range(4):
        w = 1.08 - 0.12 * i
        j = "Neck" if i < 2 else "Neck2"
        d.beam(f"ne{i}", N[i], N[i + 1], w, w, "g", j, extend=0.3)
        v = norm(vsub(N[i + 1], N[i]))
        o = cross(v, (0, 1, 0))
        o = o if o[0] > 0 else vmul(o, -1)
        d.beam(f"nb{i}", vadd(N[i], vmul(o, w * 0.5)), vadd(vlerp(N[i], N[i + 1], 0.86), vmul(o, w * 0.5)), w * 0.62, 0.16, "b", j)
        m = vadd(vlerp(N[i], N[i + 1], 0.5), vmul(o, -w * 0.42))
        blade(d, f"nz{i}", m, vadd(m, vadd(vmul(o, -0.6), vmul(v, -0.25))), 0.5, (0, 1, 0), 0.2, "gd", j)
    k = dhead(d, (2.95, 0, 4.55), pitch(-5), 1.45, parent="Neck2", jaw_open=18, skull=(0.95, 0.94, 0.7), snout=(0.95, 0.66, 0.42),
              bridge=0.62, taper=0.86, nose="bump", brow=20, eye=1.2, upper=4, lower=2, tooth=0.14, fang=1.4, jaw=(0.94, 0.22), lip="gd",
              top="gd", cheek=False)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.34, 0.62), (-0.8, s * 0.55, 0.55), 1.35, 0.32, 3, -22, (0, -1, 0), role="gdd", tip_role="b")
        k.blade(f"oh{sd}", (-0.15, s * 0.44, 0.42), (-0.7, s * 0.95, 0.35), 0.36, (0.3, 0, 1), 0.12, "gd")
    # weite Flügel
    bat_wing(d, (0.5, 0.75, 3.2), (0.0, 2.1, 4.5), (0.6, 3.4, 6.2), [(0.1, 6.6, 7.4), (-1.0, 6.4, 5.3), (-1.7, 4.6, 3.6)],
             (-1.5, 0.65, 2.7), bone=0.28, th=0.08, sag=0.28, membrane="gd", membrane2="gd", bone_role="g", finger_role="gdd", claw="w", pre="f")
    drake_legs4(d, -2.2, 0.75, 0.8, 2.1, 0.86, toes=3, knee=0.14, dark="gd", foot=1.05)
    # Schwanz mit Ziegelhammer
    T = smooth([(-2.8, 0, 2.35), (-3.9, 0, 1.75), (-5.0, 0, 1.4), (-6.0, 0, 1.9)], 5)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail2"]
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2])
    tube(d, "ta", T, [(1.0, 0.95), (0.82, 0.76), (0.64, 0.6), (0.48, 0.46), (0.36, 0.36)], "g", J)
    for i in range(4):
        a = vlerp(T[i], T[i + 1], 0.5)
        blade(d, f"tz{i}", vadd(a, (0.2, 0, 0.3 - 0.05 * i)), vadd(a, (-0.35, 0, 1.0 - 0.12 * i)), 0.55, (0, 1, 0), 0.2, "gd", J[i])
    e = vadd(T[-1], (-0.15, 0, 0.1))
    for i, v in enumerate(((-1, 0, 0.45), (-0.5, 1, 0.2), (-0.5, -1, 0.2))):
        blade(d, f"te{i}", e, vadd(e, vmul(norm(v), 1.0)), 0.5, cross(norm(v), (0.45, 0.1, 1)), 0.22, "gdd", "Tail2")
    return finish(d, never=("f", "so", "ra", "sg"))

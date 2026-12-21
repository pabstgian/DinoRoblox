"""Bergarok – Eis-Insel, Legendary, Grösse 8. Mächtiger Gletscherdrache auf vier Beinen mit Gipfelkamm.

Erkennungsmerkmal: der Rückenkamm ist eine kleine Bergkette aus Eisgipfeln mit Schneekappen, der höchste zwischen den
Schultern. Flügel aus facettiertem Eisglas mit Kristallspitzen, Stierhörner, Schwanzkeule aus Eis.
Gelenke: Iceberg (Hauptgipfel, löst sich beim Super), Wing/WingTip L/R, Neck, Neck2, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.80, 0.91, 1.0),             # g   Polarblau-weiss
    light=(0.55, 0.88, 1.0),       # gl  Gletschereis
    dark=(0.36, 0.70, 1.0),       # gd  Eis blau
    darker=(0.09, 0.22, 0.46),     # gdd Tiefeis
    belly=(1.0, 1.0, 1.0),         # b   Schnee
    belly_dark=(0.60, 0.74, 0.92), # bd  Bauchplatten
    mouth=(0.92, 0.42, 0.50),
    eye=(1.0, 0.72, 0.20),         # am  Bernstein
)


def peak(d, name, c, rx, ry, top, n, turn, snow, j, th=0.14):
    """Eisgipfel aus n Dreiecken, darauf eine gezackte Schneekappe (snow = Anteil der Höhe)."""
    ap = vadd(c, top)
    R = [vadd(c, (rx * math.cos(math.radians(turn + 360 * i / n)), ry * math.sin(math.radians(turn + 360 * i / n)), 0)) for i in range(n)]
    for i in range(n):
        tri(d, f"{name}{i}", R[i], R[(i + 1) % n], ap, th, "gl" if i % 2 else "gd", j)
    k = [vadd(vlerp(ap, q, snow * (1.0 if i % 2 else 0.7)), vmul(norm((q[0] - c[0], q[1] - c[1], 0.3)), 0.09)) for i, q in enumerate(R)]
    for i in range(n):
        tri(d, f"{name}s{i}", k[i], k[(i + 1) % n], vadd(ap, (0, 0, 0.1)), th, "b", j)


def plates(d, pre, sign, wide=1.14, thick=0.16):
    """Brust- und Kehlplatten breiter und dicker, damit sie die Kanten des Rumpfs schliessen (sign = Aussenseite in lokal z)."""
    for p in d.parts:
        if p.name[:2] == pre and p.name[2:].isdigit():
            p.size = (p.size[0] * 1.16, p.size[1] * wide, p.size[2] + thick)
            p.pos = vadd(p.pos, vmul((p.rot[0][2], p.rot[1][2], p.rot[2][2]), sign * 0.06))


def build():
    d = Dino("Bergarok", PAL, "Armored", 0.76)
    d.joint("Body", "Root", (-0.4, 0, 2.7))
    torso(d, [(-2.2, 0, 2.7), (-1.0, 0, 2.75), (0.7, 0, 3.1), (1.9, 0, 3.8)], [(1.95, 1.75), (1.65, 1.5), (2.35, 2.2), (1.5, 1.5)], n=5, belly="bd", keel=0.2)
    # Hals: kräftig, deutlich gehoben
    N = smooth([(1.7, 0, 3.7), (2.6, 0, 4.4), (3.0, 0, 5.2), (3.7, 0, 5.75)], 4)
    J = ["Neck", "Neck", "Neck2", "Neck2"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    for i, w in enumerate((1.5, 1.3, 1.15, 1.05)):
        a, b = N[i], N[i + 1]
        t = norm(vsub(b, a))
        f = norm(cross((0, 1, 0), t))
        d.beam(f"ne{i}", a, b, w * 0.94, w, "g", J[i], up=(-1, 0, 0.6), extend=0.3 * w)
        d.beam(f"nb{i}", vadd(a, vmul(f, w * 0.53)), vadd(b, vmul(f, w * 0.53)), w * 0.62, 0.16, "bd", J[i], up=f)
        p = vadd(vlerp(a, b, 0.5), vmul(f, -w * 0.42))
        crystal(d, f"nz{i}", p, vadd(vmul(f, -1), vmul(t, -0.45)), 0.95 - 0.08 * i, 0.44 - 0.03 * i, "gl" if i % 2 else "gd", J[i], tip_role="b", cut=0.5)
    plates(d, "tb", -1)
    plates(d, "nb", 1)
    k = dhead(d, (3.85, 0, 5.4), pitch(-7), 1.75, parent="Neck2", jaw_open=15, skull=(0.92, 0.94, 0.7), snout=(0.98, 0.68, 0.4), bridge=0.7,
              taper=0.84, nose="bump", brow=20, eye=1.0, eye_z=0.55, upper=3, lower=2, tooth=0.15, jaw=(0.94, 0.22), cheek=False, lip="gd")
    for sd, s in SIDES:                                       # Stierhörner: seitlich, dann nach vorne oben
        k.horn(f"ho{sd}", (-0.08, s * 0.38, 0.56), (-0.4, s, 0.3), 1.6, 0.33, 3, 30, (s * 0.35, 0, -s) if s > 0 else (-0.35, 0, 1), "gd", "b", taper=0.5)
    # Gipfelkamm: Hauptgipfel zwischen den Schultern, kleinere bis zum Schwanz
    d.joint("Iceberg", "Body", (0.2, 0, 3.9))
    peak(d, "ga", (0.3, 0, 3.7), 1.2, 0.8, (-0.4, 0, 2.75), 4, 0, 0.5, "Iceberg")
    peak(d, "gb", (-1.05, 0, 3.4), 0.8, 0.6, (-0.3, 0, 1.75), 4, 0, 0.45, "Body")
    crystal(d, "gc", (-1.95, 0, 3.35), (-0.45, 0, 1), 1.15, 0.6, "gl", "Body", tip_role="b", cut=0.5)
    # Flügel aus Eisglas: gerade Facetten, Kristall an jedem Finger
    S, E, W = (0.95, 1.05, 3.85), (0.55, 2.7, 5.3), (0.9, 4.6, 6.5)
    tips = [(0.8, 8.2, 7.6), (-0.9, 8.2, 5.7), (-2.2, 6.6, 4.1), (-2.6, 4.2, 3.4)]
    bat_wing(d, S, E, W, tips, (-1.0, 0.8, 3.3), bone=0.34, sag=-0.1, inner_sag=0.05, membrane="gl", membrane2="gd", bone_role="g", finger_role="b", claw="gl", th=0.09)
    for sd, s in SIDES:
        for i, t in enumerate(tips):
            v = norm(vsub(t, W))
            blade(d, f"wk{sd}{i}", mirror(vadd(t, vmul(v, -0.55)), s), mirror(vadd(t, vmul(v, 1.15 - 0.1 * i)), s), 0.62, mirror((0.6, -0.4, 0.7), s), 0.28, "b", f"WingTip{sd}")
        for i, t in enumerate((0.7,)):                    # Eiskante auf dem Arm
            crystal(d, f"wh{sd}{i}", mirror(vlerp(S, E, t), s), (0.35, 0.1 * s, 1), 0.8, 0.36, "gl", f"Wing{sd}", tip_role="b", cut=0.55)
    drake_legs4(d, -1.75, 1.05, 1.05, 2.55, 1.2, wf=1.1, toes=3, claw=0.26, dark="gd", nail="gdd")
    # Schwanz mit Eiskeule
    T = smooth([(-2.2, 0, 2.7), (-3.6, 0, 2.05), (-5.0, 0, 1.4), (-6.3, 0, 1.5), (-7.2, 0, 2.2)], 5)
    J = ["Tail1", "Tail2", "Tail3", "Tail3", "Tail4"]
    for i, a in enumerate((0, 1, 2, 4)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[a])
    W5 = (1.5, 1.2, 0.95, 0.74, 0.56)
    tube(d, "ta", T, [(w, w * 0.94) for w in W5], "g", J)
    for i in range(3):
        crystal(d, f"tz{i}", vadd(vlerp(T[i], T[i + 1], 0.55), (0, 0, W5[i] * 0.42)), (-0.6, 0, 1), 0.95 - 0.12 * i, 0.46 - 0.05 * i, "gd" if i % 2 else "gl", J[i], tip_role="b", cut=0.5)
        if i < 2:
            d.beam(f"tu{i}", vadd(T[i], (0, 0, -W5[i] * 0.48)), vadd(T[i + 1], (0, 0, -W5[i] * 0.48)), W5[i] * 0.6, 0.14, "bd", J[i])
    c, v = T[5], norm(vsub(T[5], T[4]))
    for i, o in enumerate(((0, 0, 0), (0, 0.8, 0.1), (0, -0.8, 0.1), (0.75, 0, 0.75), (-0.5, 0, -0.75))):
        crystal(d, f"kz{i}", vadd(c, vmul(v, -0.25)), vadd(v, o), 2.0 if i == 0 else 1.35, 0.6 if i == 0 else 0.48, "gd" if i else "gl", "Tail4", tip_role="b", cut=0.55)
    return finish(d, never=("ga", "gb", "wk", "ta", "hho"))

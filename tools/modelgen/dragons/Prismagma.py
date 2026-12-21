"""Prismagma – Hybrid Kristall + Feuer, Mythic, Grösse 9. Lavagestein-Drache mit Kirchenfenster-Schwingen.

Erkennungsmerkmal: breite, flach ausgespannte Flügel wie Glasfenster: schwarze Fassung, Scheiben in Feuerfarben, dazwischen
Prismen in Violett und Türkis. Dunkler Lavakörper mit glühendem Bauch und Prisma-Mosaik, schleichende Haltung mit vorgestrecktem Hals.
Gelenke zusätzlich: Neck2, Neck3, WingL/R, WingTipL/R, Tail1..5.
"""
from dragons._bausteine import *

PAL = palette(
    (0.47, 0.35, 0.45),            # g   Lavagestein
    light=(1.0, 0.50, 0.08),       # gl  Glas orange
    dark=(0.88, 0.14, 0.14),       # gd  Glas rot
    darker=(0.17, 0.12, 0.19),     # gdd Obsidian (Fassung)
    belly=(1.0, 0.82, 0.22),       # b   Glas gelb
    belly_dark=(0.16, 0.86, 0.86), # bd  Prisma türkis
    mouth=(0.70, 0.36, 1.0),       # p   Prisma violett
    mouth_dark=(0.42, 0.14, 0.62),
    eye=(1.0, 0.66, 0.12),         # am  Lavaglut
)


def raute(d, name, a, v, n, L, W, th, role, j):
    """Prisma: Drachenviereck ab a in Richtung v (4 Keile)."""
    v = norm(v)
    q = vmul(norm(cross(n, v)), W / 2)
    m, e = vadd(a, vmul(v, L * 0.55)), vadd(a, vmul(v, L))
    tri(d, name + "p", a, vadd(m, q), e, th, role, j)
    tri(d, name + "q", a, vsub(m, q), e, th, role, j)


def build():
    d = Dino("Prismagma", PAL, "Sauropod", 0.58)
    d.joint("Body", "Root", (-0.3, 0, 2.5))
    B = [(-2.3, 0, 2.3), (-1.1, 0, 2.35), (0.8, 0, 2.6), (1.8, 0, 3.0)]
    torso(d, B, [(1.5, 1.45), (1.25, 1.15), (2.05, 1.95), (1.35, 1.35)], n=5, belly="am", shoulder="gdd")
    # Hals: weit nach vorne gestreckter S-Bogen
    N = smooth([(1.6, 0, 2.95), (2.7, 0, 3.4), (3.3, 0, 4.4), (4.0, 0, 5.2), (5.1, 0, 5.35)], 6)
    J = ("Neck", "Neck", "Neck2", "Neck2", "Neck3", "Neck3")
    for i, nm in enumerate(("Neck", "Neck2", "Neck3")):
        d.joint(nm, ("Body", "Neck", "Neck2")[i], N[2 * i])
    MOS = ("p", "bd", "gl")
    for i in range(6):
        a, b, w = N[i], N[i + 1], (1.3, 1.12, 0.98, 0.88, 0.82, 0.78)[i]
        v = norm(vsub(b, a))
        n = cross(v, (0, 1, 0))
        n = n if n[2] > 0 else vmul(n, -1)
        d.beam(f"ne{i}", a, b, w * 0.94, w, "g", J[i], up=n, extend=0.24 * w)
        o = vmul(n, -0.5 * w)
        d.beam(f"nb{i}", vadd(vlerp(a, b, 0.06), o), vadd(vlerp(a, b, 0.9), o), w * 0.62, 0.15, "am", J[i], up=n)
        m = vadd(vlerp(a, b, 0.5), vmul(n, 0.42 * w))
        if i in (1, 3):
            blade(d, f"nz{i}", m, vadd(m, vadd(vmul(n, 0.65), vmul(v, -0.6))), 0.62, (0, 1, 0), 0.18, "gdd", J[i])
        for sd, s in SIDES if i < 4 else ():
            gem(d, f"nm{sd}{i}", vadd(vlerp(a, b, 0.5), vadd((0, s * w * 0.48, 0), vmul(n, 0.08))), v, (0, 1, 0), 0.66 if i < 3 else 0.54, 0.12, MOS[i % 3], J[i])
    # Mosaik an Flanke und Hüfte: grosse Prismen in einer Reihe
    for sd, s in SIDES:
        for i, (x, y, z, q, r) in enumerate(((0.1, 0.86, 2.8, 1.0, "p"), (-0.75, 0.72, 2.7, 0.8, "bd"))):
            gem(d, f"mo{sd}{i}", (x, s * y, z), (1, 0, 0.2), (0, 1, 0), q, 0.16, r)
    for i, (x, z) in enumerate(((0.65, 3.55), (-0.45, 3.15), (-1.55, 3.0))):
        blade(d, f"rz{i}", (x + 0.2, 0, z - 0.15), (x - 0.5, 0, z + 0.75), 0.75, (0, 1, 0), 0.22, "gdd" if i % 2 else "gd")
    k = dhead(d, (5.3, 0, 5.15), pitch(-6), 1.45, parent="Neck3", jaw_open=18, skull=(0.98, 0.9, 0.64), snout=(1.15, 0.58, 0.36), bridge=0.6,
              taper=0.76, nose="flat", brow=22, eye=1.15, eye_x=0.3, upper=2, lower=0, fang=1.3, tooth=0.14, jaw=(0.94, 0.19), cheek=False,
              top="gdd", lip="gd", under="am")
    for i, (y, L, r) in enumerate(((0, 1.5, "p"), (0.6, 1.15, "bd"), (-0.6, 1.15, "bd"))):     # kleiner Prisma-Fächer
        k.blade(f"kf{i}", (-0.28, 0.3 * y, 0.5), (-0.28 - 0.5 * L, (0.3 + 0.7 * L) * y, 0.5 + 0.62 * L), 0.46, (1, 0, 0.8), 0.16, r)
    for sd, s in SIDES:                                             # Hörner: erst zur Seite, dann nach vorne oben gebogen
        k.horn(f"ho{sd}", (-0.1, s * 0.36, 0.5), (-0.6, s * 1.0, 0.15), 1.7, 0.27, 3, 32, (0.55, 0.75 * s, 0) if s > 0 else (-0.55, 0.75, 0), "gdd", "am")
        k.blade(f"oh{sd}", (-0.15, s * 0.4, 0.2), (-0.95, s * 0.85, -0.02), 0.42, (0.3, 0, 1), 0.12, "gd")
    # Glasfenster-Flügel: Vorderkante, Mittelsprosse, Hinterkante
    LE = [(0.75, 0.75, 3.55), (1.3, 2.3, 5.3), (0.9, 4.4, 6.7), (-0.3, 6.9, 7.7), (-2.3, 9.2, 7.9)]
    TE = [(-1.9, 0.7, 2.95), (-2.7, 2.6, 3.8), (-3.4, 4.8, 4.9), (-3.5, 7.1, 6.3)]
    ME = [vlerp(a, b, f) for a, b, f in zip(LE, TE, (0.5, 0.5, 0.48, 0.5))]
    OB = (("gl", "gd"), ("b", "gl"), ("gl", "b"))
    UN = (("gd", "gdd"), ("gl", "gd"), ("gd", "gl"))
    nr = norm(cross(vsub(LE[3], LE[1]), vsub(TE[2], LE[1])))
    for sd, s in SIDES:
        L_, T_, M_ = ([mirror(q, s) for q in X] for X in (LE, TE, ME))
        n = mirror(nr, s)
        d.joint(f"Wing{sd}", "Body", L_[0]), d.joint(f"WingTip{sd}", f"Wing{sd}", L_[2])
        for i in range(4):
            j = f"Wing{sd}" if i < 2 else f"WingTip{sd}"
            q = 0.44 - 0.07 * i
            d.beam(f"wl{sd}{i}", L_[i], L_[i + 1], q, q, "gdd", j, extend=0.12)
            if i == 0:                                              # Feld am Rumpf
                tri(d, f"wa{sd}{i}", L_[0], L_[1], T_[1], 0.09, "gl", j)
                tri(d, f"wc{sd}{i}", L_[0], T_[1], T_[0], 0.09, "gd", j)
            elif i < 3:
                tri(d, f"wa{sd}{i}", L_[i], L_[i + 1], M_[i], 0.09, OB[i][0], j)
                tri(d, f"wb{sd}{i}", L_[i + 1], M_[i + 1], M_[i], 0.09, OB[i][1], j)
                tri(d, f"wc{sd}{i}", M_[i], M_[i + 1], T_[i], 0.09, UN[i][0], j)
                tri(d, f"wd{sd}{i}", M_[i + 1], T_[i + 1], T_[i], 0.09, UN[i][1], j)
                d.beam(f"wm{sd}{i}", M_[i], M_[i + 1], 0.13, 0.13, "gdd", j)
            if i < 3:                                               # Sprosse, ragt als Kralle über den Rand
                e = vadd(T_[i + 1], vmul(norm(vsub(T_[i + 1], L_[i + 1])), 0.55))
                d.beam(f"wr{sd}{i}", L_[i + 1], e, 0.2, 0.2, "gdd", f"Wing{sd}" if i == 0 else f"WingTip{sd}")
        t = f"WingTip{sd}"
        tri(d, f"wx{sd}", L_[3], L_[4], M_[3], 0.09, "gl", t)
        tri(d, f"wy{sd}", M_[3], L_[4], T_[3], 0.09, "gd", t)
        for i, (c, L, r) in enumerate(((M_[1], 1.8, "p"), (M_[2], 2.0, "bd"), (M_[3], 1.6, "p"))):   # Prismen in den Kreuzpunkten
            v = norm(vsub(T_[i + 1], L_[i + 1]))
            raute(d, f"wp{sd}{i}", vadd(c, vmul(v, -L * 0.52)), v, n, L, 0.52 * L, 0.24, r, f"Wing{sd}" if i == 0 else t)
        drake_leg(d, sd, s, (-2.0, 0.75, 2.15), (-1.8, 1.0, 1.2), (-1.9 - 0.45 * s, 1.1, 0.18), 1.02, dark="gdd", nail="am", claw=0.3)
        drake_leg(d, sd, s, (1.05, 0.88, 2.35), (1.05, 1.15, 1.2), (1.25 + 0.5 * s, 1.2, 0.17), 0.96, ("FrontUpper", "FrontLower", "FrontFoot"), dark="gdd",
                  nail="am", claw=0.3, pre="v", front=True)
    # langer Schwanz, schwingt zur Seite und hoch; Prisma als Spitze
    T = smooth([(-2.2, 0, 2.3), (-3.7, 0.1, 1.5), (-5.4, 0.5, 1.2), (-7.0, 0.7, 1.9), (-7.9, 0.4, 3.2)], 7)
    J = ("Tail1", "Tail1", "Tail2", "Tail3", "Tail3", "Tail4", "Tail5")
    for i, a in enumerate((0, 2, 3, 5, 6)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[a])
    tube(d, "ta", T, [(1.16 - 0.135 * i, 1.1 - 0.13 * i) for i in range(7)], "g", list(J))
    for i in (0, 2, 4):
        m = vlerp(T[i], T[i + 1], 0.5)
        blade(d, f"tz{i}", vadd(m, (0.15, 0, 0.25)), vadd(m, (-0.4, 0, 1.0 - 0.09 * i)), 0.5, (0, 1, 0), 0.17, "am", J[i])
    v = norm(vsub(T[7], T[6]))
    for i, (nr, r) in enumerate((((0, 1, 0), "p"), (cross(v, (0, 1, 0)), "bd"))):
        raute(d, f"te{i}", vadd(T[7], vmul(v, -0.2)), v, nr, 2.1, 1.0, 0.24, r, "Tail5")
    # Prismen leuchten wie Glas im Gegenlicht
    return finish(d, neon=("am", "b"), neon_names=("wp", "te"), keep=160, first=("lcl", "vcl", "lto", "vto", "mo", "nm", "rz", "tz", "hut", "nz", "tb", "nb", "tk"),
                  never=("w", "ne", "ta", "te", "hsk", "hsn", "hjw", "hho", "lsh", "ltk", "lfe", "lfo", "vsh", "vtk", "vfo"))

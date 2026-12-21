"""Eclipsar – Kristall-Insel, Mythic, Grösse 8. Breiter Wyvern in Schwarz und Silber: die lebende Sonnenfinsternis.

Erkennungsmerkmal: riesige breite Schwingen mit Silberhaut und goldenen Krallenspitzen, auf dem Rücken die schwarze
Finsternis-Scheibe mit Strahlenkranz, darüber kreisen eine goldene Sonne (links) und ein silberner Sichelmond (rechts).
Gelenke zusätzlich: Sun und Moon (am Body, kreisen), Tail1..4, Beine LegUpper/LegLower/Foot.
"""
from dragons._bausteine import *

PAL = palette(
    (0.27, 0.28, 0.39),            # g   Schwarz (bläulich)
    light=(0.78, 0.81, 0.90),      # gl  Silber (Flughaut)
    dark=(0.50, 0.54, 0.68),       # gd  dunkles Silber
    darker=(0.10, 0.10, 0.15),     # gdd Tiefschwarz
    belly=(0.93, 0.95, 1.0),       # b   Mondsilber hell
    belly_dark=(1.0, 0.58, 0.14),  # bd  Sonnenorange
    mouth=(0.86, 0.30, 0.36),
    teeth=(0.96, 0.97, 1.0),
    eye=(1.0, 0.80, 0.24),         # am  Korona-Gold
)
S_, E_, W_ = (0.35, 0.65, 2.95), (0.75, 2.1, 4.3), (1.5, 3.5, 5.0)
TIPS = [(1.0, 6.9, 6.3), (-1.1, 6.7, 5.1), (-2.5, 5.0, 3.9), (-2.6, 2.7, 2.9)]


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
    d = Dino("Eclipsar", PAL, "Pterosaur", 0.68)
    pts = [(-5.6, 2.9), (-4.7, 2.2), (-3.7, 1.8), (-2.7, 1.8), (-1.75, 2.05), (-0.7, 2.3), (0.45, 2.55),
           (1.15, 3.0), (1.6, 3.65), (2.1, 4.15)]
    wh = [(0.24, 0.24), (0.36, 0.34), (0.5, 0.46), (0.72, 0.62), (1.35, 1.0), (1.6, 1.15), (0.95, 0.9), (0.74, 0.74), (0.6, 0.62)]
    spine(d, pts, wh, 4, 2, 3, tail_joints=4, belly_from=2, stripes_on=(), scales_on=(), muscles_on=(), hip_u=0.3, shoulder_u=0.85,
          roles=dict(belly="gl", belly_line="gd"))
    for i, (kind, u, h) in enumerate((("neck", 0.2, 0.7), ("neck", 0.5, 0.62), ("neck", 0.8, 0.52), ("tail", 0.86, 0.62), ("tail", 0.64, 0.56),
                                      ("tail", 0.42, 0.48), ("tail", 0.22, 0.4))):
        q = along(d, kind, u)
        a = d.spine.top(kind, u, -0.05)
        blade(d, f"za{i}", a, vadd(a, q["frame"].dir((-0.55 * h, 0, h * 1.1))), 0.55, (0, 1, 0), 0.13, "gl", q["joint"])
    # Schwanzspitze: Speer mit goldenem Kern
    jt = d.spine.last_tail_joint
    a = (-5.6, 0, 2.9)
    v = norm((-0.8, 0, 0.65))
    for i, (sg, L) in enumerate(((0, 1.35), (1, 0.8), (-1, 0.8))):
        o = norm(vadd(v, vmul(cross((0, 1, 0), v), 0.9 * sg)))
        blade(d, f"sp{i}", a, vadd(a, vmul(o, L)), 0.44, (0, 1, 0), 0.18, "gl" if sg else "am", jt)

    k = dhead(d, vadd(d.anchors["neck_end"], (0.1, 0, -0.1)), pitch(-6), 1.15, parent="Neck3", jaw_open=20, skull=(0.95, 0.86, 0.62),
              snout=(1.15, 0.56, 0.32), bridge=0.55, taper=0.72, brow=24, eye=1.15, upper=4, lower=1, top="gd", lip="gd", under="gl",
              socket="gdd", fang=1.2)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.26, 0.6), (-0.8, s * 0.5, 0.55), 1.7, 0.25, 3, 20, (0, 1, 0), "gl", "am")
    k.box("st", (0.22, 0.22, 0.08), (0.62, 0, 0.52), "am", r=rot(pitch(-24), yaw(45)))

    # Schwingen: weit und breit, Silberhaut
    bat_wing(d, S_, E_, W_, TIPS, (-1.5, 0.6, 2.4), bone=0.2, sag=0.2, membrane="gl", membrane2="gd", bone_role="g", finger_role="gdd",
             claw="am", inner_sag=0.15)
    for sd, s in SIDES:                                                 # goldene Krallenspitzen, Silberschiene am Arm
        for i, t in enumerate(TIPS):
            v = norm(vsub(t, W_))
            blade(d, f"wg{sd}{i}", mirror(vsub(t, vmul(v, 0.45)), s), mirror(vadd(t, vmul(v, 0.4)), s), 0.3, (0.1, 0, 1), 0.12, "am",
                  f"WingTip{sd}")
        d.beam(f"wj{sd}", mirror((0.55, 0.9, 3.24), s), mirror((0.9, 2.0, 4.35), s), 0.18, 0.18, "gl", f"Wing{sd}")

    # Finsternis-Scheibe auf dem Rücken: schwarze Scheibe, glühender Rand, Strahlenkranz
    nr = norm((-0.35, 0, 1))
    c = (-0.6, 0, 3.05)
    u, v = disc(d, "eg", c, nr, 1.0, 0.22, "am")
    disc(d, "es", vadd(c, vmul(nr, 0.1)), nr, 0.8, 0.2, "gdd")
    for i in range(8):
        a = math.radians(45 * i + 22.5)
        o = vadd(vmul(u, math.cos(a)), vmul(v, math.sin(a)))
        blade(d, f"er{i}", vadd(c, vmul(o, 0.85)), vadd(c, vmul(vadd(o, vmul(nr, 0.3)), 1.65 if i % 2 else 1.4)), 0.42, nr, 0.1, "bd" if i % 2 else "am")

    for sd, s in SIDES:
        stump_leg(d, sd, s, (-1.35, 0.6, 1.75), (-1.05, 0.72, 1.0), (-1.4, 0.72, 0.15), 0.66, dark="gd", nail="b", claw=0.32)

    # Sonne links, Mond rechts: schweben gewollt auf ihrer Bahn
    sc = (0.2, 1.75, 6.9)
    d.joint("Sun", "Body", sc)
    n = norm((1, 0.25, 0))
    u, v = disc(d, "so", sc, n, 0.55, 0.5, "am", "Sun")
    for i in range(6):
        a = math.radians(60 * i + 30)
        o = vadd(vmul(u, math.cos(a)), vmul(v, math.sin(a)))
        blade(d, f"sr{i}", vadd(sc, vmul(o, 0.5)), vadd(sc, vmul(o, 1.2 if i % 2 == 0 else 0.95)), 0.36, n, 0.16, "bd", "Sun")
    mc = (0.2, -1.75, 6.9)
    d.joint("Moon", "Body", mc)
    sichel(d, "mn", mc, norm(cross((0, 0, 1), (1, -0.25, 0))), (0, 0, 1), 1.0, 0.62, 35, 325, 5, 0.36, "b", "Moon")
    for p in d.parts:   # DinoArt malt auf Rumpfteile namens s<Zahl> Streifen; Drachen tragen ihr eigenes Muster
        if p.joint == "Body" and p.name[:1] == "s" and p.name[1:].isdigit():
            p.name = "rumpf" + p.name[1:]
    return finish(d, neon_names=("mn", "sr"), never=("wm", "so", "mn", "es", "eg", "hho"))

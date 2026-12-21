"""Gravitor – Ei "Black Hole", Secret, Grösse 10. Schwebender Schwerkraft-Drache mit einer Akkretionsscheibe um den Leib.

Erkennungsmerkmal: ein grosser, schräger, glühender Ring kreist um die Taille, Materie-Ströme ziehen in den Körper hinein.
Fast schwarz-violetter Leib steigt steil auf, statt Hinterbeinen ein langer Schweif, der sich zur Spirale einrollt;
die Hörner schliessen sich über dem Kopf fast zum Kreis, die Schwingen haben einen glühenden Saum.
Gelenke zusätzlich: Ring (am Body, zum Drehen), ArmUpper/ArmLower/Hand (L/R), Wing/WingTip, Neck..Neck3, Tail1..5.
"""
from dragons._bausteine import *

PAL = palette(
    (0.32, 0.21, 0.50),            # g   Tiefviolett
    light=(0.45, 0.17, 0.68),      # gl  Flughaut violett
    dark=(0.17, 0.11, 0.29),       # gd  Schwarzviolett
    darker=(0.09, 0.05, 0.17),     # gdd fast Schwarz
    belly=(1.0, 0.50, 0.12),       # b   Glut-Orange
    belly_dark=(1.0, 0.36, 0.06),  # bd  Scheibe aussen
    mouth=(1.0, 0.42, 0.30), mouth_dark=(0.55, 0.10, 0.10),
    teeth=(1.0, 0.95, 0.88),
    eye=(1.0, 0.74, 0.26),         # am  Scheibe innen, Glut
)


def kette(d, pre, P, W, J, sg=1, role="g", belly="b", fin=None, fh=0.6, nf=99):
    """Hals oder Schwanz: Stücke, Bauchplatten und Rückenzacken. sg = +1 läuft zum Kopf, -1 zur Schwanzspitze."""
    for i, w in enumerate(W):
        a, b = P[i], P[i + 1]
        x = norm(vsub(b, a))
        z = vmul(norm(cross(x, (0, 1, 0))), sg)
        d.beam(f"{pre}a{i}", a, b, w * 0.92, w, role, J[i], up=z, extend=0.3 * w)
        if belly:
            o = vmul(z, -w * 0.5)
            d.beam(f"{pre}b{i}", vadd(vlerp(a, b, 0.06), o), vadd(vlerp(a, b, 0.94), o), w * 0.6, 0.16, belly, J[i], up=z)
        if fin and i < nf:
            q = vadd(vlerp(a, b, 0.5), vmul(z, w * 0.4))
            blade(d, f"{pre}z{i}", q, vadd(q, vadd(vmul(z, fh * (0.4 + w * 0.6)), vmul(x, -0.5 * sg))), 0.4 + 0.3 * w, (0, 1, 0), 0.17, fin, J[i])


def ring(d, c, nr, j):
    """Akkretionsscheibe: heller Innenring, breiter Aussenring, spiralige Ströme nach innen."""
    nr = norm(nr)
    u = norm(cross((0, 1, 0), nr))
    v = cross(nr, u)
    at = lambda r, a: vadd(c, vadd(vmul(u, r * math.cos(math.radians(a))), vmul(v, r * math.sin(math.radians(a)))))  # noqa: E731
    n = 14
    for i in range(n):
        a, h = 360 * i / n, 180 / n
        m = norm(vsub(at(1, a), c))
        for nm, r0, r1, th, role in (("i", 2.2, 2.75, 0.2, "am"), ("o", 2.72, 3.55, 0.13, "bd")):
            d.add(f"r{nm}{i}", "box", (r1 - r0, 2 * r1 * math.tan(math.radians(h)) * 0.985, th), at((r0 + r1) / 2, a), cols(m, cross(nr, m), nr), role, j)
    for i in range(4):                                         # Materie-Ströme
        a = 90 * i + 30
        p, q, e = at(2.35, a), at(1.7, a + 26), at(0.75, a + 62)
        plate(d, f"rs{i}", p, q, 0.34, 0.14, nr, "am", j)
        plate(d, f"rt{i}", vlerp(p, q, 0.94), e, 0.24, 0.13, nr, "bd", j)


def build():
    d = Dino("Gravitor", PAL, "Other", 0.53)
    d.joint("Body", "Root", (0, 0, 6.0))
    torso(d, [(-0.75, 0, 4.7), (-0.15, 0, 5.7), (0.75, 0, 7.2), (1.45, 0, 8.4)], [(1.3, 1.3), (1.15, 1.1), (2.0, 1.9), (1.2, 1.25)], n=5,
          belly="b", keel=0.18, shoulder="gd")
    ring(d, (-0.15, 0, 5.55), (0.26, -0.34, 0.92), d.joint("Ring", "Body", (-0.15, 0, 5.55)))
    # Hals und Kopf
    N = smooth([(1.3, 0, 8.2), (2.2, 0, 9.0), (2.35, 0, 10.2), (2.2, 0, 11.3), (3.0, 0, 12.0)], 5)
    J = ["Neck", "Neck", "Neck2", "Neck2", "Neck3"]
    for nm, par, t in (("Neck", "Body", 0), ("Neck2", "Neck", 2), ("Neck3", "Neck2", 4)):
        d.joint(nm, par, N[t])
    kette(d, "n", N, (1.2, 1.06, 0.95, 0.86, 0.8), J, fin="gl", fh=0.85)
    k = dhead(d, (3.1, 0, 11.75), pitch(-10), 1.6, parent="Neck3", jaw_open=17, skull=(0.95, 0.84, 0.62), snout=(1.1, 0.52, 0.32), bridge=0.68,
              taper=0.72, nose="bump", brow=22, eye=1.2, upper=3, lower=2, fang=1.4, cheek=False, main="g", top="gd", lip="b", under="b")
    for sd, s in SIDES:                                        # Ringhörner: schliessen sich über dem Kopf
        P = [k.p((x, s * y, z)) for x, y, z in ((-0.12, 0.3, 0.55), (-0.32, 0.82, 0.85), (-0.42, 1.12, 1.4), (-0.4, 1.05, 2.0), (-0.3, 0.7, 2.45))]
        for i in range(4):
            d.beam(f"ho{sd}{i}", P[i], P[i + 1], 0.42 - 0.06 * i, 0.42 - 0.06 * i, "gdd" if i < 2 else "gd", "Head", extend=0.12)
        blade(d, f"ht{sd}", vadd(P[4], vmul(norm(vsub(P[3], P[4])), 0.15)), k.p((-0.2, s * 0.16, 2.62)), 0.26, (1, 0, 0), 0.22, "am", "Head")
        k.blade(f"hw{sd}", (-0.15, s * 0.38, 0.25), (-1.0, s * 0.95, 0.1), 0.42, (0.3, 0, 1), 0.12, "gl")
    # Schwingen: hohe Sicheln, Saum glüht
    S, E, W, Ro = (0.7, 0.75, 7.6), (0.0, 2.1, 9.0), (0.5, 3.5, 10.6), (-0.6, 0.55, 6.7)
    tips = [(-0.9, 5.0, 15.8), (-2.5, 7.9, 14.3), (-3.5, 9.2, 11.6), (-3.6, 8.3, 9.0), (-2.8, 5.6, 7.4)]
    sag, isag = 0.3, 0.3
    bat_wing(d, S, E, W, tips, Ro, bone=0.3, sag=sag, inner_sag=isag, th=0.08, membrane="gl", bone_role="g", finger_role="gd", claw="am")
    for sd, s in SIDES:
        M = [vlerp(vlerp(a, b, 0.5), W, sag) for a, b in zip(tips, tips[1:])] + [vlerp(vlerp(tips[-1], Ro, 0.5), E, isag)]
        for i, m in enumerate(M):
            jn = f"WingTip{sd}" if i < 4 else f"Wing{sd}"
            for q, (a, b) in enumerate(((tips[i], m), (m, tips[i + 1] if i < 4 else Ro))):
                d.beam(f"ws{sd}{i}{q}", mirror(a, s), mirror(b, s), 0.2, 0.2, "bd", jn, extend=0.05)
        # Vorderklauen: greifend nach vorne
        H, K, A = (0.95, 0.95 * s, 7.0), (0.75, 1.5 * s, 5.95), (2.1, 1.45 * s, 6.1)
        ju, jl, jh = d.joint(f"ArmUpper{sd}", "Body", H), d.joint(f"ArmLower{sd}", f"ArmUpper{sd}", K), d.joint(f"Hand{sd}", f"ArmLower{sd}", A)
        d.beam(f"au{sd}", vadd(H, (0, 0, 0.25)), K, 0.72, 0.95, "g", ju, up=(1, 0, 0), extend=0.2)
        d.beam(f"al{sd}", K, A, 0.56, 0.6, "g", jl, extend=0.24)
        d.box(f"ah{sd}", (0.62, 0.66, 0.36), vadd(A, (0.25, 0, 0)), "gd", jh)
        for i in range(3):
            y = (i - 1) * 0.24
            d.spike(f"ak{sd}{i}", 0.26, 0.75, vadd(A, (0.5, y, -0.02)), (1, y, -0.55), "am", jh)
    # Schweif: fällt vom Becken herab und rollt sich zur Spirale ein
    c = (-3.1, 0, 2.9)
    T = [(-0.7, 0, 4.9), (-0.55, 0, 3.7)]
    for i, r in enumerate((2.55, 2.6, 2.55, 2.4, 2.15, 1.85, 1.55, 1.3, 1.08, 0.9)):
        a = math.radians(-8 - 47 * i)
        T.append((c[0] + r * math.cos(a), 0.06 * i, c[2] + r * math.sin(a)))
    J = ["Tail1"] * 2 + ["Tail2"] * 2 + ["Tail3"] * 2 + ["Tail4"] * 2 + ["Tail5"] * 3
    for i, t in enumerate((0, 2, 4, 6, 8)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    kette(d, "t", T, [1.2 - 0.083 * i for i in range(11)], J, sg=-1, belly="b", fin="gl", fh=0.85, nf=2)
    v = norm(vsub(T[-1], T[-2]))                               # glühende Klinge im Auge der Spirale
    blade(d, "tk", vadd(T[-1], vmul(v, -0.15)), vadd(T[-1], vadd(vmul(v, 0.95), (-0.35, 0, 0.0))), 0.62, (0, 1, 0), 0.3, "am", "Tail5")
    return finish(d, neon=("am", "bd", "b"), first=("nz", "tz", "nb", "hw", "wc"),
                  never=("tr", "tk", "na", "ta", "hsk", "hsn", "hjw", "hey", "hpu", "ri", "ro", "rs", "rt", "ws", "wm", "ho", "ht", "au", "al", "ah"))

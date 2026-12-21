"""Calderon – Feuer-Insel, Rare, Grösse 5. Kräftiger olivgrüner Drache mit kleinem Krater zwischen den Schulterblättern.

Erkennungsmerkmal: niedriger offener Lavakrater auf dem Widerrist, aus dem Lava über den Rücken läuft, langer Hals und langer
Dornenschwanz, breite rund gespannte Flügel in Ziegelrot mit grünen Fingern. Gelenke: Neck, Neck2, Tail1..4, Wing/WingTip.
"""
from dragons._bausteine import *

PAL = palette(
    (0.45, 0.58, 0.27),            # g   Olivgrün
    light=(0.74, 0.82, 0.48),      # gl  helles Moosgrün
    dark=(0.84, 0.30, 0.17),       # gd  Ziegelrot (Flughaut, Zacken)
    darker=(0.48, 0.17, 0.13),     # gdd Kraterwand, Hörner
    belly=(1.0, 0.94, 0.76),       # b
    belly_dark=(0.78, 0.66, 0.38), # bd
    mouth=(0.92, 0.42, 0.36),
    eye=(1.0, 0.62, 0.08),         # am  Lava
)


def build():
    d = Dino("Calderon", PAL, "Armored", 0.72)
    d.joint("Body", "Root", (0, 0, 2.5))
    # Leib: tiefe Brust, schmalere Hüfte
    d.box("bo", (3.2, 1.55, 1.4), (-0.35, 0, 2.4), "g", rot=pitch(5))
    d.box("br", (1.7, 1.95, 1.65), (0.5, 0, 2.5), "g", rot=pitch(5))
    d.box("hu", (1.2, 1.75, 1.3), (-1.35, 0, 2.3), "g")
    for i, (x, w) in enumerate(((0.75, 1.3), (-0.1, 1.1), (-0.95, 1.0))):
        d.box(f"bu{i}", (0.74, w, 0.16), (x, 0, 1.66), "b" if i % 2 == 0 else "bd")
    # kleiner Krater auf dem Widerrist
    X, z0, z1, r0, r1 = 0.4, 3.1, 3.95, 0.95, 0.58
    tg = math.tan(math.radians(30))
    d.box("ko1", (1.4, 1.2, 0.72), (X, 0, 3.4), "gdd", rot=yaw(30))
    d.box("ko2", (1.4, 1.2, 0.72), (X, 0, 3.4), "gdd", rot=yaw(-30))
    d.box("ko3", (1.2, 1.4, 0.72), (X, 0, 3.4), "gdd")
    for i in range(6):
        a = math.radians(60 * i)
        n = (math.cos(a), math.sin(a), 0)
        t = (-n[1], n[0], 0)
        A, B = (X + n[0] * r0, n[1] * r0, z0), (X + n[0] * r1, n[1] * r1, z1)
        nr = norm(cross(t, vsub(B, A)))
        plate(d, f"pa{i}", A, B, 2.7 * r1 * tg, 0.24, nr, "gdd")
        d.box(f"rk{i}", (0.26, 0.56, 0.36 if i % 2 else 0.2), (X + n[0] * r1, n[1] * r1, z1 + (0.08 if i % 2 else 0)), "gd", rot=yaw(60 * i))
        d.box(f"se{i % 3}", (1.0, 0.56, 0.24), (X, 0, z1), "am", rot=yaw(60 * i + 30)) if i < 3 else None
        if i in (1, 3, 5):                                                 # Lava läuft über den Rand
            plate(d, f"la{i}", vadd(vlerp(B, A, -0.12), vmul(nr, 0.17)), vadd(vlerp(B, A, 1.0), vmul(nr, 0.17)), 0.34, 0.14, nr, "am")
    d.box("lb", (1.3, 0.34, 0.12), (-0.95, 0, 3.12), "am", rot=pitch(5))   # Lavarinne auf dem Rücken
    for sd, s in SIDES:                                                    # Rückenplatten neben der Rinne
        for i, x in enumerate((-0.9,)):
            blade(d, f"rp{sd}{i}", (x, 0.38 * s, 3.05 - 0.05 * i), (x - 0.35, 0.62 * s, 3.6 - 0.05 * i), 0.55, (0, 1, 0), 0.2, "gd")
        gem(d, f"sc{sd}0", (0.95, 0.99 * s, 2.75), (0, 0, 1), (0, 1, 0), 0.5, 0.1, "gl")
    drake_legs4(d, -1.4, 0.75, 0.82, 2.1, 0.8, knee=0.1, toes=3, claw=0.28)
    # breite, rund gespannte Flügel (Rand wölbt sich nach aussen)
    bat_wing(d, (0.0, 0.85, 3.0), (-0.55, 1.9, 4.0), (0.1, 3.0, 4.95), [(-0.3, 5.2, 6.1), (-1.75, 5.5, 4.75), (-2.6, 4.2, 3.4)],
             (-1.6, 0.85, 2.7), bone=0.24, th=0.1, sag=-0.13, inner_sag=0.0, membrane="gd", bone_role="g", finger_role="bd", claw="b")
    # langer Hals
    N = [(1.0, 0, 2.6), (1.95, 0, 3.05), (2.6, 0, 3.9), (3.0, 0, 4.8)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    for i, (w, j) in enumerate(((1.16, "Neck"), (0.94, "Neck2"), (0.8, "Neck2"))):
        x = norm(vsub(N[i + 1], N[i]))
        z = norm(cross(x, (0, 1, 0)))
        d.beam(f"ne{i}", N[i], N[i + 1], w, w, "g", j, up=z, extend=0.25)
        d.beam(f"nu{i}", vadd(vlerp(N[i], N[i + 1], 0.1), vmul(z, -w * 0.5)), vadd(vlerp(N[i], N[i + 1], 0.9), vmul(z, -w * 0.5)), w * 0.68, 0.12, "b", j, up=z)
        m = vadd(vlerp(N[i], N[i + 1], 0.6), vmul(z, w * 0.45))
        blade(d, f"nz{i}", m, vadd(m, vadd(vmul(z, 0.6), vmul(x, -0.35))), 0.6, (0, 1, 0), 0.26, "gd", j)
    k = dhead(d, (3.15, 0, 4.75), pitch(-4), 1.35, parent="Neck2", jaw_open=18, skull=(0.9, 0.94, 0.66), snout=(0.95, 0.7, 0.4),
              bridge=0.7, taper=0.82, nose="bump", brow=18, eye=1.05, eye_z=0.58, upper=3, lower=1, tooth=0.14, cheek=False)
    for sd, s in SIDES:                                                    # Hornkranz
        for i, (y, z, v, L) in enumerate(((0.26, 0.6, (-0.85, 0.2, 0.55), 1.1), (0.44, 0.4, (-0.75, 0.65, 0.1), 0.7))):
            k.horn(f"ho{sd}{i}", (-0.2, s * y, z), (v[0], v[1] * s, v[2]), L, 0.24, 2 if i == 0 else 1, 14, (0, 1, 0), "gdd", "b")
    # langer Dornenschwanz
    T = [(-1.7, 0, 2.3), (-2.8, 0, 1.8), (-3.9, 0.15, 1.35), (-5.0, 0.45, 1.2), (-6.0, 0.9, 1.5)]
    par = "Body"
    for i, w in enumerate((1.15, 0.9, 0.68, 0.46)):
        d.joint(f"Tail{i + 1}", par, T[i])
        par = f"Tail{i + 1}"
        d.beam(f"ta{i}", T[i], T[i + 1], w, w * 0.92, "g", par, extend=0.22)
        m = vlerp(T[i], T[i + 1], 0.55)
        blade(d, f"tz{i}", vadd(m, (0, 0, w * 0.38)), vadd(m, (-0.4, 0, w * 0.45 + 0.45)), 0.58, (0, 1, 0), 0.24, "gd", par)
    v = norm(vsub(T[4], T[3]))
    for i, (e, L) in enumerate(((0, 0.95), (1, 0.7), (-1, 0.7))):
        d.spike(f"kd{i}", 0.3, L, vadd(T[4], vmul(v, -0.08)), vadd(v, (0.25 * abs(e), 0.9 * e, 0.1)), "gdd", par)
    return finish(d, never=("se", "la"))

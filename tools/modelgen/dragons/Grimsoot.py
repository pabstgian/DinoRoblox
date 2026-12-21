"""Grimsoot – Feuer-Insel, Legendary, Grösse 7. Schwebender Sensenmann-Drache.

Erkennungsmerkmal: Knochen-Drachenkopf mit Hörnern in einer spitzen Kapuze, zerrissener Rauchmantel, zwei riesige Sichelarme, statt
Beinen ein langer Drachenschwanz, zerfetzte Flügel, in der Brust hinter Rippen die letzte Glut.
Gelenke: ArmUpper/ArmLower/Scythe (L/R), Wing/WingTip, Neck, Cloak, Tail1..5.
"""
from dragons._bausteine import *

PAL = palette(
    (0.35, 0.37, 0.47),            # g   Russgrau-Blau (Mantel)
    light=(0.60, 0.63, 0.74),      # gl  Klinge, heller Saum
    dark=(0.23, 0.24, 0.33),       # gd
    darker=(0.11, 0.11, 0.16),     # gdd Kapuze innen
    belly=(0.96, 0.92, 0.80),      # b   Knochen
    belly_dark=(0.68, 0.13, 0.14), # bd  Flughaut dunkelrot
    mouth=(0.62, 0.20, 0.18), mouth_dark=(0.30, 0.06, 0.08),
    eye=(1.0, 0.42, 0.06),         # am  Glut
)


def build():
    d = Dino("Grimsoot", PAL, "Other", 0.88)
    d.joint("Body", "Root", (0, 0, 4.4))
    # Brustkorb mit Glut hinter Rippen
    d.box("bo", (1.0, 1.35, 1.7), (-0.2, 0, 4.4), "gd")
    d.box("gu", (0.5, 0.8, 1.1), (0.25, 0, 4.45), "am")
    for i, (z, w) in enumerate(((4.95, 1.25), (4.6, 1.2), (4.25, 1.08), (3.92, 0.9))):
        d.box(f"rp{i}", (0.14, w, 0.13), (0.55, 0, z), "b")
        for sd, s in SIDES:
            d.box(f"rq{i}{sd}", (0.55, 0.14, 0.13), (0.32, w / 2 * s, z), "b")
    d.box("rs", (0.16, 0.2, 1.3), (0.6, 0, 4.45), "b")
    # Mantel: Schulterkragen und zerrissene Bahnen, vorne offen
    d.joint("Cloak", "Body", (-0.1, 0, 4.0))
    d.box("kr", (1.35, 2.3, 0.5), (-0.25, 0, 5.3), "g")
    d.box("kr2", (1.7, 1.7, 0.4), (-0.3, 0, 5.2), "g")
    d.box("mr", (0.9, 1.7, 1.5), (-0.55, 0, 4.4), "g")
    for i in range(9):
        a = math.radians(48 + 33 * i)
        n = (math.cos(a), math.sin(a), 0)
        A = (-0.25 + n[0] * 0.62, n[1] * 0.78, 5.1)
        B = (-0.25 + n[0] * 1.0, n[1] * 1.15, 3.7)
        C = (-0.5 + n[0] * 1.55, n[1] * 1.6, 2.35 - 0.35 * (i % 2))
        r = "g" if i % 2 == 0 else "gd"
        t = (-n[1], n[0], 0)
        n1, n2 = norm(cross(t, vsub(A, B))), norm(cross(t, vsub(B, C)))
        plate(d, f"ma{i}", A, B, 0.76, 0.14, n1, r, "Cloak")
        plate(d, f"mb{i}", vadd(B, (0, 0, 0.06)), vlerp(B, C, 0.62), 0.86, 0.13, n2, r, "Cloak")
        blade(d, f"mc{i}", vlerp(B, C, 0.6), vadd(C, vmul(n, 0.15)), 0.86, n2, 0.13, r, "Cloak")
    # Drachenschwanz statt Beinen
    T = smooth([(-0.2, 0, 3.6), (-0.05, 0, 2.5), (-0.5, 0, 1.45), (-1.6, 0.35, 0.7), (-3.1, 0.3, 0.65), (-4.3, -0.4, 1.3),
                (-4.8, -0.7, 2.2)], 9)
    par = "Body"
    for i in range(9):
        if i % 2 == 0:
            d.joint(f"Tail{i // 2 + 1}", par, T[i])
            par = f"Tail{i // 2 + 1}"
        x = norm(vsub(T[i + 1], T[i]))
        z = norm(cross((0, 1, 0), x))
        z = z if dot(z, vsub(T[i], (-1.8, 0, 3.0))) > 0 or i > 8 else z
        w = 0.96 - 0.08 * i
        up = vmul(z, -1)                                                   # Rücken: aussen am Bogen
        d.beam(f"ta{i}", T[i], T[i + 1], w, w, "gd", par, up=up, extend=0.2)
        a, b = vlerp(T[i], T[i + 1], 0.3), vlerp(T[i], T[i + 1], 0.75)
        d.beam(f"tw{i}", vadd(a, vmul(up, w * 0.36)), vadd(b, vmul(up, w * 0.36)), w * 0.62, w * 0.5, "b", par, up=up)      # Wirbel
        if i > 1:
            m = vadd(vlerp(T[i], T[i + 1], 0.5), vmul(up, w * 0.5))
            blade(d, f"tz{i}", m, vadd(m, vadd(vmul(up, 0.42), vmul(x, 0.32))), 0.36, (0, 1, 0), 0.16, "b", par)
    e, v = T[9], norm(vsub(T[9], T[8]))
    blade(d, "ts0", vadd(e, vmul(v, -0.1)), vadd(e, vadd(vmul(v, 1.0), (0.75, 0, 0.1))), 0.6, (0, 1, 0), 0.16, "gl", par)      # Sichelspitze
    blade(d, "ts1", vadd(e, vmul(v, 0.05)), vadd(e, vadd(vmul(v, 0.8), (0.5, 0, 0.05))), 0.28, (0, 1, 0), 0.24, "am", par)
    # Kopf: Knochenschädel in der Kapuze
    d.joint("Neck", "Body", (0, 0, 5.35))
    d.beam("ne", (-0.15, 0, 5.2), (0.15, 0, 6.0), 0.7, 0.75, "gdd", "Neck")
    k = dhead(d, (0.35, 0, 5.75), pitch(-8), 1.4, parent="Neck", jaw_open=18, skull=(0.85, 0.8, 0.62), snout=(0.9, 0.52, 0.34),
              bridge=0.7, taper=0.78, nose="flat", brow=24, eye=1.25, eye_z=0.55, upper=5, lower=4, tooth=0.14, fang=1.2, cheek=False,
              main="b", top="b", lip="gl", under="gl", socket="gdd")
    k.box("in", (0.7, 1.0, 0.95), (-0.32, 0, 0.36), "gdd")                 # dunkles Kapuzeninnere
    for sd, s in SIDES:
        k.box(f"kw{sd}", (0.75, 0.16, 1.05), (-0.42, s * 0.6, 0.3), "g", r=roll(-7 * s))
        k.box(f"kx{sd}", (0.62, 0.78, 0.17), (-0.42, s * 0.3, 0.98), "g", r=rot(pitch(6), roll(-32 * s)))        # Dach
        k.box(f"ky{sd}", (0.45, 0.8, 0.2), (0.08, s * 0.31, 1.03), "gl", r=rot(pitch(6), roll(-32 * s)))         # Vordersaum
        k.horn(f"ho{sd}", (-0.1, s * 0.45, 0.85), (-0.45, s * 0.7, 0.8), 1.35, 0.25, 3, 26, (0, -1, 0), "gdd", "b", 0.5)
    k.box("kh", (0.2, 1.0, 1.05), (-0.75, 0, 0.35), "g")
    k.blade("kz", (-0.55, 0, 0.85), (-1.75, 0, 0.55), 1.0, (0, 1, 0), 0.5, "gd")      # Zipfel nach hinten
    # Sichelarme
    for sd, s in SIDES:
        S, E, H = (mirror(p, s) for p in ((-0.1, 1.05, 5.2), (-0.15, 2.0, 4.35), (1.0, 2.35, 4.35)))
        a, b, c = f"ArmUpper{sd}", f"ArmLower{sd}", f"Scythe{sd}"
        d.joint(a, "Body", S), d.joint(b, a, E), d.joint(c, b, H)
        d.box(f"sp{sd}", (0.95, 0.85, 0.6), vadd(S, (0, 0.08 * s, 0.1)), "g", a, rot=roll(-28 * s))
        d.spike(f"sq{sd}", 0.34, 0.65, vadd(S, (0, 0.25 * s, 0.3)), (-0.2, 0.6 * s, 1), "b", a)
        d.beam(f"ao{sd}", S, E, 0.46, 0.5, "gd", a, extend=0.2)
        d.beam(f"au{sd}", E, H, 0.38, 0.4, "b", b, extend=0.25)
        d.beam(f"am{sd}", vlerp(E, H, 0.05), vlerp(E, H, 0.6), 0.62, 0.66, "g", b)     # Ärmel
        blade(d, f"af{sd}", vadd(vlerp(E, H, 0.3), (0, 0, -0.25)), vadd(vlerp(E, H, 0.1), (-0.2, 0, -1.15)), 0.75, (0, 1, 0), 0.12, "gd", b)
        d.box(f"ha{sd}", (0.42, 0.46, 0.46), H, "gdd", c)
        # Sichel: Bogen aus breiten Platten, innen glühende Schneide
        Q = smooth([vadd(H, q) for q in ((0.05, 0, 0.25), (0.35, 0.12 * s, 1.35), (1.25, 0.05 * s, 2.05), (2.35, -0.15 * s, 1.75),
                                         (3.0, -0.35 * s, 0.75))], 5)
        Wd = (0.44, 0.58, 0.6, 0.46)
        for i in range(4):
            v = norm(vsub(Q[i + 1], Q[i]))
            o = norm(cross((0, 1, 0), v))                                  # zur Innenseite des Bogens
            o = o if dot(o, vsub(vadd(H, (1.1, 0, 0.3)), Q[i])) > 0 else vmul(o, -1)
            nr = norm(cross(v, o))
            plate(d, f"si{sd}{i}", vadd(Q[i], vmul(v, -0.1)), vadd(Q[i + 1], vmul(v, 0.1)), Wd[i], 0.16, nr, "gl", c)
            plate(d, f"sk{sd}{i}", vadd(vadd(Q[i], vmul(v, 0.02)), vmul(o, Wd[i] * 0.5)), vadd(Q[i + 1], vmul(o, Wd[min(3, i + 1)] * 0.5)),
                  0.15, 0.1, nr, "am", c)
        v = norm(vsub(Q[5], Q[4]))
        blade(d, f"sx{sd}", vadd(Q[4], vmul(v, -0.05)), vadd(Q[5], vmul(v, 0.25)), 0.5, (0, 1, 0), 0.16, "gl", c)
    # zerfetzte Flügel, hoch hinter den Schultern
    bat_wing(d, (-0.7, 0.5, 5.0), (-1.3, 1.5, 6.3), (-1.1, 2.5, 7.4), [(-1.7, 4.6, 8.3), (-2.0, 4.7, 6.4), (-2.1, 3.7, 4.9)],
             (-1.0, 0.5, 4.1), bone=0.2, th=0.08, sag=0.5, inner_sag=0.5, membrane="bd", bone_role="b", finger_role="b", claw="gdd")
    return finish(d, never=("si", "sk", "sx"))

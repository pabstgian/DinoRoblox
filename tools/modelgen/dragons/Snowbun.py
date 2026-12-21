"""Snowbun – Eis-Insel, Rare, Grösse 3. Schneedrache mit Eisblütenflügeln und Sprungbeinen.

Erkennungsmerkmal: grosse Flügel, die sich vom Handgelenk als Eisblüte aus fünf breiten Blättern öffnen und mit Haut bis zum Rumpf
geschlossen sind; Sprunghaltung (Brust hoch), breite gebogene Ohrflossen, Schwanz mit Schneeflocke. Weiss mit Flieder.
Gelenke: Neck2, Ear L/R, Wing/WingTip L/R, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.93, 0.92, 1.0),             # g   Schneeweiss mit Fliederhauch
    light=(0.60, 0.92, 1.0),       # gl  Eis
    dark=(0.68, 0.55, 0.94),       # gd  Flieder
    darker=(0.40, 0.30, 0.68),     # gdd Violett
    belly=(0.82, 0.74, 0.99),      # b   Bauch, Blütenspitzen hellflieder
    belly_dark=(1.0, 1.0, 1.0),    # bd  Reinweiss
    mouth=(0.95, 0.45, 0.66),
    eye=(0.25, 0.95, 1.0),
)


def build():
    d = Dino("Snowbun", PAL, "Ceratopsian", 0.45)
    d.joint("Body", "Root", (-0.6, 0, 1.9))
    # Körper steigt nach vorne an wie vor dem Absprung
    torso(d, [(-1.55, 0, 1.6), (-0.7, 0, 1.75), (0.45, 0, 2.35), (0.95, 0, 3.0)], [(1.25, 1.2), (1.0, 0.95), (1.4, 1.35), (0.82, 0.86)], n=5)
    for i, (x, z) in enumerate(((0.2, 2.95), (-0.5, 2.45), (-1.25, 2.2))):       # Rückenzacken
        blade(d, f"rz{i}", (x + 0.14, 0, z - 0.14), (x - 0.42, 0, z + 0.62), 0.55, (0, 1, 0), 0.17, "gd")
    # Hals
    N = smooth([(0.8, 0, 2.8), (1.3, 0, 3.35), (1.55, 0, 4.1)], 3)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    nj = ["Neck", "Neck", "Neck2"]
    tube(d, "ne", N, [(0.8, 0.84), (0.7, 0.72), (0.62, 0.64)], "g", nj, up=(-1, 0, 0))
    for i in range(3):
        a, b = N[i], N[i + 1]
        f = norm(cross((0, 1, 0), vsub(b, a)))
        d.beam(f"nb{i}", vadd(a, vmul(f, 0.42 - 0.05 * i)), vadd(b, vmul(f, 0.38 - 0.05 * i)), 0.48, 0.14, "b", nj[i], up=f, extend=0.04)
        if i < 2:
            c = vadd(vlerp(a, b, 0.5), vmul(f, -0.32))
            blade(d, f"nz{i}", c, vadd(c, vadd(vmul(f, -0.45), (-0.2, 0, -0.05))), 0.42, (0, 1, 0), 0.15, "gd", nj[i])
    # Kopf
    k = dhead(d, (1.7, 0, 3.95), pitch(-5), 1.2, parent="Neck2", jaw_open=13, skull=(0.95, 0.92, 0.72), snout=(0.88, 0.56, 0.36),
              bridge=0.7, taper=0.78, nose="bump", brow=12, eye=1.3, eye_z=0.54, round_eye=True, upper=3, lower=2, fang=1.2, tooth=0.11,
              jaw=(0.94, 0.17), cheek=False, top="gd", lip="b", under="b")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (0.02, s * 0.26, 0.68), (-0.7, s * 0.25, 0.9), 1.2, 0.23, 2, 24, (0, -1, 0), role="gdd", tip_role="gl")
        je = f"Ear{sd}"                                        # breite Ohrflosse, biegt sich nach unten
        A, M, Z = k.p((-0.08, s * 0.44, 0.42)), k.p((-0.8, s * 0.85, 0.6)), k.p((-1.55, s * 1.0, 0.3))
        d.joint(je, "Head", A)
        nr = norm((0.35, 0.75 * s, 0.65))
        plate(d, f"ea{sd}", A, M, 0.52, 0.14, nr, "g", je)
        plate(d, f"ec{sd}", vadd(A, vmul(nr, 0.05)), vlerp(A, M, 0.94), 0.24, 0.12, nr, "gd", je)
        blade(d, f"eb{sd}", vlerp(M, A, 0.04), Z, 0.52, nr, 0.14, "gd", je)
    # Eisblütenflügel: Arm bis zur Blütenmitte, fünf Blätter, Haut vom untersten Blatt zum Rumpf
    S0, E0, W0, R0 = (0.4, 0.52, 2.8), (-0.05, 1.2, 3.8), (0.25, 1.85, 4.6), (-1.1, 0.5, 2.3)
    u1, u2 = norm((-0.6, 0.8, 0.1)), (0.22, -0.3, 0.9)
    u2 = norm(vsub(u2, vmul(u1, dot(u2, u1))))
    n0 = norm(cross(u1, u2))
    for sd, s in SIDES:
        S, E, W, Ro, nr = (mirror(p, s) for p in (S0, E0, W0, R0, n0))
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", S), d.joint(jt, jw, W)
        d.beam(f"wa{sd}", S, E, 0.34, 0.34, "gd", jw, extend=0.2)
        d.beam(f"wb{sd}", E, W, 0.28, 0.28, "gd", jw, extend=0.15)
        low = None
        for i, (a, L) in enumerate(((46, 3.3), (18, 3.5), (-10, 3.2), (-38, 2.8), (-68, 2.4))):
            a = math.radians(a)
            u = mirror(vadd(vmul(u1, math.cos(a)), vmul(u2, math.sin(a))), s)
            o = vadd(W, vmul(nr, 0.05 * (i % 2)))
            m = vadd(o, vmul(u, L * 0.6))                      # Blatt: schmal an der Mitte, breit aussen, spitz
            blade(d, f"wp{sd}{i}", m, vadd(o, vmul(u, -0.25)), 1.36, nr, 0.11, "gl" if i % 2 == 0 else "bd", jt)
            blade(d, f"wt{sd}{i}", vadd(m, vmul(u, -0.01)), vadd(o, vmul(u, L)), 1.36, nr, 0.11, "b", jt)
            d.beam(f"wr{sd}{i}", vadd(o, vmul(nr, 0.05)), vadd(o, vadd(vmul(nr, 0.05), vmul(u, L * 0.78))), 0.13, 0.1, "gd", jt, up=nr)
            low = vadd(o, vmul(u, L * 0.72))
        tri(d, f"wi{sd}", W, low, E, 0.08, "gl", jw), tri(d, f"wj{sd}", E, low, Ro, 0.08, "gl", jw), tri(d, f"wl{sd}", E, Ro, S, 0.08, "gl", jw)
        gem(d, f"wg{sd}", vadd(W, vmul(nr, 0.14)), u2, nr, 0.62, 0.24, "am", jt)
    # Schwanz mit Schneeflocke
    T = smooth([(-1.75, 0, 1.55), (-2.8, 0, 1.0), (-3.9, 0, 0.95), (-4.7, 0, 1.7)], 5)
    for i, a in enumerate((0, 2, 4)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[a])
    js = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3"]
    tube(d, "ta", T, [(0.92, 0.88), (0.72, 0.68), (0.54, 0.52), (0.4, 0.38), (0.3, 0.3)], "g", js)
    for i in (1, 2, 3):
        blade(d, f"tz{i}", vadd(T[i], (0.12, 0, 0.18)), vadd(T[i], (-0.28, 0, 0.75 - 0.05 * i)), 0.42, (0, 1, 0), 0.15, "gd", js[i])
    v = norm(vsub(T[5], T[4]))
    c = vadd(T[5], vmul(v, 0.65))
    up = norm(cross(v, (0, 1, 0)))
    for i in range(6):
        a = math.radians(60 * i)
        u = norm(vadd(vmul(v, math.cos(a)), vmul(up, math.sin(a))))
        d.beam(f"sf{i}", c, vadd(c, vmul(u, 0.85)), 0.16, 0.16, "gl", "Tail3")
        gem(d, f"sg{i}", vadd(c, vmul(u, 0.72)), u, (0, 1, 0), 0.4, 0.2, "bd", "Tail3")
    gem(d, "sm", c, v, (0, 1, 0), 0.5, 0.26, "gd", "Tail3")
    for sd, s in SIDES:                                        # hinten starke Sprungbeine, vorne schlank
        drake_leg(d, sd, s, (-1.35, 0.6, 1.6), (-0.95, 0.85, 0.95), (-1.05, 0.9, 0.14), 0.84, toes=2, dark="gd", nail="gdd", claw=0.3, bend=1.2, foot=1.1)
        drake_leg(d, sd, s, (0.55, 0.58, 2.2), (0.6, 0.72, 1.2), (0.85, 0.74, 0.12), 0.58, ("FrontUpper", "FrontLower", "FrontFoot"),
                  toes=2, dark="gd", nail="gdd", pre="v", claw=0.32, front=True)
    return finish(d, never=("wp", "wt", "wi", "wj", "wl"))

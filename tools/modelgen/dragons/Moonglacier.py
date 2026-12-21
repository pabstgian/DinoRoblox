"""Moonglacier – Hybrid Eis + Kristall, Mythic, Grösse 9. Gletscherdrache, der sich zum Abheben aufrichtet.

Erkennungsmerkmal: EIN grosser leuchtender Halbmond, den die beiden Hörner über dem Kopf bilden. Weisser Gletscherkörper, violette
Kristalle, breite Schwingen aus überlappenden Eisplatten. Gelenke: Neck, Neck2, Neck3, ArmUpper/ArmLower/Hand, Wing/WingTip L/R, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.85, 0.93, 1.0),             # g   Gletscherweiss
    light=(0.58, 0.84, 1.0),       # gl  Eisblau
    dark=(0.58, 0.34, 0.92),       # gd  Kristallviolett
    darker=(0.24, 0.16, 0.50),     # gdd Nachtviolett
    belly=(0.72, 0.90, 1.0),       # b   Blaueis
    belly_dark=(0.30, 0.55, 0.92), # bd  tiefes Gletscherblau
    mouth=(0.90, 0.40, 0.62),
    eye=(0.80, 0.68, 1.0),         # am  Mondlicht
)


def build():
    d = Dino("Moonglacier", PAL, "BigTheropod", 0.58)
    d.joint("Body", "Root", (-0.4, 0, 3.8))
    torso(d, [(-1.9, 0, 2.9), (-0.85, 0, 3.45), (0.65, 0, 4.6), (1.4, 0, 5.6)], [(1.5, 1.45), (1.25, 1.2), (2.0, 1.95), (1.15, 1.2)], n=5, belly="b", belly2="gl", keel=0.22)
    for i, (x, z, L) in enumerate(((-0.15, 5.35, 1.5), (-1.05, 4.6, 1.3), (-1.85, 3.95, 1.05))):       # violetter Kristallgrat
        crystal(d, f"kg{i}", (x + 0.25, 0, z - 0.2), (-0.8, 0, 0.75), L, 0.5, "gd", "Body", cut=0.6)
    for sd, s in SIDES:                                        # Kristallplatten an den Schultern
        gem(d, f"sg{sd}", (0.7, 1.02 * s, 4.65), norm((0.6, 0, 1)), (0, s, 0), 1.15, 0.18, "gd")
        gem(d, f"sh{sd}", (0.7, 1.1 * s, 4.65), norm((0.6, 0, 1)), (0, s, 0), 0.6, 0.18, "am")
    # Hals
    N = smooth([(1.2, 0, 5.3), (2.05, 0, 6.2), (1.95, 0, 7.4), (2.15, 0, 8.4), (3.0, 0, 9.0)], 5)
    J = ["Neck", "Neck", "Neck2", "Neck2", "Neck3"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2]), d.joint("Neck3", "Neck2", N[4])
    Z = (1.15, 1.0, 0.88, 0.8, 0.78)
    for i in range(5):
        a, b, w = N[i], N[i + 1], Z[i]
        d.beam(f"ne{i}", a, b, w * 0.94, w, "g", J[i], up=(-1, 0, 0.3), extend=0.3 * w)
        f = norm(cross((0, 1, 0), vsub(b, a)))
        o = vmul(f, w * 0.5)
        d.beam(f"nb{i}", vadd(a, o), vadd(b, o), w * 0.62, 0.17, "b" if i % 2 else "gl", J[i], up=f, extend=0.03)
        c = vadd(vlerp(a, b, 0.5), vmul(o, -0.8))
        crystal(d, f"nk{i}", c, vadd(vmul(f, -1), vmul(norm(vsub(b, a)), -0.5)), 0.95 - 0.08 * i, 0.36, "gd", J[i], cut=0.6)
    k = dhead(d, (3.15, 0, 8.7), pitch(-10), 1.55, parent="Neck3", jaw_open=17, skull=(0.95, 0.86, 0.66), snout=(1.1, 0.58, 0.36), bridge=0.6, taper=0.78,
              nose="bump", brow=20, eye=1.15, upper=3, lower=2, fang=1.4, top="bd", lip="bd", under="b", cheek=False)
    # der Halbmond: beide Hörner zusammen, Hälften leicht nach hinten gefaltet (auch von der Seite sichtbar)
    c0, R0 = k.p((-0.2, 0, 2.0)), 2.25
    up, n = norm((-0.28, 0, 1)), 5
    A = [-90 + (112 / n) * i for i in range(n + 1)]
    W = (1.3, 1.2, 1.0, 0.74, 0.44)
    for sd, s in SIDES:
        sw = norm((-0.5, s, 0))
        fw = norm(cross(sw, up))

        def pt(a, r, sw=sw):
            a = math.radians(a)
            return vadd(c0, vadd(vmul(sw, r * math.cos(a)), vmul(up, r * math.sin(a))))
        for i in range(n):
            w = W[i]
            a, b = pt(A[i], R0 - w / 2), pt(A[i + 1], R0 - w / 2)
            plate(d, f"mo{sd}{i}", vlerp(a, b, -0.06), vlerp(a, b, 1.06), w, 0.44 - 0.03 * i, fw, "am", "Head")
            a, b = pt(A[i], R0 + 0.06), pt(A[i + 1], R0 + 0.06)
            plate(d, f"mr{sd}{i}", vlerp(a, b, -0.03), vlerp(a, b, 1.03), 0.2, 0.56 - 0.03 * i, fw, "gd", "Head")
        blade(d, f"mt{sd}", pt(A[n], R0 - 0.12), pt(A[n] + 32, R0 + 0.15), 0.42, fw, 0.28, "am", "Head")
        k.blade(f"oh{sd}", (-0.2, s * 0.4, 0.3), (-0.95, s * 0.95, 0.1), 0.42, (0.3, 0, 1), 0.11, "bd")
    # Schwingen aus Eisplatten: Arm, 5 Handplatten, 3 Armplatten
    S, E, H = (0.3, 0.95, 5.3), (-0.8, 2.5, 7.3), (-0.1, 4.4, 9.1)
    R1, R2 = (-1.4, 0.7, 3.9), (-3.0, 2.9, 5.2)               # Haut unter den Armplatten
    nr = norm((0.62, 0.55, 0.35))
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        q = [mirror(p, s) for p in (S, E, H)]
        d.joint(jw, "Body", q[0]), d.joint(jt, jw, q[2])
        d.beam(f"wa{sd}", q[0], q[1], 0.6, 0.6, "g", jw, extend=0.35)
        d.beam(f"wb{sd}", q[1], q[2], 0.48, 0.48, "g", jw, extend=0.25)
        crystal(d, f"wk{sd}", vadd(q[2], (0, 0, -0.2)), (0.35, 0.25 * s, 1), 1.3, 0.5, "gd", jt, cut=0.6)
        for nm, tr3 in (("wi", (S, E, R1)), ("wj", (E, R2, R1)), ("wl", (E, H, R2))):
            tri(d, nm + sd, *(mirror(p, s) for p in tr3), 0.1, "bd", jw)
        for i in range(5):                                     # Handplatten
            t = i / 4
            v = (-0.35 - 0.62 * t, 0.62 - 0.1 * t, 0.72 - 1.35 * t)
            v = norm(vsub(v, vmul(nr, dot(v, nr))))
            a = vadd(H, vmul(nr, 0.05 * (i % 2)))
            feather(d, f"wf{sd}{i}", mirror(a, s), mirror(v, s), mirror(nr, s), 4.9 - 0.45 * i, 1.35, 0.13, "gl" if i % 2 else "b", "gd", jt, body=0.7)
        for i in range(3):                                     # Armplatten
            a = vadd((vlerp(H, E, 0.45), vlerp(H, E, 0.95), vlerp(E, S, 0.4))[i], vmul(nr, 0.05 * (i % 2)))
            v = (-0.85, 0.28 - 0.12 * i, -0.75)
            v = norm(vsub(v, vmul(nr, dot(v, nr))))
            feather(d, f"wg{sd}{i}", mirror(a, s), mirror(v, s), mirror(nr, s), 3.3 - 0.35 * i, 1.35, 0.13, "gl" if i % 2 == 0 else "b", "gd", jw, body=0.7)
    # Beine: abgestossen, kräftig; Vorderbeine angezogen
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.45, 0.85, 2.95), (-1.2, 1.05, 1.6), (-1.3, 1.12, 0.2), 1.2, dark="bd", nail="gd", claw=0.34, foot=1.15, scale="gd")
        A_, B_, C_ = (1.05, 0.95 * s, 4.5), (1.25, 1.45 * s, 3.45), (2.35, 1.3 * s, 3.55)
        ju, jl, jh = f"ArmUpper{sd}", f"ArmLower{sd}", f"Hand{sd}"
        d.joint(ju, "Body", A_), d.joint(jl, ju, B_), d.joint(jh, jl, C_)
        d.beam(f"au{sd}", A_, B_, 0.66, 0.78, "g", ju, extend=0.25)
        d.beam(f"al{sd}", B_, C_, 0.52, 0.56, "g", jl, extend=0.2)
        d.box(f"ah{sd}", (0.55, 0.6, 0.36), vadd(C_, (0.15, 0, -0.05)), "bd", jh, rot=pitch(20))
        for i in range(3):
            d.spike(f"ak{sd}{i}", 0.24, 0.7, vadd(C_, (0.38, (i - 1) * 0.21, -0.12)), (0.75, (i - 1) * 0.2, -0.7), "gd", jh)
    # Schwanz als Gegengewicht, Spitze: Kristalldruse
    T = smooth([(-2.0, 0, 2.8), (-3.4, 0, 1.75), (-5.0, 0, 1.2), (-6.7, 0, 1.5), (-7.9, 0, 2.7)], 6)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail4"]
    for i, a in enumerate((0, 2, 4, 5)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[a])
    tube(d, "ta", T, [(1.2, 1.15), (1.0, 0.95), (0.8, 0.78), (0.64, 0.62), (0.5, 0.48), (0.38, 0.38)], "g", J)
    for i in range(1, 6):
        crystal(d, f"tk{i}", vadd(T[i], (0, 0, 0.36 - 0.05 * i)), (-0.7, 0, 1), 1.15 - 0.1 * i, 0.38 - 0.02 * i, "gd", J[i], cut=0.6)
    v = norm(vsub(T[6], T[5]))
    for i, (y, z, L) in enumerate(((0, 0, 1.9), (0.7, 0.1, 1.3), (-0.7, 0.1, 1.3), (0, 0.8, 1.2), (0, -0.8, 1.1))):
        crystal(d, f"ts{i}", vadd(T[6], vmul(v, -0.2)), norm(vadd(v, (-0.5 * z, y, 0.6 * z))), L, 0.42, "gd" if i else "am", "Tail4", cut=0.6)
    for p in d.parts:                                          # Eisblaues Band über den Rücken
        if p.name[:2] == "tk" and p.joint == "Body":
            p.role = "gl"
    return finish(d, first=("lto", "lcl", "hlt", "hut"), never=("mo", "mr", "mt", "wf", "wg", "wi", "wj", "wl", "ne", "ta", "hsk"))

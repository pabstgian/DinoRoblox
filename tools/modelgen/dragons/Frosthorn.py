"""Frosthorn – Hybrid Kristall + Eis, Legendary, Grösse 7. Eisweisser Stürmer mit zwei riesigen Eishörnern.

Erkennungsmerkmal: zwei gewaltige Hörner aus klarem Eis mit leuchtend violettem Kern, die von den Schläfen im Bogen nach vorne
schwingen; darunter ein Eiszapfen-Bart. Gewölbter Stierhals, eine Vorderpranke scharrt, nach hinten gepfeilte Amethystflügel mit Eisrand.
Gelenke zusätzlich: Neck2, HornL/R, WingL/R, WingTipL/R, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.80, 0.92, 1.0),             # g   Eisweiss
    light=(0.42, 0.84, 0.98),      # gl  klares Eis
    dark=(0.56, 0.30, 0.90),       # gd  Amethyst
    darker=(0.25, 0.14, 0.50),     # gdd dunkler Amethyst
    belly=(1.0, 1.0, 1.0),         # b   Reif
    belly_dark=(0.76, 0.56, 1.0),  # bd  helles Violett
    mouth=(0.86, 0.36, 0.70), mouth_dark=(0.46, 0.16, 0.46),
    eye=(0.84, 0.32, 1.0),         # am  violetter Kern (leuchtet)
)
FR = ("FrontUpper", "FrontLower", "FrontFoot")


def hals(d, N, S, J, zacke):
    """Hals: Quader, Bauchplatten vorne, Kristallzacken im Nacken."""
    for i in range(len(N) - 1):
        a, b, w = N[i], N[i + 1], S[i]
        v = norm(vsub(b, a))
        n = norm(cross(v, (0, 1, 0)))                              # zum Nacken
        n = n if n[2] - n[0] > 0 else vmul(n, -1)
        d.beam(f"ne{i}", a, b, w * 0.96, w, "g", J[i], up=n, extend=0.2 * w)
        o = vmul(n, -0.5 * w)
        d.beam(f"nb{i}", vadd(vlerp(a, b, 0.05), o), vadd(vlerp(a, b, 0.93), o), w * 0.62, 0.16, "bd", J[i], up=n)
        if i == 1:
            continue
        m = vadd(vlerp(a, b, 0.45), vmul(n, 0.36 * w))
        blade(d, f"nz{i}", m, vadd(m, vadd(vmul(n, zacke), vmul(v, -0.5 * zacke))), 0.6, (0, 1, 0), 0.2, "gd", J[i])


def build():
    d = Dino("Frosthorn", PAL, "Ceratopsian", 0.6)
    d.joint("Body", "Root", (-0.3, 0, 2.6))
    B = [(-2.0, 0, 2.45), (-0.95, 0, 2.55), (0.75, 0, 2.9), (1.6, 0, 3.5)]
    torso(d, B, [(1.45, 1.45), (1.2, 1.15), (1.95, 2.05), (1.35, 1.45)], n=5, belly="bd", belly2="gl", shoulder="gl")
    N = smooth([(1.4, 0, 3.4), (2.2, 0, 4.2), (2.4, 0, 5.3), (3.2, 0, 5.95)], 4)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    hals(d, N, (1.4, 1.2, 1.06, 0.98), ("Neck", "Neck", "Neck2", "Neck2"), 0.85)
    for i, (x, z, L) in enumerate(((0.75, 3.8, 1.1), (-0.3, 3.3, 1.0), (-1.45, 3.05, 0.85))):   # Amethystgrat
        blade(d, f"rz{i}", (x + 0.15, 0, z - 0.15), (x - 0.55, 0, z + L), 0.75, (0, 1, 0), 0.24, "gd")
    k = dhead(d, (3.35, 0, 5.7), pitch(-16), 1.5, parent="Neck2", jaw_open=18, skull=(1.0, 0.98, 0.72), snout=(1.1, 0.6, 0.38), bridge=0.65,
              taper=0.8, nose="bump", brow=24, eye=1.15, eye_x=0.32, eye_z=0.52, upper=3, lower=1, fang=1.5, tooth=0.14, jaw=(0.92, 0.2),
              cheek=False, top="gl", lip="gl", under="bd")
    # Eishörner: aussen klares Eis, innen violetter Kern (als leuchtender Grat sichtbar)
    for sd, s in SIDES:
        A = k.p((-0.12, s * 0.42, 0.5))
        d.joint(f"Horn{sd}", "Head", A)
        P = smooth([A, vadd(A, (-0.45, 0.95 * s, 0.45)), vadd(A, (0.6, 1.85 * s, 0.7)), vadd(A, (2.4, 1.85 * s, 0.8)), vadd(A, (4.1, 1.3 * s, 2.0))], 6)
        for i in range(5):
            q = 0.86 - 0.105 * i
            d.beam(f"hi{sd}{i}", P[i], P[i + 1], q, q * 0.72, "gl", f"Horn{sd}", extend=q * 0.35)
            if i:
                d.beam(f"hc{sd}{i}", P[i], P[i + 1], q * 0.36, q * 0.94, "am", f"Horn{sd}", extend=0.05)
        blade(d, f"ht{sd}", vlerp(P[5], P[4], 0.15), vadd(P[6], vmul(norm(vsub(P[6], P[5])), 0.3)), 0.46, (0, 1, 0), 0.3, "am", f"Horn{sd}")
        k.box(f"hr{sd}", (0.5, 0.42, 0.5), (-0.12, s * 0.44, 0.52), "gdd", r=roll(-35 * s))
        k.blade(f"oh{sd}", (-0.2, s * 0.44, 0.22), (-1.0, s * 0.95, 0.1), 0.42, (0.3, 0, 1), 0.12, "gd")
        # Eiszapfen-Bart
        for i, (x, L) in enumerate(((0.2, 0.62), (0.62, 0.85))):
            k.blade(f"ba{sd}{i}", (x, s * 0.24, -0.12), (x - 0.12, s * 0.3, -0.12 - L), 0.28, (0, 1, 0), 0.12, "gl" if i else "b", jaw=True)
    k.blade("bm", (0.98, 0, -0.14), (0.8, 0, -1.3), 0.36, (0, 1, 0), 0.2, "gl", jaw=True)
    # gepfeilte Amethystflügel, Finger enden in Eisspitzen
    W = (-0.1, 3.0, 6.4)
    tips = [(-3.0, 6.6, 8.3), (-4.0, 5.6, 6.2), (-3.7, 3.7, 4.4)]
    bat_wing(d, (0.55, 0.8, 3.8), (0.35, 2.0, 5.3), W, tips, (-1.7, 0.65, 3.05), bone=0.27, th=0.08, sag=0.12, inner_sag=0.14, membrane="gd",
             membrane2="bd", bone_role="g", finger_role="gl", claw="b")
    for sd, s in SIDES:
        for i, t in enumerate(tips):
            v = norm(vsub(t, W))
            blade(d, f"we{sd}{i}", mirror(vadd(t, vmul(v, -0.5)), s), mirror(vadd(t, vmul(v, 0.8)), s), 0.42, mirror((0.5, -0.4, 0.75), s), 0.14, "b", f"WingTip{sd}")
        for i, t in enumerate((0.3, 0.62)):                         # Eiszapfen am Vorderarm
            a = vlerp((0.35, 2.0, 5.3), W, t)
            blade(d, f"wz{sd}{i}", mirror(a, s), mirror(vadd(a, (0.35, 0.2, -0.95)), s), 0.32, (1, 0, 0), 0.14, "gl", f"Wing{sd}")
        drake_leg(d, sd, s, (-1.75, 0.7, 2.35), (-1.6, 0.9, 1.3), (-1.75 - 0.2 * s, 0.95, 0.17), 1.0, dark="gl", nail="gdd", claw=0.28, scale="gl")
    drake_leg(d, "R", -1, (0.95, 0.82, 2.6), (0.95, 1.0, 1.35), (0.95, 1.02, 0.16), 0.95, FR, dark="gl", nail="gdd", claw=0.28, pre="v", front=True)
    # linke Vorderpranke scharrt
    H, K, A, T = (0.95, 0.82, 2.6), (1.7, 1.0, 1.75), (1.75, 1.0, 0.95), (2.25, 1.02, 0.6)
    j = [f"{n}L" for n in FR]
    d.joint(j[0], "Body", H), d.joint(j[1], j[0], K), d.joint(j[2], j[1], A)
    d.beam("vthL", H, vlerp(H, K, 0.7), 0.95, 1.2, "g", j[0], extend=0.25)
    d.beam("vtkL", vlerp(H, K, 0.4), K, 0.76, 0.84, "g", j[0], extend=0.22)
    d.beam("vshL", K, A, 0.6, 0.62, "g", j[1], extend=0.25)
    d.beam("vfoL", A, T, 0.74, 0.4, "gl", j[2], extend=0.2)
    for i in range(3):
        d.spike(f"vclL{i}", 0.26, 0.5, vadd(T, (0.05, (i - 1) * 0.26, 0)), (0.8, (i - 1) * 0.2, -0.6), "gdd", j[2])
    # langer Schwanz, am Ende ein Eis-Amethyst-Speer
    T = smooth([(-1.95, 0, 2.45), (-3.3, 0, 1.7), (-4.8, 0, 1.3), (-6.2, 0, 1.75), (-7.0, 0, 2.8)], 6)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail4"]
    for i, a in enumerate((0, 2, 4, 5)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[a])
    tube(d, "ta", T, [(1.12 - 0.15 * i, 1.08 - 0.145 * i) for i in range(6)], "g", J)
    for i in range(5):
        if i % 2:
            continue
        m = vlerp(T[i], T[i + 1], 0.5)
        blade(d, f"tz{i}", vadd(m, (0.2, 0, 0.2)), vadd(m, (-0.4, 0, 0.95 - 0.07 * i)), 0.55, (0, 1, 0), 0.18, "gd", J[i])
    e, v = T[6], norm(vsub(T[6], T[5]))
    u = cross(v, (0, 1, 0))
    for i, (o, L, r) in enumerate(((0, 1.9, "am"), (0.75, 1.15, "gl"), (-0.75, 1.15, "gl"))):
        crystal(d, f"te{i}", vadd(e, vmul(v, -0.15)), vadd(v, vmul(u, o)), L, 0.42 if i == 0 else 0.32, r, "Tail4", tip_role="b" if i else "am", cut=0.6)
    return finish(d, never=("hi", "hc", "ht", "ne", "ta", "w", "ba", "bm", "te"))

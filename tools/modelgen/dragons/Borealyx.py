"""Borealyx – Eis-Insel, Legendary, Grösse 7. Federdrache: vorne Eisfedern, hinten kräftiger sandgoldener Löwenkörper.

Erkennungsmerkmal: zweifarbig (Eisweiss vorne, Sandgold hinten), steil aufgestellte Federschwingen, Federkragen,
Drachenschnauze mit goldenem Nasenhorn, Eishörner, Goldkrallen vorne, langer Drachenschwanz mit Eisquaste.
Gelenke: Wing/WingTip L/R, Neck2, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.88, 0.95, 1.0),             # g   Eisfeder weiss
    light=(0.45, 0.78, 1.0),       # gl  Eisblau
    dark=(0.86, 0.62, 0.32),       # gd  Sandgold (hinten)
    darker=(0.55, 0.34, 0.18),     # gdd Braun
    belly=(1.0, 0.86, 0.60),       # b   helles Fell
    belly_dark=(1.0, 0.72, 0.14),  # bd  Gold
    mouth=(0.90, 0.36, 0.40),
    eye=(0.30, 1.0, 0.95),
)


def build():
    d = Dino("Borealyx", PAL, "Sauropod", 0.85)
    d.joint("Body", "Root", (-0.3, 0, 2.7))
    # hinten Löwe (gd), vorne Federbrust (g), Rücken steigt nach vorne an
    d.box("hi", (1.55, 1.35, 1.35), (-1.55, 0, 2.35), "gd", rot=pitch(6))
    d.box("wa", (1.5, 1.05, 1.15), (-0.5, 0, 2.6), "gd", rot=pitch(16))
    d.box("ch", (1.6, 1.4, 1.65), (0.6, 0, 3.0), "g", rot=pitch(24))
    d.box("ch2", (1.1, 1.65, 1.15), (0.6, 0, 3.05), "g", rot=pitch(24))
    for i, (x, z, w, r) in enumerate(((1.3, 2.75, 0.9, "gl"), (0.95, 2.25, 0.95, "gl"), (0.1, 2.05, 0.8, "b"), (-0.45, 1.98, 0.75, "b"), (-1.0, 1.8, 0.8, "b"))):
        d.box(f"bp{i}", (0.55, w, 0.2), (x, 0, z), r, rot=pitch((62, 42, 16, 14, 8)[i]))
    for sd, s in SIDES:                                        # Federn greifen über das Fell
        for i, (z, L) in enumerate(((3.55, 1.0), (3.05, 1.15), (2.55, 0.95))):
            blade(d, f"ub{sd}{i}", (0.15, 0.68 * s, z), (0.15 - L, 0.72 * s, z - 0.35), 0.62, (0, 1, 0), 0.16, "g" if i != 1 else "gl")
    for i, (x, z, L) in enumerate(((-0.35, 3.25, 0.7), (-0.95, 3.02, 0.65), (-1.55, 2.95, 0.6))):   # Rückenzacken
        blade(d, f"rz{i}", (x + 0.1, 0, z - 0.1), (x - 0.5, 0, z + L), 0.55, (0, 1, 0), 0.2, "gl")
    # Hals: kurz, kräftig, mit Federkragen
    N = [(1.0, 0, 3.55), (1.5, 0, 4.3), (1.75, 0, 5.0)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    tube(d, "ne", N, [(1.0, 1.1), (0.82, 0.88)], "g", ["Neck", "Neck2"], up=(-1, 0, 0))
    mane(d, "ma", (1.2, 0, 3.8), (0.5, 0, 0.86), (-0.86, 0, 0.5), 0.52, 1.3, 10, 0.78, ("gl", "g"), "Neck", back=1.5, th=0.14)
    mane(d, "mb", (1.62, 0, 4.65), (0.35, 0, 0.93), (-0.93, 0, 0.35), 0.4, 1.05, 9, 0.62, ("g",), "Neck2", back=1.4, th=0.14)
    # Drachenkopf mit Nasenhorn
    k = dhead(d, (1.95, 0, 4.9), pitch(-4), 1.3, parent="Neck2", jaw_open=15, skull=(0.95, 0.9, 0.74), snout=(1.05, 0.64, 0.4),
              bridge=0.6, taper=0.82, nose="bump", brow=24, eye=1.15, eye_z=0.55, upper=4, lower=0, fang=1.5, tooth=0.14, jaw=(0.94, 0.21),
              top="gl", lip="gl", cheek=False, under="b")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.32, 0.68), (-0.8, s * 0.45, 0.75), 1.55, 0.26, 3, 18, (0, -1, 0), "gl", "b")
        k.blade(f"oh{sd}", (-0.15, s * 0.42, 0.42), (-0.95, s * 0.95, 0.55), 0.42, (0.3, 0.3 * s, 1), 0.12, "g")
    k.horn("nh", (k.a["xe"] - 0.3, 0, 0.42), (0.5, 0, 1), 0.85, 0.28, 2, 24, (0, -1, 0), "bd", "bd")
    for i, (x, L) in enumerate(((0.4, 0.55), (0.15, 0.75), (-0.1, 0.65))):         # Federkamm
        k.blade(f"ka{i}", (x, 0, 0.7), (x - 0.5, 0, 0.75 + L), 0.36, (0, 1, 0), 0.16, "bd" if i == 1 else "gl")
    # Schwingen: steil nach oben, Schwungfedern als Fächer
    for sd, s in SIDES:
        S, E, W = (0.4, 0.7 * s, 3.65), (-0.35, 2.0 * s, 4.7), (-0.1, 2.9 * s, 5.9)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", S), d.joint(jt, jw, W)
        d.beam(f"wa{sd}", S, E, 0.42, 0.46, "g", jw, extend=0.25)
        d.beam(f"wb{sd}", E, W, 0.34, 0.38, "g", jw, extend=0.2)
        d.box(f"wk{sd}", (0.42, 0.42, 0.42), W, "bd", jt, rot=pitch(45))
        d.spike(f"wc{sd}", 0.2, 0.5, W, (0.9, 0.1 * s, 0.4), "bd", jt)
        nr = norm((0.9, -0.12 * s, 0.35))
        for i in range(5):                                     # Handschwingen
            a = math.radians(84 - 26 * i)
            v = norm((-0.38, s * math.cos(a), math.sin(a)))
            feather(d, f"wf{sd}{i}", vadd(W, vmul(nr, 0.04 * (i % 2))), v, nr, (2.9, 3.1, 3.0, 2.7, 2.2)[i], 0.66, 0.09, "g", "gl", jt, body=0.6)
        for i in range(4):                                     # Armschwingen
            p = vlerp(W, E, 0.25 + 0.25 * i) if i < 3 else vlerp(E, S, 0.35)
            v = norm((-0.45, s * (0.62 - 0.2 * i), -0.95))
            feather(d, f"wg{sd}{i}", vadd(p, vmul(nr, 0.05 * (i % 2))), v, nr, 2.1 - 0.2 * i, 0.64, 0.09, "g" if i % 2 else "gl", "gl" if i % 2 else "bd", jw, body=0.6)
    # kräftige Drachenbeine: vorne Goldkrallen, hinten Pranken
    for sd, s in SIDES:
        drake_leg(d, sd, s, (0.75, 0.66, 2.55), (0.55, 0.8, 1.35), (0.85, 0.8, 0.17), 0.84, names=("FrontUpper", "FrontLower", "FrontFoot"),
                  pre="v", dark="gl", nail="bd", claw=0.3, foot=1.1, front=True, toes=2)
        blade(d, f"vf{sd}", (0.3, 0.86 * s, 1.9), (-0.15, 0.95 * s, 0.75), 0.66, (0, 1, 0), 0.18, "gl", f"FrontUpper{sd}")
        drake_leg(d, sd, s, (-1.6, 0.6, 2.2), (-1.2, 0.74, 1.2), (-1.75, 0.74, 0.17), 0.82, main="gd", dark="gdd", foot=1.1, toes=2)
    # langer Drachenschwanz mit Eisquaste
    T = smooth([(-2.15, 0, 2.3), (-3.3, 0, 1.6), (-4.6, 0, 1.5), (-5.6, 0, 2.3), (-5.7, 0, 3.4)], 6)
    for i, a in enumerate((0, 2, 4)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[a])
    js = [f"Tail{i // 2 + 1}" for i in range(6)]
    tube(d, "ta", T, [(0.72, 0.68), (0.56, 0.54), (0.46, 0.44), (0.38, 0.38), (0.32, 0.32), (0.28, 0.28)], "gd", js)
    for i in range(1, 5):
        blade(d, f"tz{i}", vadd(T[i], (0.15, 0, 0.15)), vadd(T[i], (-0.3, 0, 0.72)), 0.42, (0, 1, 0), 0.15, "gl", js[i])
    v = norm(vsub(T[6], T[5]))
    sv = norm(cross(v, (0, 1, 0)))
    for i, (a, b, L) in enumerate(((0, 0, 1.5), (0.5, 0, 1.15), (-0.5, 0, 1.15), (0, 0.6, 1.1), (0, -0.6, 1.1))):
        u = norm(vadd(v, vadd(vmul(sv, a), (0, b, 0))))
        blade(d, f"tq{i}", vadd(T[6], vmul(v, -0.2)), vadd(T[6], vmul(u, L)), 0.5, (0, 1, 0) if b == 0 else sv, 0.18, "g" if i == 0 else "gl", "Tail3")
    return finish(d, keep=160, never=("wf", "wg", "ta", "h", "nh"))

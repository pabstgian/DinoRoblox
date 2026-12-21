"""Yetidrake – Eis-Insel, Epic, Grösse 5. Zottiger Schneedrache mit kräftigen, langen Vorderbeinen.

Erkennungsmerkmal: weisser Zottelpelz über Schultern, Nacken und Vorderbeinen, darunter blaue Drachenhaut (Hals, Schwanz, Beine).
Hohe Schultern, abfallender Rücken, goldene Hörner und runde, wie Hände gespreizte blaue Lederflügel.
Gelenke: ArmUpper/ArmLower/Hand L/R (Vorderbeine), Wing/WingTip L/R, Neck, Neck2, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.95, 0.97, 1.0),             # g   Fellweiss
    light=(0.76, 0.87, 0.99),      # gl  Fell im Schatten
    dark=(0.26, 0.58, 0.94),       # gd  Blaue Haut
    darker=(0.13, 0.31, 0.66),     # gdd Dunkelblau
    belly=(0.60, 0.84, 1.0),       # b   Bauch hellblau
    belly_dark=(0.99, 0.78, 0.32), # bd  Horn (Gold)
    mouth=(0.90, 0.36, 0.50),
    eye=(1.0, 0.82, 0.25),         # am  Bernstein
)


def plates(d, pre, sign, wide=1.14, thick=0.16):
    """Brust- und Kehlplatten breiter und dicker, damit sie die Kanten des Rumpfs schliessen (sign = Aussenseite in lokal z)."""
    for p in d.parts:
        if p.name[:2] == pre and p.name[2:].isdigit():
            p.size = (p.size[0] * 1.16, p.size[1] * wide, p.size[2] + thick)
            p.pos = vadd(p.pos, vmul((p.rot[0][2], p.rot[1][2], p.rot[2][2]), sign * 0.06))


def build():
    d = Dino("Yetidrake", PAL, "BigTheropod", 0.62)
    d.joint("Body", "Root", (-0.2, 0, 2.5))
    torso(d, [(-1.5, 0, 2.05), (-0.65, 0, 2.4), (0.55, 0, 3.15), (1.25, 0, 3.8)], [(1.25, 1.2), (1.1, 1.05), (1.75, 1.7), (1.1, 1.15)], n=4, role="g", keel=0.16)
    for i, (x, z, w) in enumerate(((-0.2, 3.35, 0.7), (-0.85, 2.95, 0.66), (-1.45, 2.72, 0.6))):    # blaue Rückenzacken
        blade(d, f"rz{i}", (x + 0.2, 0, z - 0.2), (x - 0.55, 0, z + 0.65), w, (0, 1, 0), 0.22, "gd")
    # Hals blau, darüber weisse Mähne
    N = smooth([(1.1, 0, 3.7), (1.8, 0, 4.4), (2.1, 0, 5.2), (2.75, 0, 5.65)], 4)
    J = ["Neck", "Neck", "Neck2", "Neck2"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    for i, w in enumerate((1.02, 0.9, 0.82, 0.76)):
        a, b = N[i], N[i + 1]
        f = norm(cross((0, 1, 0), norm(vsub(b, a))))
        d.beam(f"ne{i}", a, b, w * 0.94, w, "gd", J[i], up=(-1, 0, 0.6), extend=0.3 * w)
        d.beam(f"nb{i}", vadd(a, vmul(f, w * 0.53)), vadd(b, vmul(f, w * 0.53)), w * 0.62, 0.14, "b", J[i], up=f)
    for r, (i, L, w, m, q, j) in enumerate(((0, 1.5, 1.2, 7, 0.6, "Neck"),)):
        mane(d, f"nm{r}", vlerp(N[i], N[i + 1], 0.55), vsub(N[i + 1], N[i]), (-1, 0, 0.5), q, L, m, w, ("g",), j, back=1.15, th=0.22, arc=(14, 166), stretch=1.1)
    for i, L in ((1, 1.0), (2, 0.95), (3, 0.85)):               # weisser Nackenkamm
        t = norm(vsub(N[i + 1], N[i]))
        o = norm(cross(t, (0, 1, 0)))
        p = vadd(vlerp(N[i], N[i + 1], 0.6), vmul(o, 0.36 if o[2] > 0 else -0.36))
        o = o if o[2] > 0 else vmul(o, -1)
        blade(d, f"nk{i}", p, vadd(p, vadd(vmul(o, 0.62), vmul(t, -L))), 0.72, (0, 1, 0), 0.34, "g", J[i])
    # Kopf: weisse Stirn und Wangen, blaue Schnauze
    plates(d, "tb", -1)
    plates(d, "nb", 1)
    k = dhead(d, (2.85, 0, 5.42), pitch(-8), 1.25, parent="Neck2", jaw_open=16, skull=(0.92, 0.94, 0.7), snout=(1.0, 0.62, 0.36), bridge=0.7,
              taper=0.84, nose="bump", brow=18, eye=1.2, eye_z=0.54, upper=4, lower=2, fang=1.4, tooth=0.14, cheek=False, main="g", top="g", lip="gdd", under="b", socket="gdd")
    for p in d.parts:
        if p.name in ("hsna", "hsnb", "hjw", "hjb"):
            p.role = "gd"
        elif p.name in ("hno", "hbrt"):
            p.role = "gdd"
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.08, s * 0.32, 0.62), (-0.55, s * 0.8, 0.6), 1.45, 0.29, 3, -26, (0.2, 0.9 * 1, 0), "bd", "w")
        k.blade(f"bb{sd}", (0.12, s * 0.45, 0.1), (-0.45, s * 0.72, -0.4), 0.48, (0.2, s, 0.2), 0.14, "g")
    k.blade("fr", (-0.1, 0, 0.72), (0.5, 0, 0.8), 0.6, (0, 0, 1), 0.14, "g")
    for sd, s in SIDES:
        # Vorderbeine: Schulterpelz, Pelzstulpe, blaue Klauenhand
        S, E, W = mirror((0.7, 1.0, 3.3), s), mirror((0.2, 1.45, 1.95), s), mirror((0.85, 1.5, 0.62), s)
        ju, jl, jh = f"ArmUpper{sd}", f"ArmLower{sd}", f"Hand{sd}"
        d.joint(ju, "Body", S), d.joint(jl, ju, E), d.joint(jh, jl, W)
        d.beam(f"au{sd}", vadd(S, (0, 0, 0.2)), E, 0.78, 0.95, "g", ju, up=(1, 0, 0), extend=0.25)
        d.beam(f"al{sd}", E, W, 0.6, 0.64, "gd", jl, up=(1, 0, 0), extend=0.25)
        for i, (x, L, r) in enumerate(((0.18, 1.3, "gl"), (-0.38, 1.45, "g"))):       # Schulterzotteln, eine geordnete Reihe
            a = vadd(S, (x, 0.38 * s, 0.25))
            blade(d, f"sz{sd}{i}", a, vadd(a, (-0.35, 0.12 * s, -L)), 0.95, (0.15, s, 0.1), 0.16, r, ju)
        for i, (t, r) in enumerate(((0.12, "gl"), (0.42, "g"))):                                           # Pelzstulpe
            p = vlerp(E, W, t)
            d.beam(f"ps{sd}{i}", p, vlerp(E, W, t + 0.32), 0.86 - 0.06 * i, 0.9 - 0.06 * i, r, jl, up=(1, 0, 0), extend=0.02)
        d.box(f"ha{sd}", (0.72, 0.76, 0.4), vadd(W, (0.18, 0, -0.36)), "gd", jh)
        for i in range(3):
            q = i - 1
            p = vadd(W, (0.5, q * 0.27, -0.42))
            d.spike(f"kl{sd}{i}", 0.25, 0.6, vadd(p, (-0.02, 0, 0.0)), (1, q * 0.25, -0.25), "w", jh)
        # Hinterbeine: weisser Schenkel, blauer Lauf
        drake_leg(d, sd, s, (-1.35, 0.7, 2.05), (-1.1, 0.88, 1.2), (-1.15, 0.92, 0.16), 0.95, foot=1.15, claw=0.26, dark="gd")
    for p in d.parts:
        if p.name[:3] == "lsh":
            p.role = "gd"
    # runde Lederflügel: kurzer Pelzarm, vier lange Finger wie eine gespreizte Hand
    S, W = (0.45, 0.8, 3.9), (0.15, 2.55, 5.9)
    E = (-0.1, 1.6, 5.0)
    bat_wing(d, S, E, W, [(0.35, 4.3, 8.7), (-1.0, 6.0, 7.9), (-2.4, 6.2, 5.9), (-2.9, 4.6, 4.0)], (-0.95, 0.6, 2.8), bone=0.26, sag=0.22, inner_sag=0.25,
             membrane="gd", membrane2="gd", bone_role="g", finger_role="gdd", claw="bd", th=0.09)
    # blauer Schwanz mit weisser Pelzquaste
    T = smooth([(-1.5, 0, 2.0), (-2.6, 0, 1.4), (-3.8, 0, 1.0), (-4.9, 0, 1.45), (-5.4, 0, 2.5)], 6)
    J = ["Tail1", "Tail1", "Tail2", "Tail3", "Tail3", "Tail4"]
    for i, a in enumerate((0, 2, 3, 5)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[a])
    Q = (1.02, 0.84, 0.68, 0.55, 0.44, 0.36)
    tube(d, "ta", T, [(w, w) for w in Q], "gd", J)
    for i in range(4):
        x = norm(vsub(T[i + 1], T[i]))
        o = norm(cross(x, (0, 1, 0)))
        o = o if o[2] > 0 else vmul(o, -1)
        p = vadd(vlerp(T[i], T[i + 1], 0.55), vmul(o, Q[i] * 0.4))
        blade(d, f"tz{i}", p, vadd(p, vadd(vmul(o, 0.62 - 0.04 * i), vmul(x, -0.5))), 0.54, (0, 1, 0), 0.2, "g" if i % 2 == 0 else "gl", J[i])
    v = norm(vsub(T[6], T[5]))
    mane(d, "tq", vadd(T[6], vmul(v, -0.25)), vmul(v, -1), (1, 0, 0.3), 0.16, 1.15, 5, 0.65, ("g",), "Tail4", back=2.0, th=0.2)
    blade(d, "tr", vadd(T[6], vmul(v, -0.2)), vadd(T[6], vmul(v, 1.3)), 0.6, (0, 1, 0), 0.24, "g", "Tail4")
    return finish(d, never=("sz", "nm", "tq", "tr", "ta", "ne", "hsk", "hho", "hjw", "hsn", "lt", "ls"))

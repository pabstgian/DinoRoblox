"""Cindermaw – Feuer-Insel, Epic, Grösse 5. Bulliger Drache mit breiter Brust und glühendem Riesenmaul.

Erkennungsmerkmal: weit aufgerissenes Maul mit Glut im Rachen und Hauern, schwere schwarze Hörner, Ascheplatten mit Stachelkamm,
breit gestellte Vorderbeine, grosse zerfranste Flügel.   Gelenke: Wing/WingTip L/R, Neck, Neck2, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.95, 0.40, 0.27),            # g   Korallrot
    light=(1.0, 0.62, 0.42),       # gl  Lachs (Flughaut)
    dark=(0.63, 0.59, 0.61),       # gd  Asche
    darker=(0.30, 0.26, 0.31),     # gdd Asche dunkel
    belly=(1.0, 0.86, 0.62),       # b
    belly_dark=(0.72, 0.22, 0.20), # bd  Rot dunkel
    mouth=(1.0, 0.45, 0.10),       # p   Glutzunge
    mouth_dark=(0.55, 0.10, 0.10),
    eye=(1.0, 0.80, 0.15),         # am  Glut
)


def build():
    d = Dino("Cindermaw", PAL, "Ceratopsian", 0.66)
    d.joint("Body", "Root", (-0.8, 0, 2.3))
    torso(d, [(-2.5, 0, 2.05), (-1.4, 0, 2.1), (0.25, 0, 2.45), (1.1, 0, 2.95)], [(1.4, 1.25), (1.25, 1.1), (2.0, 1.85), (1.5, 1.4)], n=5, belly="b",
          shoulder="gd")
    # Ascheplatten mit Stacheln auf dem Rückgrat
    for i, (x, z, w, a, L) in enumerate(((0.75, 3.72, 1.35, 26, 0.9), (-0.15, 3.35, 1.4, 14, 1.0), (-1.1, 2.93, 1.1, 14, 0.85), (-2.0, 2.76, 1.1, 2, 0.75))):
        d.box(f"pl{i}", (0.98, w, 0.24), (x, 0, z), "gd" if i % 2 == 0 else "gdd", rot=pitch(a))
        q = (x + 0.05, 0, z + 0.06)
        blade(d, f"st{i}", vadd(q, (0.1, 0, 0)), vadd(q, (-0.45, 0, L)), 0.55, (0, 1, 0), 0.24, "b", "Body")
    # kräftiger Hals
    N = [(0.95, 0, 2.95), (1.55, 0, 3.4), (1.95, 0, 3.95)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    for i, w in enumerate((1.4, 1.22)):
        j = ("Neck", "Neck2")[i]
        d.beam(f"ne{i}", N[i], N[i + 1], w, w * 0.96, "g", j, up=(-1, 0, 1), extend=0.35)
        v = norm(vsub(N[i + 1], N[i]))
        o = cross((0, 1, 0), v)
        d.beam(f"nb{i}", vadd(N[i], vmul(o, w * 0.5)), vadd(N[i + 1], vmul(o, w * 0.5)), w * 0.66, 0.16, "b", j, up=o)
        m = vadd(vlerp(N[i], N[i + 1], 0.5), vmul(o, -w * 0.42))
        blade(d, f"nz{i}", m, vadd(m, vadd(vmul(o, -0.95), vmul(v, -0.35))), 0.55, (0, 1, 0), 0.22, "b", j)
    k = dhead(d, (2.2, 0, 3.85), pitch(8), 1.42, parent="Neck2", jaw_open=34, skull=(0.86, 1.06, 0.7), snout=(1.12, 0.84, 0.42),
              bridge=0.65, taper=0.82, nose="bump", brow=22, eye=1.2, eye_x=0.2, eye_z=0.6, upper=5, lower=4, tooth=0.18, fang=1.4,
              jaw=(1.0, 0.26), cheek=False, lip="bd", top="gd", under="b")
    xe = k.a["xe"]
    k.box("gr", (0.2, 0.8, 0.5), (0.04, 0, -0.14), "am")                       # Glut im Rachen
    k.box("gs", (1.2, 0.6, 0.06), (0.75, 0, -0.05), "am")
    k.box("gt", (1.15, 0.52, 0.05), (0.72, 0, 0.03), "am", jaw=True)
    k.box("zu", (1.1, 0.3, 0.12), (0.78, 0, 0.1), "p", jaw=True)
    for sd, s in SIDES:
        k.box(f"mw{sd}", (0.3, 0.1, 0.55), (0.02, s * 0.46, -0.18), "bd")       # Maulwinkelhaut
        H = [k.p(q, True) for q in ((xe - 0.24, s * 0.38, -0.1), (xe - 0.14, s * 0.48, 0.18), (xe - 0.2, s * 0.47, 0.44))]
        tube(d, f"ha{sd}", H, [(0.24, 0.24), (0.15, 0.15)], "w", "Jaw")         # Hauer
        k.horn(f"ho{sd}", (-0.12, s * 0.42, 0.6), (-0.55, s * 0.75, 0.5), 1.7, 0.36, 4, 20 * s, (0.75, 0, 0.35), role="gdd", tip_role="b")
        k.blade(f"oh{sd}", (-0.2, s * 0.5, 0.3), (-0.8, s * 1.0, 0.1), 0.42, (0.3, 0, 1), 0.12, "gl")
    # grosse zerfranste Flügel ab der Schulter
    S, sp, ch = (0.1, 0.85, 3.1), norm((-0.25, 0.74, 0.66)), norm((-0.86, 0.05, -0.4))
    at = lambda u, v: vadd(S, vadd(vmul(sp, u), vmul(ch, v)))
    W = at(2.8, -0.7)
    tips = [at(5.7, 0.1), at(5.0, 1.9), at(3.5, 2.9), at(2.0, 2.8)]
    bat_wing(d, S, at(1.4, -0.75), W, tips, (-1.9, 0.6, 2.5), bone=0.26, th=0.09, sag=0.34, inner_sag=0.3, membrane="gl", bone_role="g",
             finger_role="bd", claw="b", pre="f")
    nr = norm(cross(sp, ch))
    for sd, s in SIDES:
        for i in range(3):                                                     # Fransen am Hautrand
            a = vlerp(vlerp(tips[i], tips[i + 1], 0.5), W, 0.4)
            o = norm(vsub(vlerp(tips[i], tips[i + 1], 0.42 + 0.1 * i), W))
            blade(d, f"fr{sd}{i}", mirror(vadd(a, vmul(o, -0.1)), s), mirror(vadd(a, vmul(o, 0.8)), s), 0.5, mirror(nr, s), 0.08, "bd", f"WingTip{sd}")
    drake_legs4(d, -2.1, 0.45, 0.78, 2.05, 0.88, wf=1.05, stance=1.35, toes=3, claw=0.3, dark="gdd", foot=1.05, ground=-0.4)
    # Schwanz mit Stachelkeule
    T = smooth([(-2.4, 0, 2.1), (-3.7, 0, 1.6), (-5.0, 0, 1.5), (-6.1, 0, 2.2)], 5)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3"]
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2]), d.joint("Tail3", "Tail2", T[4])
    tube(d, "ta", T, [(1.2, 1.1), (0.96, 0.88), (0.76, 0.7), (0.58, 0.54), (0.46, 0.44)], "g", J)
    for i in range(4):
        a = vlerp(T[i], T[i + 1], 0.5)
        blade(d, f"tz{i}", vadd(a, (0.2, 0, 0.38 - 0.08 * i)), vadd(a, (-0.35, 0, 1.05 - 0.13 * i)), 0.5, (0, 1, 0), 0.2, "b", J[i])
    e = T[-1]
    d.box("tk", (0.62, 0.62, 0.62), e, "gdd", "Tail3", rot=rot(pitch(45), roll(45)))
    for i, v in enumerate(((-0.5, 0.9, 0.2), (-0.5, -0.9, 0.2), (-0.5, 0, 1), (-1, 0, 0.2))):
        blade(d, f"te{i}", e, vadd(e, vmul(norm(v), 1.05)), 0.42, cross(norm(v), (0.3, 0.2, 1)), 0.22, "gd", "Tail3")
    return finish(d, never=("f", "st", "pl"))

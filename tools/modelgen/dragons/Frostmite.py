"""Frostmite – Eis-Insel, Rare, Grösse 4. Gepanzerter Drache mit Gabelhorn und Schulterdeckeln.

Erkennungsmerkmal: zwei gewölbte türkise Panzerdeckel auf den Schultern mit Reifrand, unter denen grosse, steil aufgestellte
Eisflügel herauskommen; kleines gegabeltes Nasenhorn, kräftiger gebogener Hals. Gelenke: ShellL/R (Deckel), Wing/WingTip L/R.
"""
from dragons._bausteine import *

PAL = palette(
    (0.12, 0.72, 0.74),            # g   Türkis
    light=(0.70, 0.96, 1.0),       # gl  Eis hell
    dark=(0.08, 0.50, 0.60),       # gd  Petrol
    darker=(0.06, 0.24, 0.36),     # gdd Tiefsee
    belly=(0.95, 0.98, 1.0),       # b   Reifweiss
    belly_dark=(0.66, 0.80, 0.90), # bd  Bauch Silberblau
    mouth=(0.95, 0.48, 0.52),
    eye=(1.0, 0.85, 0.25),         # am  Gelb
)


def build():
    d = Dino("Frostmite", PAL, "Armored", 0.62)
    d.joint("Body", "Root", (-0.3, 0, 1.9))
    torso(d, [(-1.9, 0, 1.85), (-0.85, 0, 1.8), (0.55, 0, 2.0), (1.35, 0, 2.5)], [(1.15, 1.1), (1.0, 0.95), (1.6, 1.5), (0.95, 1.0)], n=4, belly="bd", belly2="b")
    # kräftiger Hals im Bogen
    N = smooth([(1.15, 0, 2.35), (1.85, 0, 2.9), (2.15, 0, 3.6), (2.45, 0, 4.05)], 3)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    nj = ["Neck", "Neck", "Neck2"]
    tube(d, "ne", N, [(0.92, 0.98), (0.78, 0.84), (0.68, 0.72)], "g", nj, up=(-1, 0, 0.6))
    for i in range(3):
        a, b = N[i], N[i + 1]
        f = norm(cross((0, 1, 0), vsub(b, a)))                 # nach vorne unten
        d.beam(f"nb{i}", vadd(a, vmul(f, 0.5 - 0.07 * i)), vadd(b, vmul(f, 0.46 - 0.07 * i)), 0.56, 0.16, "bd" if i % 2 else "b", nj[i], up=f, extend=0.04)
        c = vadd(vlerp(a, b, 0.5), vmul(f, -0.38 + 0.04 * i))
        blade(d, f"nz{i}", c, vadd(c, vadd(vmul(f, -0.5), (-0.25, 0, 0))), 0.5, (0, 1, 0), 0.15, "gl", nj[i])
    # Kopf: zwei Stirnhörner, kleines Gabelhorn auf der Nase
    k = dhead(d, (2.65, 0, 3.8), pitch(-6), 1.2, parent="Neck2", jaw_open=14, skull=(0.95, 0.92, 0.68), snout=(0.98, 0.62, 0.36),
              bridge=0.6, taper=0.8, nose="bump", brow=20, eye=1.2, eye_z=0.55, upper=3, lower=2, fang=1.4,
              top="gd", lip="gd", under="bd", cheek=False)
    xe = k.a["xe"]
    k.box("gn", (0.24, 0.2, 0.3), (xe - 0.36, 0, 0.5), "b", r=pitch(-12))
    for sd, s in SIDES:
        k.blade(f"gz{sd}", (xe - 0.34, s * 0.06, 0.55), (xe - 0.22, s * 0.3, 1.02), 0.2, (1, 0, 0), 0.16, "gl")
        k.horn(f"ho{sd}", (-0.12, s * 0.32, 0.6), (-0.9, s * 0.55, 0.45), 1.35, 0.27, 3, 15, (0, -1, 0), "gdd", "gl")
    # Schulterdeckel: gewölbter Schild unter dem Flügelansatz, Reifplatte unten, türkiser Deckel darüber
    for sd, s in SIDES:
        js = f"Shell{sd}"
        P, v = (1.12, 0.62 * s, 2.62), norm((-0.9, 0.12 * s, -0.5))
        d.joint(js, "Body", P)
        for i, (nr, L, w, r, o) in enumerate(((norm((-0.1, 0.85 * s, 0.35)), 1.75, 0.98, "gl", 0.16), (norm((-0.05, 0.7 * s, 0.7)), 1.45, 0.8, "gd", 0.3))):
            feather(d, f"sa{sd}{i}", vadd(P, vadd(vmul(nr, o), (0, 0, 0.0 + 0.12 * i))), v, nr, L, w, 0.2, r, "b" if i == 0 else r, js, body=0.55)
    # grosse Eisflügel, steil aufgestellt
    bat_wing(d, (0.35, 0.55, 2.55), (0.0, 1.45, 3.9), (0.55, 2.2, 5.3), [(-0.7, 4.1, 6.7), (-2.5, 4.5, 5.2), (-3.0, 3.2, 3.5)], (-1.3, 0.5, 2.3),
             bone=0.18, sag=0.22, inner_sag=0.2, membrane="gl", membrane2="gl", bone_role="gd", finger_role="gdd", claw="b", th=0.07)
    for i, (x, z) in enumerate(((0.1, 2.75), (-0.65, 2.4), (-1.4, 2.35))):
        blade(d, f"rz{i}", (x + 0.15, 0, z - 0.15), (x - 0.4, 0, z + 0.55), 0.55, (0, 1, 0), 0.17, "gl")
    # Schwanz mit gegabelter Spitze
    T = smooth([(-2.05, 0, 1.85), (-3.1, 0, 1.4), (-4.3, 0, 1.1), (-5.2, 0, 1.6)], 4)
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2])
    js = ["Tail1", "Tail1", "Tail2", "Tail2"]
    tube(d, "ta", T, [(0.92, 0.88), (0.7, 0.66), (0.5, 0.48), (0.34, 0.34)], "g", js)
    for i in range(1, 3):
        blade(d, f"tz{i}", vadd(T[i], (0.15, 0, 0.18)), vadd(T[i], (-0.35, 0, 0.8 - 0.1 * i)), 0.48, (0, 1, 0), 0.15, "gl", js[i])
    for sd, s in SIDES:
        blade(d, f"tg{sd}", vadd(T[4], (0.15, 0.04 * s, -0.05)), vadd(T[4], (-0.95, 0.62 * s, 0.65)), 0.4, (-0.5, 0, 1), 0.17, "gl", "Tail2")
    drake_legs4(d, -1.55, 0.75, 0.62, 1.75, 0.66, wf=0.68, toes=2, claw=0.32, dark="gdd", nail="gl")
    return finish(d)

"""Snapwing – Feuer-Insel, Common, Grösse 2. Frecher kleiner Wyvern mit viel zu grossem Kopf.

Erkennungsmerkmal: der Kopf ist grösser als der Körper, offenes Riesenmaul mit grossen Zähnen, Flammenohren.
Gelenke: EarL/R, Tail1..3, Wing/WingTip.
"""
from dragons._bausteine import *

PAL = palette(
    (0.90, 0.17, 0.22),            # g   Kirschrot
    light=(1.0, 0.56, 0.14),       # gl  Flammenorange
    dark=(0.58, 0.07, 0.18),       # gd  Weinrot
    darker=(0.30, 0.05, 0.13),     # gdd
    belly=(1.0, 0.80, 0.62),       # b   Pfirsich
    belly_dark=(0.98, 0.42, 0.34), # bd  Flughaut
    mouth=(1.0, 0.50, 0.55), mouth_dark=(0.45, 0.04, 0.14),
    eye=(1.0, 0.92, 0.35),         # am
)


def build():
    d = Dino("Snapwing", PAL, "Avian", 0.55)
    d.joint("Body", "Root", (-1.0, 0, 1.75))
    d.box("bo", (1.35, 1.15, 1.2), (-0.95, 0, 1.75), "g", rot=pitch(28))
    d.box("bo2", (1.1, 1.4, 0.9), (-0.95, 0, 1.75), "g", rot=pitch(28))
    d.box("bb", (1.2, 0.8, 0.2), (-0.62, 0, 1.2), "b", rot=pitch(28))
    d.joint("Neck", "Body", (-0.45, 0, 2.2))
    d.beam("ne", (-0.75, 0, 2.05), (-0.05, 0, 2.7), 0.95, 0.95, "g", "Neck")
    for i, (x, z) in enumerate(((-0.95, 2.6), (-1.45, 2.2))):
        blade(d, f"rz{i}", (x, 0, z - 0.2), (x - 0.5, 0, z + 0.32), 0.55, (0, 1, 0), 0.2, "gd")
    k = dhead(d, (0.0, 0, 2.5), pitch(8), 1.75, parent="Neck", jaw_open=30, skull=(0.95, 1.12, 0.82), snout=(0.58, 0.98, 0.42),
              bridge=0.8, taper=0.92, nose="bump", brow=20, eye=1.35, eye_x=0.28, eye_z=0.58, round_eye=True, upper=0, lower=0,
              jaw=(0.98, 0.24), cheek=False)
    xe = k.a["xe"]
    k.box("hk", (0.3, 0.95, 0.68), (-0.42, 0, 0.42), "gd")
    for i, y in enumerate((-0.3, 0.0, 0.3)):                               # grosse Zähne
        k.fang(f"zf{i}", xe - 0.07, y, 0.02, 0.27 if i != 1 else 0.2, 0.17, lod=LOD_CORE)
    for sd, s in SIDES:
        for n, (dx, y, L, w) in enumerate(((0.1, 0.44, 0.36, 0.17), (0.42, 0.45, 0.24, 0.16))):
            k.fang(f"za{sd}{n}", xe - dx, s * y, 0.02, L, w, lod=LOD_CORE)
        k.fang(f"zu{sd}", xe - 0.2, s * 0.32, 0.0, 0.34, 0.17, down=False, jaw=True, lod=LOD_CORE)
        k.fang(f"zv{sd}", xe - 0.48, s * 0.36, 0.0, 0.24, 0.15, down=False, jaw=True, lod=LOD_CORE)
        k.box(f"wg{sd}", (0.2, 0.05, 0.13), (0.42, s * 0.57, 0.16), "bd")
        k.horn(f"ho{sd}", (0.12, s * 0.3, 0.8), (-0.2, s * 0.25, 1), 0.5, 0.2, 1, role="gdd", tip_role="w")
        A = k.p((-0.12, s * 0.5, 0.66))                                    # Flammenohren
        d.joint(f"Ear{sd}", "Head", A)
        n = norm((1, 0.25 * s, 0.1))
        for i, (v, L, w, r, th) in enumerate((((-0.35, 0.62 * s, 1.0), 1.75, 0.85, "gl", 0.16), ((-0.45, 1.0 * s, 0.4), 1.2, 0.62, "gl", 0.14),
                                              ((-0.32, 0.62 * s, 1.0), 1.05, 0.46, "am", 0.26))):
            blade(d, f"oh{sd}{i}", vadd(A, vmul(norm(v), -0.1)), vadd(A, vmul(norm(v), L)), w, n, th, r, f"Ear{sd}")
        stump_leg(d, sd, s, (-0.95, 0.5, 1.5), (-0.6, 0.72, 0.95), (-0.85, 0.75, 0.13), 0.56, toes=3, claw=0.34)
    for i, (x, L) in enumerate(((0.2, 0.42), (-0.12, 0.52))):
        k.blade(f"km{i}", (x, 0, 0.8), (x - 0.3, 0, 0.8 + L), 0.36, (0, 1, 0), 0.14, "gl")
    bat_wing(d, (-1.05, 0.5, 2.25), (-1.75, 1.35, 3.0), (-1.55, 2.2, 3.5), [(-1.9, 3.9, 4.0), (-2.35, 3.6, 2.6), (-2.3, 2.3, 1.75)],
             (-1.5, 0.55, 1.6), bone=0.18, th=0.09, membrane="bd", bone_role="gd", finger_role="gd", sag=0.26)
    T = smooth([(-1.35, 0, 1.45), (-2.1, 0.1, 1.05), (-2.9, 0.15, 1.05), (-3.5, 0.0, 1.55)], 4)
    par = "Body"
    for i in range(4):
        if i < 3:
            d.joint(f"Tail{i + 1}", par, T[i])
            par = f"Tail{i + 1}"
        w = 0.74 - 0.14 * i
        d.beam(f"ta{i}", T[i], T[i + 1], w, w, "g", par, extend=0.14)
    v = norm(vsub(T[4], T[3]))
    for i, (a, L, r) in enumerate(((0, 1.15, "gl"), (38, 0.8, "gl"), (-38, 0.8, "gl"))):
        blade(d, f"fl{i}", T[4], vadd(T[4], vmul(rotate_about(v, (0, 1, 0), a), L)), 0.5 if i < 3 else 0.34, (0, 1, 0), 0.16 if i < 3 else 0.24, r, par)
    return finish(d)

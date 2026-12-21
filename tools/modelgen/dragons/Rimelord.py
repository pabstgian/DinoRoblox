"""Rimelord – Eis-Insel, Mythic, Grösse 9. Eiszeit-Drachenkönig auf vier Beinen.

Erkennungsmerkmal: langer aufrechter Hals mit dichter weisser Reifmähne, breiter Drachenkopf mit zwei riesigen
geschwungenen Stosszähnen, Goldkrone, gewaltige Eisflügel und langer Schwanz mit Eiskeule. Gletscherpetrol, Weiss, Gold.
Gelenke: Neck, Neck2, Neck3, Crown, Wing/WingTip L/R, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.17, 0.50, 0.66),            # g   Gletscherpetrol
    light=(0.93, 0.98, 1.0),       # gl  Reif
    dark=(0.11, 0.34, 0.50),       # gd  dunkles Petrol
    darker=(0.06, 0.18, 0.30),     # gdd
    belly=(0.56, 0.88, 1.0),       # b   Eis
    belly_dark=(1.0, 0.76, 0.24),  # bd  Gold
    mouth=(0.90, 0.32, 0.46),
    eye=(0.45, 1.0, 1.0),
)


def build():
    d = Dino("Rimelord", PAL, "Sauropod", 0.56)
    d.joint("Body", "Root", (-0.3, 0, 3.0))
    d.box("ch", (2.1, 1.95, 2.1), (0.8, 0, 3.35), "g", rot=pitch(12))
    d.box("ch2", (1.5, 2.2, 1.4), (0.7, 0, 3.45), "g", rot=pitch(12))
    d.box("mi", (2.0, 1.55, 1.6), (-0.75, 0, 3.05), "g", rot=pitch(6))
    d.box("po", (1.5, 1.75, 1.6), (-2.0, 0, 2.85), "g", rot=pitch(-4))
    for i, (x, z, w, a) in enumerate(((0.75, 2.2, 1.3, 18), (0.0, 2.12, 1.25, 6), (-0.8, 2.12, 1.15, 0))):
        d.box(f"bp{i}", (0.72, w, 0.24), (x, 0, z), "b", rot=pitch(a))
    for i, (x, z, L) in enumerate(((-0.3, 3.85, 1.25), (-1.1, 3.7, 1.15), (-1.95, 3.55, 1.0))):   # Eisgrat
        blade(d, f"eg{i}", (x + 0.2, 0, z - 0.15), (x - 0.6, 0, z + L), 0.8, (0, 1, 0), 0.3, "b")

    # Hals: hoher S-Bogen, vorne Eisplatten
    N = smooth([(1.35, 0, 4.0), (2.4, 0, 5.1), (2.5, 0, 6.9), (3.25, 0, 8.25)], 5)
    nj = ["Neck", "Neck", "Neck2", "Neck2", "Neck3"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2]), d.joint("Neck3", "Neck2", N[4])
    tube(d, "ne", N, [(1.5, 1.6), (1.3, 1.35), (1.12, 1.15), (1.02, 1.02), (0.98, 0.98)], "g", nj, up=(-1, 0, 0))
    # Reifmähne: vier dichte Kränze, vorne an der Brust am längsten
    for r, (t, R0, L, n, W) in enumerate(((0.45, 0.8, 2.1, 8, 1.55), (1.6, 0.7, 1.8, 7, 1.4), (2.75, 0.6, 1.6, 7, 1.2), (3.9, 0.52, 1.3, 6, 1.05))):
        i = int(t)
        c = vlerp(N[i], N[i + 1], t - i)
        ax = norm(vsub(N[i + 1], N[i]))
        up = norm(vsub((-1, 0, 0), vmul(ax, -ax[0])))
        mane(d, f"m{'abcd'[r]}", c, ax, up, R0, L, n, W, ("gl", "gl", "b") if r != 2 else ("gl", "b"), nj[i], back=1.7, th=0.2)

    # Kopf: breit, langes Maul gut sichtbar
    k = dhead(d, (3.4, 0, 8.0), pitch(-9), 1.85, parent="Neck3", jaw_open=20, skull=(1.0, 1.06, 0.74), snout=(1.05, 0.76, 0.42),
              bridge=0.6, taper=0.82, nose="bump", brow=22, eye=1.15, eye_z=0.56, upper=3, lower=0, fang=1.6, tooth=0.15,
              jaw=(0.95, 0.24), cheek=False, top="gd", lip="b", under="b")
    for sd, s in SIDES:
        # Stosszähne: am Kieferwinkel, weit nach aussen, vorne wieder hoch
        A = k.p((0.42, s * 0.5, 0.02))
        P = smooth([A, vadd(A, (0.55, 0.95 * s, -0.95)), vadd(A, (1.8, 1.55 * s, -1.35)), vadd(A, (3.1, 1.45 * s, -0.55)), vadd(A, (3.6, 0.95 * s, 0.95))], 6)
        for i in range(5):
            q = 0.54 - 0.06 * i
            d.beam(f"st{sd}{i}", P[i], P[i + 1], q, q, "gl", "Head", extend=q * 0.45)
        blade(d, f"sp{sd}", vlerp(P[5], P[4], 0.12), P[6], 0.3, (0, 1, 0), 0.24, "gl", "Head")
        d.beam(f"sg{sd}", vlerp(P[0], P[1], 0.5), vlerp(P[0], P[1], 0.85), 0.68, 0.68, "bd", "Head")
        # Hörner nach hinten oben
        k.horn(f"ho{sd}", (-0.2, s * 0.42, 0.62), (-0.95, s * 0.42, 0.5), 1.7, 0.27, 3, 13, (0, -1, 0), "gdd", "b")
        k.blade(f"oh{sd}", (-0.15, s * 0.48, 0.4), (-0.85, s * 1.1, 0.42), 0.46, (0.4, 0.2 * s, 1), 0.12, "gd")
    # Krone
    d.joint("Crown", "Head", k.p((0.1, 0, 0.8)))
    d.add("cr0", "box", (1.15, 1.35, 0.3), k.p((0.1, 0, 0.84)), k.f.r, "bd", "Crown")
    for i, (x, y, L) in enumerate(((0.3, 0, 1.25), (0.26, 0.33, 0.95), (0.26, -0.33, 0.95), (-0.28, 0.33, 0.85), (-0.28, -0.33, 0.85))):
        a = k.p((x + 0.1, y, 0.88))
        blade(d, f"cz{i}", a, vadd(a, (x * 0.4, y * 0.7, L)), 0.55, (1, 0, 0), 0.2, "bd", "Crown")
    d.add("ce", "box", (0.16, 0.34, 0.34), k.p((0.44, 0, 0.88)), mmul(k.f.r, roll(45)), "am", "Crown")

    # gewaltige Flügel
    bat_wing(d, (0.35, 0.85, 4.1), (-0.95, 2.7, 6.7), (-0.3, 4.5, 8.8), [(-1.1, 9.0, 9.9), (-2.9, 8.5, 6.4), (-3.5, 5.7, 4.0)], (-1.5, 0.75, 3.5),
             bone=0.28, th=0.08, sag=0.22, membrane="b", membrane2="gl", bone_role="g", finger_role="gd", claw="bd")
    # Beine
    for sd, s in SIDES:
        stump_leg(d, sd, s, (-1.95, 0.85, 2.7), (-1.55, 1.0, 1.45), (-2.05, 1.0, 0.18), 1.05, nail="bd", knee=False, foot=1.1)
        stump_leg(d, sd, s, (1.05, 0.9, 2.75), (0.85, 1.05, 1.45), (1.1, 1.05, 0.18), 1.0, names=("FrontUpper", "FrontLower", "FrontFoot"), pre="v", nail="bd", knee=False, foot=1.1)
    # langer Schwanz mit Eiskeule
    T = smooth([(-2.6, 0, 2.75), (-3.9, 0, 1.75), (-5.4, 0, 1.2), (-6.9, 0, 1.5), (-7.9, 0, 2.7)], 7)
    for i, a in enumerate((0, 2, 4, 6)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[a])
    js = [f"Tail{i // 2 + 1}" for i in range(7)]
    tube(d, "ta", T, [(1.2 - 0.115 * i, 1.1 - 0.1 * i) for i in range(7)], "g", js)
    for i in range(1, 6):
        blade(d, f"tz{i}", vadd(T[i], (0.22, 0, 0.25)), vadd(T[i], (-0.45, 0, 1.15 - 0.07 * i)), 0.62, (0, 1, 0), 0.22, "b", js[i])
    v = norm(vsub(T[7], T[6]))
    c = vadd(T[7], vmul(v, 0.3))
    d.add("tk", "box", (1.0, 1.0, 1.0), c, mmul(rot_x_to_dir(v), roll(45)), "gl", "Tail4")
    for i, (f, a, y, L) in enumerate(((1, 0, 0, 1.8), (0.25, 1, 0, 1.45), (0.25, -1, 0, 1.45), (0.25, 0, 1, 1.45), (0.25, 0, -1, 1.45))):
        crystal(d, f"tk{i}", c, norm(vadd(vmul(v, f), (a * v[2], y, -a * v[0]))), L, 0.6, "b", "Tail4", tip_role="gl", cut=0.55)
    return finish(d, keep=160, never=("ne", "st", "sp", "cr", "cz", "wm", "wf", "wu", "ta", "h", "tk"))

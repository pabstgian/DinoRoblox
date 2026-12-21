"""Shadefang – Feuer-Insel, Rare, Grösse 4. Schlanker, schneller Schattendrache auf 4 Beinen.

Erkennungsmerkmal: alles an ihm zeigt nach hinten: schmale Sichelflügel, lange Klingenhörner, Rückenzacken, langer
Schwanz. Schwarz mit hellen Spiegelflächen und glühend roten Streifen vom Auge über Hals und Flanke.
"""
from dragons._bausteine import *

PAL = palette(
    (0.18, 0.17, 0.23),            # g   Obsidian
    light=(0.64, 0.68, 0.80),      # gl  Spiegelglanz
    dark=(0.80, 0.11, 0.17),       # gd  Flughaut rot
    darker=(0.33, 0.31, 0.41),     # gdd Glanz dunkel
    belly=(0.60, 0.59, 0.70),      # b   Bauchplatten
    belly_dark=(0.42, 0.41, 0.51), # bd
    mouth=(0.95, 0.30, 0.30), mouth_dark=(0.45, 0.05, 0.10),
    eye=(1.0, 0.18, 0.15),         # am  Glutrot
)


def build():
    d = Dino("Shadefang", PAL, "Ceratopsian", 0.76)
    d.joint("Body", "Root", (-0.2, 0, 2.0))
    B = [(-1.7, 0, 1.85), (-0.75, 0, 2.02), (0.2, 0, 2.05), (1.25, 0, 2.2)]
    tube(d, "bo", B, [(0.78, 0.8), (0.66, 0.68), (0.92, 1.08)], "g", "Body")
    for i, (x, z, w) in enumerate(((1.0, 1.62, 0.66), (0.45, 1.52, 0.66), (-0.2, 1.66, 0.5), (-0.8, 1.64, 0.46))):
        d.box(f"bu{i}", (0.5, w, 0.16), (x, 0, z), "b" if i % 2 == 0 else "bd", rot=pitch(8))
    N = [(1.05, 0, 2.35), (1.7, 0, 2.85), (2.1, 0, 3.5)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    tube(d, "ne", N, [(0.62, 0.72), (0.5, 0.56)], "g", ["Neck", "Neck2"])
    tube(d, "nu", [vadd(p, (0.22, 0, -0.24)) for p in N], [(0.44, 0.14), (0.36, 0.14)], "b", ["Neck", "Neck2"])
    k = dhead(d, (2.2, 0, 3.4), pitch(-8), 1.05, parent="Neck2", jaw_open=16, skull=(0.88, 0.7, 0.54), snout=(1.0, 0.46, 0.28),
              bridge=0.75, taper=0.72, brow=22, eye=1.1, upper=4, lower=2, fang=1.6, cheek=False, top="gdd", lip="gl", under="b")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.22, 0.52), (-1, s * 0.22, 0.28), 1.5, 0.2, 2, 10, (0, -1, 0), "gdd", "gl", 0.6)
        k.blade(f"hr{sd}", (-0.12, s * 0.32, 0.22), (-1.0, s * 0.62, 0.25), 0.28, (0, s, 0.5), 0.12, "gl")
        k.blade(f"as{sd}", (0.2, s * 0.365, 0.3), (-0.5, s * 0.39, 0.12), 0.17, (0, 1, 0), 0.06, "am")     # Augenstreifen
        blade(d, f"rn{sd}", (1.95, 0.27 * s, 3.3), (1.3, 0.34 * s, 2.45), 0.2, (0, 1, 0), 0.08, "am", "Neck2")
        blade(d, f"rf{sd}", (1.1, 0.47 * s, 2.35), (0.0, 0.42 * s, 2.15), 0.22, (0, 1, 0), 0.08, "am")
        blade(d, f"rh{sd}", (-0.95, 0.38 * s, 2.15), (-1.75, 0.41 * s, 1.95), 0.2, (0, 1, 0), 0.08, "am")
        d.add(f"gz{sd}", "box", (0.14, 0.05, 0.62), (0.45, 0.47 * s, 1.95), pitch(-32), "gl")             # Glanzflächen
        stump_leg(d, sd, s, (-1.25, 0.42, 1.85), (-0.85 - 0.25 * s, 0.6, 1.1), (-1.5 - 0.35 * s, 0.62, 0.1), 0.56, toes=2, claw=0.34, nail="gl", foot=1.1, dark="gdd")
        stump_leg(d, sd, s, (0.85, 0.44, 1.95), (0.7 + 0.25 * s, 0.6, 1.1), (1.05 + 0.4 * s, 0.62, 0.1), 0.48, names=("FrontUpper", "FrontLower", "FrontFoot"),
                  pre="v", toes=2, claw=0.36, nail="gl", foot=1.1, dark="gdd")
    # Sichelflügel, nach hinten gelegt
    bat_wing(d, (0.75, 0.4, 2.6), (0.45, 1.35, 3.4), (0.25, 2.2, 4.1), [(-2.6, 4.3, 5.0), (-2.2, 2.6, 3.4)], (-0.75, 0.34, 2.35),
             bone=0.15, sag=0.3, membrane="gd", finger_role="g", claw="gl", inner_sag=0.35)
    T = [(-1.6, 0, 1.88), (-2.6, 0, 1.62), (-3.6, 0, 1.6), (-4.6, 0, 1.95)]
    for i in range(3):
        d.joint(f"Tail{i + 1}", "Body" if i == 0 else f"Tail{i}", T[i])
    tube(d, "sw", T, [(0.52, 0.52), (0.36, 0.36), (0.24, 0.24)], "g", ["Tail1", "Tail2", "Tail3"])
    blade(d, "sk", (-4.45, 0, 1.88), (-5.75, 0, 2.55), 0.62, (0, 1, 0), 0.13, "am", "Tail3")
    blade(d, "sj", (-4.35, 0, 1.9), (-4.75, 0, 2.65), 0.4, (0, 1, 0), 0.16, "gdd", "Tail3")
    for i, (q, j, h) in enumerate((((1.8, 0, 3.35), "Neck2", 0.4), ((1.2, 0, 2.8), "Neck", 0.45), ((0.4, 0, 2.5), "Body", 0.45),
                                   ((-0.45, 0, 2.3), "Body", 0.4), ((-1.3, 0, 2.25), "Body", 0.4), ((-2.2, 0, 1.92), "Tail1", 0.36))):
        blade(d, f"za{i}", q, vadd(q, (-0.6, 0, h)), 0.4, (0, 1, 0), 0.13, "gdd", j)
    return finish(d)

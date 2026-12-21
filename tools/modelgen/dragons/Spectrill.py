"""Spectrill – Kristall-Insel, Rare, Grösse 4. Zarter, aufrecht schwebender Drache mit 2 Paar Kirchenfenster-Flügeln.

Erkennungsmerkmal: vier grosse Flügel aus leuchtend bunten Glasscheiben mit dunklen Bleirahmen, S-Hals und langer,
nach vorne eingerollter Schwanz. Gelenke: Wing/WingTip (oben), Wing2 (unten), Neck, Neck2, Leg L/R, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.92, 0.62, 0.98),            # g   Orchidee
    light=(0.25, 0.82, 0.98),      # gl  Glas Cyan
    dark=(0.55, 0.32, 0.95),       # gd  Glas Violett
    darker=(0.17, 0.12, 0.32),     # gdd Bleirahmen
    belly=(1.0, 0.97, 0.90),       # b   Creme
    belly_dark=(1.0, 0.76, 0.22),  # bd  Glas Gold
    mouth=(1.0, 0.36, 0.58),       # p   Glas Rot
    mouth_dark=(0.72, 0.20, 0.42),
    eye=(0.35, 0.98, 0.62),        # am  Smaragd
)


def window(d, name, hub, rim, colors, joints, frame=0.1, bones=()):
    """Fensterflügel: Dreieckscheiben um den Mittelpunkt, dazwischen dunkle Bleistege."""
    n = len(rim)
    for i in range(n):
        a, b = rim[i], rim[(i + 1) % n]
        j = joints[i]
        tri(d, f"{name}g{i}", hub, a, b, 0.07, colors[i % len(colors)], j, mat="Neon")
        arm = i in bones                                      # Vorderkante = Flügelknochen
        f = frame * (2.2 if arm else 1.3)
        d.beam(f"{name}r{i}", a, b, f, f, "g" if arm else "gdd", j, extend=0.1)
        d.beam(f"{name}s{i}", hub, a, frame * 0.8, frame * 1.1, "gdd", j)


def build():
    d = Dino("Spectrill", PAL, "Pterosaur", 0.9)
    d.joint("Body", "Root", (0, 0, 3.0))
    d.box("ch", (0.95, 0.98, 1.15), (0.08, 0, 3.25), "g", rot=pitch(-12))
    d.box("hi", (0.74, 0.78, 0.85), (-0.12, 0, 2.5), "g", rot=pitch(-16))
    for i, (x, z, w) in enumerate(((0.57, 3.55, 0.6), (0.52, 3.15, 0.66), (0.3, 2.72, 0.5))):
        d.box(f"be{i}", (0.14, w, 0.32), (x, 0, z), "b" if i != 1 else "bd", rot=pitch(-14))
    # S-Hals
    N = [(0.08, 0, 3.65), (0.0, 0, 4.3), (0.4, 0, 4.85)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    tube(d, "ne", N, [(0.58, 0.58), (0.48, 0.48)], "g", ["Neck", "Neck2"], extend=0.2)
    for i, (x, z, j) in enumerate(((-0.2, 4.0, "Neck"),)):
        blade(d, f"nz{i}", (x, 0, z - 0.1), (x - 0.5, 0, z + 0.25), 0.36, (0, 1, 0), 0.1, "gd", j)
    k = dhead(d, (0.5, 0, 4.72), pitch(-8), 1.12, parent="Neck2", jaw_open=11, skull=(0.88, 0.8, 0.62), snout=(0.85, 0.46, 0.3),
              bridge=0.7, taper=0.75, nose="flat", brow=10, eye=1.25, eye_z=0.54, upper=2, lower=0, tooth=0.1, fang=1.4, jaw=(0.94, 0.15),
              cheek=False, top="gd")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.24, 0.55), (-0.75, s * 0.3, 0.8), 1.3, 0.16, 2, 24, (0, -1, 0), role="bd", tip_role="b")
        k.blade(f"oh{sd}", (-0.12, s * 0.36, 0.3), (-0.65, s * 0.8, 0.3), 0.32, (0.3, 0, 1), 0.08, "p")
    # Flügel: oberes Paar gross und spitz, unteres kleiner
    for sd, s in SIDES:
        S = (-0.3, 0.3 * s, 3.55)
        jw, jt, j2 = f"Wing{sd}", f"WingTip{sd}", f"Wing2{sd}"
        q = lambda y, z: (S[0] - 0.42 * y, S[1] + y * s, S[2] + z)  # noqa: E731
        d.joint(jw, "Body", S), d.joint(jt, jw, q(1.25, 0.85))
        window(d, f"wo{sd}", q(1.25, 0.85), [q(0, 0.0), q(0.95, 1.75), q(3.6, 2.95), q(2.4, 1.35), q(3.35, 0.45), q(1.85, 0.2), q(1.75, -0.85)],
               ("gd", "p", "bd", "gl", "gd", "bd", "p"), (jw, jt, jt, jt, jt, jw, jw), bones=(0, 1))
        U = (-0.3, 0.28 * s, 3.05)
        q = lambda y, z: (U[0] - 0.5 * y, U[1] + y * s, U[2] + z)  # noqa: E731
        d.joint(j2, "Body", U)
        window(d, f"wu{sd}", q(0.85, -0.6), [q(0, 0.0), q(1.3, -0.15), q(2.35, -1.95), q(0.85, -1.25)], ("gl", "bd", "p", "gd"), (j2,) * 4, bones=(0,))
        # zierliche Beine, angewinkelt
        H, K, F = (-0.05, 0.28 * s, 2.35), (0.35, 0.36 * s, 1.95), (0.05, 0.36 * s, 1.5)
        d.joint(f"Leg{sd}", "Body", H)
        d.beam(f"le{sd}", H, K, 0.3, 0.32, "g", f"Leg{sd}", extend=0.15)
        d.beam(f"lf{sd}", K, F, 0.2, 0.2, "g", f"Leg{sd}", extend=0.1)
        blade(d, f"lc{sd}", vadd(F, (0, 0, 0.05)), vadd(F, (0.3, 0, -0.32)), 0.24, (1, 0, 0.6), 0.14, "gd", f"Leg{sd}")
    # Schwanz: hängt herab und rollt sich nach vorne ein
    P = smooth([(-0.25, 0, 2.25), (-0.75, 0, 1.4), (-0.7, 0, 0.5), (0.05, 0, 0.05), (0.85, 0, 0.35), (0.95, 0, 0.95)], 7)
    for i, t in enumerate((0, 3, 5)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", P[t])
    for i in range(7):
        w = 0.46 - 0.04 * i
        d.beam(f"ta{i}", P[i], P[i + 1], w, w, "g" if i % 2 == 0 else "gd", "Tail1" if i < 3 else "Tail2" if i < 5 else "Tail3", extend=0.1)
    e = P[7]
    for i, (sg, r) in enumerate(((1, "p"), (-1, "gl"))):
        tri(d, f"tk{i}", vadd(e, (0, 0, -0.12)), vadd(e, (-0.1, 0, 0.85)), vadd(e, (0.38 * sg, 0, 0.3)), 0.1, r, "Tail3", mat="Neon")
    return finish(d, never=("w", "t", "h"))

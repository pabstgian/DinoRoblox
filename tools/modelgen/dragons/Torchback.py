"""Torchback – Feuer-Insel, Rare, Grösse 4. Langer, geschmeidiger Drache in Gelb und Schwarz.

Erkennungsmerkmal: drei brennende Fackeln in schwarzen Sockeln auf Rücken, Hüfte und Schwanzansatz, schwarze Sattelflecken; aufgerichteter
Hals, breite, wie bei einer Möwe geknickte Flughaut-Flügel, geduckte Läuferbeine, Flammenspitze am Schwanz.
Gelenke: Torch1..3, Wing/WingTip L/R, Neck, Neck2, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.74, 0.12),             # g   Salamandergelb
    light=(1.0, 0.46, 0.08),       # gl  Flammenorange
    dark=(0.20, 0.17, 0.19),       # gd  Schwarze Flecken
    darker=(0.12, 0.10, 0.12),     # gdd
    belly=(1.0, 0.92, 0.66),       # b   Bauch
    belly_dark=(0.56, 0.32, 0.16), # bd  Fackelholz
    mouth=(0.93, 0.36, 0.34),
    eye=(1.0, 0.88, 0.32),         # am  Flammenkern
)


def torch(d, i, at, sc, parent):
    """Fackel: breiter Sockel auf dem Rücken, kurzer Stiel, Korb, Flamme."""
    j = f"Torch{i}"
    d.joint(j, parent, at)
    u = norm((-0.28, 0, 1))
    P = lambda h: vadd(at, vmul(u, h * sc))
    R0 = rot_to_dir(u)
    d.box(f"fo{i}", (0.72 * sc, 0.6 * sc, 0.3 * sc), P(0.0), "gd", j, rot=R0)
    d.box(f"fs{i}", (0.26 * sc, 0.26 * sc, 0.4 * sc), P(0.3), "bd", j, rot=R0)
    d.box(f"fb{i}", (0.46 * sc, 0.46 * sc, 0.2 * sc), P(0.55), "bd", j, rot=R0)
    for q, (n, w, L, r) in enumerate((((0, 1, 0), 0.72, 1.25, "gl"), ((1, 0, 0), 0.72, 1.1, "gl"), ((0, 1, 0), 0.42, 0.75, "am"))):
        t = 0.2 if q < 2 else 0.3
        blade(d, f"fl{i}{q}", P(0.62), vadd(P(0.62), (-0.3 * L * sc, 0, L * sc)), w * sc, n, t * sc, r, j)


def build():
    d = Dino("Torchback", PAL, "Sprawler", 0.66)
    d.joint("Body", "Root", (-0.4, 0, 1.7))
    B = [(-1.9, 0, 1.6), (-0.8, 0, 1.62), (0.7, 0, 1.85), (1.45, 0, 2.15)]
    torso(d, B, [(1.1, 0.95), (0.95, 0.82), (1.4, 1.3), (0.85, 0.85)], n=5, belly="b", shoulder="gd")
    for i, (x, z, w) in enumerate(((0.95, 2.62, 0.95), (0.05, 2.36, 0.85), (-1.65, 2.09, 0.8))):   # Sattelflecken
        d.box(f"sf{i}", (0.6, w, 0.16), (x, 0, z), "gd", rot=pitch((14, 12, 0)[i]))
    # Hals aufgerichtet
    N = smooth([(1.3, 0, 2.1), (2.1, 0, 2.55), (2.35, 0, 3.35), (2.9, 0, 3.85)], 4)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    J = ["Neck", "Neck", "Neck2", "Neck2"]
    W = (0.92, 0.76, 0.66, 0.62)
    tube(d, "ne", N, [(w, w) for w in W], "g", J, up=(-1, 0, 0.6), extend=0.16)
    for i in range(4):
        a, b, w = N[i], N[i + 1], W[i]
        v = norm(vsub(b, a))
        o = cross((0, 1, 0), v)
        d.beam(f"nb{i}", vadd(a, vmul(o, w * 0.5)), vadd(b, vmul(o, w * 0.5)), w * 0.62, 0.12, "b", J[i], up=o)
        d.beam(f"nf{i}", vadd(vlerp(a, b, 0.2), vmul(o, -w * 0.3)), vadd(vlerp(a, b, 0.75), vmul(o, -w * 0.3)), w * 1.08, w * 0.6, "gd", J[i], up=vmul(o, -1))
    k = dhead(d, (3.1, 0, 3.65), pitch(-6), 1.12, parent="Neck2", jaw_open=14, skull=(0.95, 0.98, 0.58), snout=(1.1, 0.62, 0.32),
              bridge=0.7, taper=0.74, nose="bump", brow=16, eye=1.15, eye_z=0.6, upper=3, lower=1, fang=1.0, tooth=0.12, jaw=(0.95, 0.17),
              lip="gd", cheek=False)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.2, s * 0.32, 0.52), (-0.95, s * 0.28, 0.42), 1.35, 0.25, 3, -14, (0, 1, 0), role="gd", tip_role="gl")
        k.blade(f"oh{sd}", (-0.2, s * 0.44, 0.3), (-0.85, s * 0.95, 0.15), 0.4, (0.3, 0, 1), 0.1, "gl")
    # breite runde Gleitflügel
    S = (0.7, 0.55, 2.35)                                                      # Möwenflügel: innen steil hoch, aussen nach unten gebogen
    tips = [(0.35, 5.3, 2.75), (-1.35, 5.0, 2.1), (-2.2, 3.7, 2.15), (-2.0, 2.2, 2.35)]
    bat_wing(d, S, (0.95, 1.45, 3.7), (0.95, 2.7, 4.25), tips, (-1.1, 0.4, 1.95), bone=0.18, th=0.07, sag=0.16, inner_sag=0.22, membrane="gl",
             membrane2="gl", bone_role="g", finger_role="gd", claw="b", pre="g")
    # Läuferbeine: kräftige Schenkel, leicht nach aussen gestellt
    drake_legs4(d, -1.65, 0.75, 0.5, 1.55, 0.68, wf=0.64, stance=1.5, toes=2, claw=0.32, dark="gd", ground=-0.45)
    # Schwanz
    T = smooth([(-1.9, 0, 1.6), (-3.2, 0, 1.2), (-4.6, 0, 0.95), (-5.8, 0, 1.4), (-6.4, 0, 2.3)], 6)
    J = ["Tail1", "Tail2", "Tail2", "Tail3", "Tail3", "Tail4"]
    for i, q in enumerate((0, 1, 3, 5)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[q])
    TW = (0.92, 0.76, 0.62, 0.48, 0.36, 0.28)
    tube(d, "ta", T, [(w, w * 0.94) for w in TW], "g", J)
    for i in range(1, 6):
        w = TW[i]
        a, b = vlerp(T[i], T[i + 1], 0.25), vlerp(T[i], T[i + 1], 0.75)
        d.beam(f"tf{i}", vadd(a, (0, 0, w * 0.2)), vadd(b, (0, 0, w * 0.2)), w * 1.1, w * 0.66, "gd", J[i])
    v = norm(vsub(T[-1], T[-2]))
    for q, (n, w) in enumerate((((0, 1, 0), 0.8), ((1, 0, 0.5), 0.6))):          # Flammenspitze
        blade(d, f"fe{q}", T[-1], vadd(T[-1], vmul(v, 1.35)), w, n, 0.2, "gl", "Tail4")
    blade(d, "ff", T[-1], vadd(T[-1], vmul(v, 0.8)), 0.42, (0, 1, 0), 0.28, "am", "Tail4")
    for n, (x, z, sc, j) in enumerate(((-0.95, 2.1, 1.15, "Body"), (-2.15, 2.0, 1.1, "Tail1"), (-3.3, 1.6, 0.95, "Tail2"))):
        torch(d, n + 1, (x, 0, z), sc, j)
    return finish(d, neon_names=("fl", "fe"), never=("f", "hho", "g", "ta5", "ta4"))

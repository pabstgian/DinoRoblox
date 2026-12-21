"""Moltenarch – Feuer-Insel, Mythic, Grösse 9. Gewaltiger Lavadrache mit Basaltpanzer und fünf Lavaschwänzen.

Erkennungsmerkmal: hinten schwingen fünf glühende Lavaschwänze (Rest der alten Krake), Brust und Kehle leuchten wie flüssige
Lava, schwarze Basaltplatten und kleine Schlote auf dem Rücken, riesige Lavaschwingen mit schwarzen Knochen.
Gelenke zusätzlich: Neck, Neck2, Wing/WingTip, Tail1..4, TentL1/TentL2/TentR1/TentR2 (Nebenschwänze) mit TentTip...
"""
from dragons._bausteine import *

PAL = palette(
    (0.74, 0.16, 0.07),            # g   Lavarot
    light=(0.95, 0.38, 0.08),      # gl  Glut-Orange
    dark=(0.42, 0.09, 0.07),       # gd  dunkles Rot
    darker=(0.17, 0.15, 0.18),     # gdd Basalt
    belly=(0.36, 0.33, 0.37),      # b   heller Basalt
    belly_dark=(0.26, 0.23, 0.27), # bd
    mouth=(1.0, 0.50, 0.10), mouth_dark=(0.55, 0.12, 0.05),
    eye=(1.0, 0.74, 0.16),         # am  glühendes Gelb
)


def kette(d, n, P, S, J, parent="Body", role="g", belly=None, fin=None, fin_h=0.5, fin_w=0.6, fin_th=0.14, fin_every=1):
    """Hals oder Schwanz entlang P (vom Rumpf weg): S = (Breite, Höhe) je Stück, J = Gelenk je Stück (wird angelegt).
    belly = Rolle der Platten an der Unter-/Vorderseite, fin = Rolle(n) der Rückenzacken."""
    last = parent
    for i in range(len(P) - 1):
        a, b, (w, h), j = P[i], P[i + 1], S[i], J[i]
        if j != last:
            d.joint(j, last, a)
            last = j
        u = norm(vsub(b, a))
        f = norm(cross((0, 1, 0), vmul(u, -1) if n == "ta" else u))       # Bauchseite
        d.beam(f"{n}{i}", a, b, w, h, role if isinstance(role, str) else role[i], j, up=vmul(f, -1), extend=0.24 * min(w, h))
        if belly:
            o = vmul(f, h / 2)
            d.beam(f"{n}u{i}", vadd(vlerp(a, b, 0.04), o), vadd(vlerp(a, b, 0.96), o), w * 0.66, h * 0.16 + 0.03,
                   belly if isinstance(belly, str) else belly[i % len(belly)], j, up=f)
        if fin and i % fin_every == 0:
            back = u if n == "ta" else vmul(u, -1)
            p = vadd(vlerp(a, b, 0.5), vmul(f, -0.42 * h))
            blade(d, f"{n}f{i}", p, vadd(p, vadd(vmul(f, -fin_h * (0.4 + 0.6 * h)), vmul(back, 0.42 * fin_h))), fin_w * (0.3 + 0.7 * h),
                  (0, 1, 0), fin_th, fin if isinstance(fin, str) else fin[(i // fin_every) % len(fin)], j)


def build():
    d = Dino("Moltenarch", PAL, "Sauropod", 0.59)
    d.joint("Body", "Root", (-0.3, 0, 3.0))
    # Rumpf: breite glühende Brust, schmale Taille
    torso(d, [(-2.0, 0, 2.85), (-0.8, 0, 2.95), (0.65, 0, 3.35), (1.6, 0, 4.0)], [(1.45, 1.4), (1.25, 1.2), (1.95, 2.0), (1.15, 1.2)],
          belly="am", belly2="gl", keel=0.2)
    # Basaltpanzer: Platten über Rücken und Flanke, in der Mitte Schlote mit Glut
    for i, (x, z, a, w) in enumerate(((0.75, 4.15, 24, 1.05), (-0.35, 3.72, 12, 0.85), (-1.45, 3.45, 2, 0.95))):
        for sd, s in SIDES:
            d.box(f"ba{sd}{i}", (0.98, w, 0.24), (x, (0.3 + 0.42 * w) * s, z - 0.12), "gdd" if i != 1 else "bd", rot=mmul(pitch(a), roll(-38 * s)))
        L = (1.35, 1.6, 1.25)[i]
        u = norm((-0.55, 0, 1))
        d.beam(f"sl{i}", (x, 0, z - 0.1), vadd((x, 0, z), vmul(u, L * 0.75)), 0.5, 0.5, "gdd", up=(1, 0, 0))
        d.spike(f"sg{i}", 0.3, 0.42, vadd((x, 0, z), vmul(u, L * 0.72)), u, "am")
    # Hals: kräftiger S-Bogen, Kehle glüht
    N = smooth([(1.45, 0, 3.85), (2.3, 0, 4.6), (2.45, 0, 5.7), (3.1, 0, 6.6)], 5)
    kette(d, "ne", N, [(1.15, 1.2), (1.02, 1.05), (0.92, 0.95), (0.86, 0.88), (0.84, 0.84)], ["Neck", "Neck", "Neck2", "Neck2", "Neck2"],
          belly="am", fin="gdd", fin_h=0.75, fin_w=0.8, fin_th=0.24)
    k = dhead(d, (3.25, 0, 6.42), pitch(-8), 1.65, parent="Neck2", jaw_open=20, skull=(0.95, 0.95, 0.64), snout=(1.05, 0.6, 0.38),
              bridge=0.75, taper=0.78, nose="bump", brow=24, eye=1.05, upper=3, lower=2, tooth=0.16, fang=1.4, top="gdd", lip="gdd",
              under="am", cheek=False)
    for sd, s in SIDES:                                            # ein grosses Hornpaar aus Basalt, Spitzen glühen
        H = smooth([k.p(q) for q in ((-0.05, 0.34 * s, 0.5), (-0.75, 0.62 * s, 0.98), (-1.5, 0.84 * s, 1.0), (-2.25, 0.86 * s, 1.35))], 4)
        tube(d, f"ho{sd}", H, [(0.62, 0.62), (0.52, 0.52), (0.4, 0.4), (0.27, 0.27)], "gdd", "Head")
        d.spike(f"hs{sd}", 0.22, 0.6, H[4], vsub(H[4], H[3]), "am", "Head")
        k.blade(f"wa{sd}", (-0.05, 0.42 * s, 0.15), (-0.95, 0.95 * s, -0.05), 0.46, (0.3, 0, 1), 0.16, "gdd")
    # Lavaschwingen: schwarze Knochen, Haut glüht zum Handgelenk hin gelb
    W, tips = (0.95, 4.6, 8.0), [(-0.5, 9.4, 10.3), (-2.8, 9.2, 7.7), (-4.0, 7.3, 5.4), (-3.5, 4.4, 4.0)]
    bat_wing(d, (0.85, 0.85, 4.1), (0.1, 2.6, 6.4), W, tips, (-1.3, 0.6, 3.4), bone=0.34, th=0.08, sag=0.2, membrane="gl", membrane2="gl",
             bone_role="gdd", finger_role="gdd", claw="am", inner_sag=0.16)
    for sd, s in SIDES:
        for i in range(3):                                         # Glutkern am Handgelenk
            tri(d, f"wg{sd}{i}", mirror(W, s), mirror(vlerp(W, tips[i], 0.55), s), mirror(vlerp(W, tips[i + 1], 0.55), s), 0.13, "am", f"WingTip{sd}")
        for i, (a, b) in enumerate(((tips[0], tips[1]), (tips[1], tips[2]), (tips[2], tips[3]))):       # Lava tropft vom Hautrand
            q = mirror(vlerp(vlerp(a, b, 0.5), W, 0.17), s)
            blade(d, f"wt{sd}{i}", q, vadd(q, (-0.35, 0, -1.25 + 0.2 * i)), 0.42, (0.4, s, 0), 0.12, "am", f"WingTip{sd}")
    # Beine
    drake_legs4(d, -1.7, 0.75, 0.86, 2.85, w=1.2, wf=1.1, dark="gdd", nail="b", claw=0.3, toes=2)
    for sd, s in SIDES:                                            # glühende Risse auf Schulter und Schenkel
        blade(d, f"rv{sd}", (1.0, 1.42 * s, 3.0), (0.35, 1.45 * s, 2.0), 0.26, (0, 1, 0), 0.14, "am", f"FrontUpper{sd}")
        blade(d, f"rl{sd}", (-1.55, 1.47 * s, 3.0), (-2.05, 1.5 * s, 1.95), 0.28, (0, 1, 0), 0.14, "am", f"LegUpper{sd}")
        blade(d, f"rm{sd}", (-1.2, 1.47 * s, 2.55), (-1.35, 1.5 * s, 1.75), 0.2, (0, 1, 0), 0.14, "am", f"LegUpper{sd}")
    # fünf Lavaschwänze
    T = smooth([(-1.9, 0, 2.85), (-3.3, 0, 2.35), (-4.9, 0, 1.9), (-6.4, 0, 2.3), (-7.4, 0, 3.6)], 6)
    kette(d, "ta", T, [(1.15, 1.15), (0.95, 0.95), (0.78, 0.78), (0.62, 0.62), (0.46, 0.46), (0.32, 0.32)],
          ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail4"], role=["g", "g", "g", "g", "gl", "gl"])
    d.spike("tk", 0.36, 1.1, T[6], vsub(T[6], T[5]), "am", "Tail4")
    for sd, s in SIDES:
        for i, C in enumerate((((-2.6, 0.35, 2.7), (-3.6, 1.5, 2.6), (-4.8, 2.3, 2.7), (-5.5, 2.6, 3.9), (-5.0, 2.7, 4.8)),
                               ((-2.4, 0.4, 2.4), (-3.3, 1.5, 1.4), (-4.7, 2.2, 0.75), (-6.0, 2.0, 1.1), (-6.5, 1.5, 2.0)))):
            Q = smooth([mirror(p, s) for p in C], 5)
            a, b = f"Tent{sd}{i + 1}", f"TentTip{sd}{i + 1}"
            d.joint(a, "Tail1", Q[0]), d.joint(b, a, Q[3])
            tube(d, f"te{sd}{i}", Q, [(0.66, 0.66), (0.56, 0.56), (0.46, 0.46), (0.36, 0.36), (0.26, 0.26)], "g", [a, a, a, b, b])
            d.parts[-3].role, d.parts[-2].role, d.parts[-1].role = "gd" if i else "g", "gl", "gl"
            d.spike(f"tq{sd}{i}", 0.3, 0.85, Q[5], vsub(Q[5], Q[4]), "am", b)
    return finish(d, first=("lto", "lcl", "vto", "vcl", "neu", "tb", "ri", "wt", "hlt", "hut", "hwa"), never=("te", "ta", "tk", "ho", "sl", "hsk", "hju"))

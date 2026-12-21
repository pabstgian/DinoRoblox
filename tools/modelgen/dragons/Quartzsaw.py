"""Quartzsaw – Hybrid Feuer + Kristall, Epic, Grösse 5. Glutroter Läufer mit Sägeblatt aus Rosenquarz.

Erkennungsmerkmal: vom Nacken bis zur Hüfte läuft ein gewölbtes Sägeblatt aus rosa und weissen Quarzplatten mit nach vorne gehakten
Zähnen. Läuft auf zwei Beinen, Leib waagrecht, Schwanz gestreckt; die Flügel sind wie ein Mantel nach unten ausgebreitet.
Gelenke zusätzlich: Neck2, ArmUpper/ArmLower L/R, WingL/R, WingTipL/R, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.94, 0.22, 0.12),            # g   Glutrot
    light=(1.0, 0.72, 0.89),       # gl  Rosenquarz
    dark=(0.32, 0.22, 0.27),       # gd  Kohle
    darker=(0.17, 0.12, 0.16),     # gdd
    belly=(1.0, 0.94, 0.96),       # b   Milchquarz
    belly_dark=(1.0, 0.56, 0.14),  # bd  Glutorange
    mouth=(0.96, 0.44, 0.42), mouth_dark=(0.56, 0.12, 0.14),
    eye=(1.0, 0.86, 0.30),         # am  Funkengelb
)


def build():
    d = Dino("Quartzsaw", PAL, "Raptor", 0.6)
    d.joint("Body", "Root", (-0.2, 0, 2.9))
    B = [(-1.8, 0, 2.9), (-0.85, 0, 2.85), (0.75, 0, 3.0), (1.6, 0, 3.35)]
    torso(d, B, [(1.2, 1.2), (1.05, 1.0), (1.5, 1.55), (1.0, 1.05)], n=5, belly="bd", shoulder="gd")
    # Sägeblatt: durchgehendes Band, darauf Zähne mit steiler Vorderkante
    C, R = (-0.35, 0, 1.45), 2.95
    A = [148, 132, 116, 100, 84, 68, 52]

    def rad(a, r):
        a = math.radians(a)
        return (C[0] + r * math.cos(a), 0, C[2] + r * math.sin(a))
    for i in range(6):
        a, b = A[i], A[i + 1]
        plate(d, f"sb{i}", rad(a - 0.5, R - 0.2), rad(b + 0.5, R - 0.2), 0.85, 0.3, (0, 1, 0), "b")
        h = (0.8, 1.0, 1.15, 1.15, 1.0, 0.8)[i]
        tri(d, f"sz{i}", rad(a, R + 0.1), rad(b, R + 0.1), rad(b - 5, R + 0.1 + h), 0.24, "gl")
    # Hals und Kopf
    N = smooth([(1.4, 0, 3.3), (2.2, 0, 3.75), (2.4, 0, 4.6), (3.1, 0, 5.05)], 4)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    for i in range(4):
        a, b, w, j = N[i], N[i + 1], (0.98, 0.84, 0.74, 0.68)[i], "Neck" if i < 2 else "Neck2"
        v = norm(vsub(b, a))
        n = cross(v, (0, 1, 0))
        n = n if n[2] - n[0] > 0 else vmul(n, -1)
        d.beam(f"ne{i}", a, b, w * 0.92, w, "g", j, up=n, extend=0.24 * w)
        o = vmul(n, -0.5 * w)
        d.beam(f"nb{i}", vadd(vlerp(a, b, 0.05), o), vadd(vlerp(a, b, 0.92), o), w * 0.64, 0.13, "bd", j, up=n)
    k = dhead(d, (3.25, 0, 4.88), pitch(-8), 1.15, parent="Neck2", jaw_open=18, skull=(0.95, 0.84, 0.62), snout=(1.15, 0.52, 0.34), bridge=0.65,
              taper=0.72, nose="flat", brow=24, eye=1.15, eye_x=0.28, upper=4, lower=3, fang=1.3, tooth=0.14, jaw=(0.94, 0.18), cheek=False,
              top="gd", lip="gd", under="bd")
    for sd, s in SIDES:                                             # Quarzhörner: gerade Zapfen, V-förmig nach oben aussen
        crystal(d, f"ho{sd}", k.p((-0.15, s * 0.28, 0.5)), k.dir((-0.6, s * 0.6, 0.85)), 1.5, 0.27, "gl", "Head", tip_role="b", cut=0.5)
        k.blade(f"oh{sd}", (-0.15, s * 0.38, 0.2), (-0.9, s * 0.8, 0.0), 0.38, (0.3, 0, 1), 0.12, "gd")
    # Mantelflügel: Handgelenk hoch aussen, Finger fallen nach unten
    W = (1.3, 3.3, 5.0)
    tips = [(-0.4, 6.9, 5.3), (-2.5, 6.3, 3.4), (-3.2, 4.4, 2.0)]
    bat_wing(d, (0.75, 0.7, 3.55), (0.5, 1.9, 4.6), W, tips, (-1.5, 0.6, 2.9), bone=0.24, th=0.08, sag=0.2, inner_sag=0.2, membrane="gl",
             membrane2="b", bone_role="g", finger_role="gd", claw="am")
    for p in d.parts:                                               # innerstes Feld glutorange
        if p.name[:3] in ("wmd", "wme", "wmf"):
            p.role = "bd"
    # Laufbeine und kleine Greifarme
    for sd, s in SIDES:
        x = 0.35 * s
        drake_leg(d, sd, s, (-1.0, 0.62, 2.6), (-0.6, 0.8, 1.55), (-0.45 + x, 0.85, 0.17), 1.0, dark="gd", nail="b", claw=0.32, scale="gd")
        H, K, F = (1.15, 0.62 * s, 2.85), (0.95, 0.85 * s, 2.15), (1.6, 0.75 * s, 1.85)
        ju, jl = d.joint(f"ArmUpper{sd}", "Body", H), d.joint(f"ArmLower{sd}", f"ArmUpper{sd}", K)
        d.beam(f"ao{sd}", H, K, 0.4, 0.44, "g", ju, extend=0.18)
        d.beam(f"au{sd}", K, F, 0.32, 0.34, "gd", jl, extend=0.14)
        for i in range(2):
            d.spike(f"ak{sd}{i}", 0.18, 0.42, vadd(F, (0.06, (i - 0.5) * 0.2, 0)), (0.9, (i - 0.5) * 0.4, -0.5), "b", jl)
    # gestreckter Schwanz, Quarzklinge als Spitze
    T = smooth([(-1.75, 0, 2.95), (-3.2, 0, 2.75), (-4.7, 0, 2.95), (-6.0, 0, 3.6)], 5)
    J = ["Tail1", "Tail1", "Tail2", "Tail3", "Tail4"]
    for i, a in enumerate((0, 2, 3, 4)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[a])
    tube(d, "ta", T, [(0.98 - 0.15 * i, 0.96 - 0.15 * i) for i in range(5)], "g", J)
    for i in range(4):
        m = vlerp(T[i], T[i + 1], 0.5)
        blade(d, f"tz{i}", vadd(m, (0.1, 0, 0.2)), vadd(m, (-0.35, 0, 0.75 - 0.06 * i)), 0.45, (0, 1, 0), 0.15, "gdd", J[i])
    v = norm(vsub(T[5], T[4]))
    blade(d, "te0", vadd(T[5], vmul(v, 0.35)), vadd(T[5], vmul(v, 1.6)), 0.7, (0, 1, 0), 0.18, "gl", "Tail4")
    blade(d, "te1", vadd(T[5], vmul(v, 0.36)), vadd(T[5], vmul(v, -0.4)), 0.7, (0, 1, 0), 0.18, "b", "Tail4")
    return finish(d, neon_names=("sz", "wmaL0", "wmbL0", "wmaR0", "wmbR0"), never=("sb", "sz", "w", "ne", "ta", "te", "hho"))

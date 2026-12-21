"""Doublemaw – Feuer-Insel, Legendary, Grösse 7. Vorne ein Drachenkopf, am Schwanzende ein zweites, augenloses Maul.

Erkennungsmerkmal: zweigeteilter Drache. Vorne aschehell mit gelbem Feuer im Maul, hinten Obsidian mit roter Lava im
riesigen Schwanzmaul, das nach hinten beisst. Auch die Flügel sind vorne orange und hinten rot.
Gelenke: Neck2, Wing/WingTip, Tail1..3, Maw (Oberkiefer hinten), MawJaw (Unterkiefer hinten).
"""
from dragons._bausteine import *

PAL = palette(
    (0.80, 0.73, 0.68),            # g   Asche hell (vorne)
    light=(1.0, 0.58, 0.16),       # gl  Orange (vorne)
    dark=(0.24, 0.17, 0.22),       # gd  Obsidian (hinten)
    darker=(0.40, 0.29, 0.34),     # gdd Obsidian Glanz
    belly=(1.0, 0.90, 0.72),       # b
    belly_dark=(0.58, 0.48, 0.46), # bd
    mouth=(1.0, 0.20, 0.10),       # p   Lavarot (hinten, leuchtet)
    mouth_dark=(0.55, 0.05, 0.05),
    eye=(1.0, 0.84, 0.18),         # am  Feuergelb (vorne)
)


def build():
    d = Dino("Doublemaw", PAL, "Sauropod", 0.9)
    d.joint("Body", "Root", (-0.1, 0, 2.1))
    # Rumpf: vordere Hälfte hell, hintere dunkel, gezackte Naht
    d.box("bv", (1.5, 1.6, 1.5), (0.75, 0, 2.2), "g", rot=pitch(4))
    d.box("bv2", (1.0, 1.85, 1.05), (0.95, 0, 2.3), "g")
    d.box("bh", (1.7, 1.56, 1.42), (-0.75, 0, 2.15), "gd", rot=pitch(-4))
    d.box("bh2", (1.0, 1.8, 1.0), (-0.95, 0, 2.2), "gd")
    d.box("bu", (1.5, 1.15, 0.2), (0.8, 0, 1.44), "b")
    d.box("bw", (1.4, 1.15, 0.2), (-0.8, 0, 1.42), "gdd")
    for sd, s in SIDES:
        for i in range(3):                                      # Naht: Zacken greifen ineinander
            z = 1.75 + 0.42 * i
            blade(d, f"nd{sd}{i}", (-0.1, 0.8 * s, z), (0.55, 0.83 * s, z), 0.42, (0, 1, 0), 0.1, "gd")
    # Hals und vorderer Kopf
    N = [(1.3, 0, 2.5), (2.05, 0, 2.95), (2.5, 0, 3.6), (2.95, 0, 4.1)]
    J = ["Neck", "Neck2", "Neck2"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    tube(d, "ne", N, [(1.1, 1.1), (0.88, 0.9), (0.78, 0.8)], "g", J)
    for i in range(3):
        d.beam(f"nu{i}", vadd(N[i], (0.32, 0, -0.32)), vadd(N[i + 1], (0.32, 0, -0.32)), 0.74 - 0.08 * i, 0.22, "b", J[i])
    k = dhead(d, (3.05, 0, 3.95), pitch(-6), 1.25, parent="Neck2", jaw_open=24, skull=(0.95, 0.92, 0.66), snout=(1.0, 0.64, 0.36),
              bridge=0.7, taper=0.82, brow=18, eye=1.1, upper=4, lower=2, fang=1.5, tooth=0.17, top="gl", lip="bd", socket="gd")
    k.box("fe", (0.95, 0.42, 0.1), (0.66, 0, 0.05), "am", jaw=True)                      # Feuer im Maul
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.32, 0.64), (-0.75, s * 0.4, 0.55), 1.45, 0.25, 3, 24, (0, -1, 0), "bd", "b", 0.5)
        k.blade(f"wa{sd}", (-0.05, s * 0.46, 0.25), (-0.75, s * 0.95, 0.3), 0.45, (0.3, 0, 1), 0.12, "gl")
    # Schwanz so dick wie ein Hals, hebt sich nach hinten
    T = [(-1.4, 0, 2.35), (-2.3, 0, 2.35), (-3.15, 0, 2.8), (-3.75, 0, 3.6)]
    for i in range(3):
        d.joint(f"Tail{i + 1}", "Body" if i == 0 else f"Tail{i}", T[i])
    tube(d, "ta", T, [(1.15, 1.1), (0.96, 0.92), (0.88, 0.85)], "gd", ["Tail1", "Tail2", "Tail3"])
    for sd, s in SIDES:
        for i in range(1, 3):
            d.box(f"tg{sd}{i}", (0.12, 0.06, 0.55), vadd(vlerp(T[i], T[i + 1], 0.55), (0, (0.59, 0.49, 0.45)[i] * s, 0)), "p", f"Tail{i + 1}", rot=pitch(-20 - 14 * i))
    # hinteres Maul: grösser, ohne Augen, weit offen, Lava innen
    m = dhead(d, (-3.85, 0, 3.55), rot(yaw(180), pitch(12)), 1.5, j="Maw", jj="MawJaw", parent="Tail3", pre="m", jaw_open=40,
              skull=(0.8, 1.0, 0.6), snout=(1.25, 0.9, 0.4), bridge=0.9, taper=0.78, nose=None, brow=None, eye=0.5, upper=0,
              lower=0, jaw=(0.95, 0.28), cheek=False, main="gd", top="gdd", lip="gdd", under="gdd")
    d.remove(lambda p: p.name.startswith(("mso", "mey", "mpu", "msh", "mto", "mji", "mroof")))
    m.box("la", (1.45, 0.7, 0.14), (0.78, 0, 0.0), "p", jaw=True)                         # Lava
    m.box("lb", (1.4, 0.7, 0.1), (0.85, 0, -0.02), "p")
    m.box("lc", (0.2, 0.8, 0.5), (0.05, 0, -0.06), "p")
    for sd, s in SIDES:
        for i in range(4):                                       # grosse Hauer oben und unten
            x = 0.6 + 0.34 * i
            L = (0.34, 0.44, 0.38, 0.6)[i]
            y = 0.42 if i < 2 else 0.35
            m.blade(f"zo{sd}{i}", (x, s * y, 0.04), (x + 0.06, s * y, -L), 0.25, (0, 1, 0), 0.12, "w")
            m.blade(f"zu{sd}{i}", (x + 0.06, s * (y - 0.03), -0.04), (x + 0.14, s * (y - 0.03), L * 0.85), 0.22, (0, 1, 0), 0.12, "w", jaw=True)
        for i, (x, z, dv, L) in enumerate(((0.05, 0.58, (-0.75, 0.45 * s, 0.75), 0.85), (-0.15, 0.3, (-0.6, 0.95 * s, 0.1), 0.75),
                                           (0.0, -0.05, (-0.6, 0.8 * s, -0.6), 0.65))):
            m.horn(f"ho{sd}{i}", (x, s * 0.4, z), dv, L, 0.24, 1, role="gdd", tip_role="p")
    for i in range(3):
        m.blade(f"kz{i}", (0.1 + 0.42 * i, 0, 0.6 - 0.08 * i), (-0.2 + 0.42 * i, 0, 1.08 - 0.12 * i), 0.4, (0, 1, 0), 0.14, "p")
    # Flügel: weit zur Seite, vordere Bahn orange, hintere rot
    bat_wing(d, (0.35, 0.65, 2.85), (0.45, 1.7, 3.9), (0.6, 2.8, 4.7), [(1.6, 5.4, 5.7), (-0.2, 5.8, 4.6), (-1.7, 4.6, 3.4)], (-0.75, 0.7, 2.6),
             bone=0.21, sag=0.22, membrane="gl", membrane2="p", bone_role="g", finger_role="gd", claw="b", inner_sag=0.3)
    # Rückenzacken: vorne orange, hinten Obsidian
    for i, (q, h, r, j) in enumerate((((2.45, 0, 4.1), 0.55, "gl", "Neck2"), ((1.95, 0, 3.45), 0.65, "gl", "Neck2"), ((1.4, 0, 3.05), 0.7, "gl", "Neck"),
                                      ((0.6, 0, 2.92), 0.8, "gl", "Body"), ((-0.95, 0, 2.84), 0.8, "gdd", "Body"),
                                      ((-1.9, 0, 2.88), 0.7, "gdd", "Tail1"), ((-2.75, 0, 3.05), 0.6, "gdd", "Tail2"))):
        back = -0.45 if i < 4 else 0.45
        blade(d, f"za{i}", vadd(q, (0, 0, -0.12)), vadd(q, (back * h, 0, h)), 0.58, (0, 1, 0), 0.18, r, j)
    for sd, s in SIDES:
        drake_leg(d, sd, s, (1.0, 0.72, 2.0), (0.92, 0.95, 1.05), (1.0, 0.95, 0.15), 0.82, names=("FrontUpper", "FrontLower", "FrontFoot"),
                  pre="v", main="g", dark="gl", nail="w", front=True)
        drake_leg(d, sd, s, (-0.95, 0.72, 2.0), (-0.82, 0.95, 1.05), (-1.05, 0.95, 0.15), 0.86, main="gd", dark="gdd", nail="p")
    return finish(d, neon_names=("mla", "mlb", "mlc", "rl", "tg", "mri", "mkz"), never=("mzo", "mh", "za", "wm", "wf"))

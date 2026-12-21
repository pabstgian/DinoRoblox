"""Opalisk – Kristall-Insel, Rare, Grösse 4. Schleichender Kletterdrache mit Fächerschwingen aus Opalfeldern und Rollschwanz.

Erkennungsmerkmal: jedes Feld der runden Fächerflügel hat eine andere Opalfarbe (Rosa, Gelb, Mint), der dünn auslaufende Schwanz
rollt sich zur Spirale. Vom Chamäleon bleiben nur Rollschwanz, Farbwechsel und die einzeln drehenden Augen (Gelenke EyeL, EyeR).
"""
from dragons._bausteine import *

PAL = palette(
    (0.16, 0.80, 0.72),            # g   Opaltürkis
    light=(1.0, 0.85, 0.36),       # gl  Opalgelb
    dark=(1.0, 0.46, 0.66),        # gd  Opalrosa
    darker=(0.09, 0.34, 0.48),     # gdd Petrol
    belly=(0.95, 0.98, 0.86),      # b
    belly_dark=(0.52, 0.93, 0.84), # bd  Türkis hell
    mouth=(0.95, 0.38, 0.46),
    eye=(1.0, 0.72, 0.22),
)


def build():
    d = Dino("Opalisk", PAL, "Sprawler", 0.72)
    d.joint("Body", "Root", (-0.2, 0, 1.75))
    B = [(-1.45, 0, 1.6), (-0.65, 0, 1.75), (0.35, 0, 1.8), (1.05, 0, 2.2)]
    torso(d, B, [(0.78, 0.8), (0.66, 0.68), (1.0, 1.12), (0.68, 0.74)], n=4)
    N = smooth([(0.95, 0, 2.12), (1.7, 0, 2.35), (2.2, 0, 2.9), (2.85, 0, 3.2)], 4)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    J = ["Neck", "Neck", "Neck2", "Neck2"]
    tube(d, "ne", N, [(0.66, 0.72), (0.58, 0.62), (0.52, 0.55), (0.48, 0.5)], "g", J, extend=0.18)
    for i in range(4):
        f = norm(cross((0, 1, 0), vsub(N[i + 1], N[i])))
        o = vmul(f, 0.35 - 0.03 * i)
        d.beam(f"nb{i}", vadd(N[i], o), vadd(N[i + 1], o), 0.4, 0.1, "b", J[i], up=f)
    for i, (x, z, j) in enumerate(((1.15, 2.6, "Neck"), (0.2, 2.35, "Body"), (-0.5, 2.1, "Body"), (-1.2, 1.98, "Body"))):
        blade(d, f"za{i}", (x + 0.05, 0, z - 0.08), (x - 0.38, 0, z + 0.4), 0.44, (0, 1, 0), 0.13, "gdd", j)
    # Rollschwanz: dünn auslaufende Spirale
    c, r = (-3.75, 0, 2.05), 1.12
    T = [(-1.4, 0, 1.6), (-2.2, 0, 1.25), (-3.0, 0, 0.98)]
    for i in range(10):
        t, q = math.radians(-92 - 47 * i), r * (1 - 0.078 * i)
        T.append((c[0] + q * math.cos(t), 0, c[2] + q * math.sin(t)))
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[3]), d.joint("Tail3", "Tail2", T[7])
    for i in range(12):
        w, j = 0.62 - 0.042 * i, "Tail1" if i < 3 else "Tail2" if i < 7 else "Tail3"
        d.beam(f"ta{i}", T[i], T[i + 1], w, w, "g", j, extend=w * 0.4)
        if i % 2:
            d.beam(f"tr{i}", vlerp(T[i], T[i + 1], 0.3), vlerp(T[i], T[i + 1], 0.7), w * 1.12, w * 1.12, "gd" if i % 4 == 1 else "gl", j)
        if i in (4, 6):
            m = vlerp(T[i], T[i + 1], 0.5)
            o = norm(vsub(m, c)) if i > 2 else (0, 0, 1)
            blade(d, f"tz{i}", vadd(m, vmul(o, w * 0.45)), vadd(m, vmul(o, w * 0.5 + 0.34)), 0.36, (0, 1, 0), 0.12, "gdd", j)
    k = dhead(d, (2.95, 0, 3.03), pitch(-3), 1.08, parent="Neck2", jaw_open=15, skull=(0.9, 0.8, 0.64), snout=(0.9, 0.52, 0.32),
              bridge=0.7, taper=0.74, nose="bump", brow=None, upper=2, lower=1, fang=1.2, cheek=False, top="bd", socket="gdd", lip="bd")
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.25, 0.58), (-0.95, s * 0.3, 0.5), 1.5, 0.22, 3, 17, (0, 1, 0), "gdd", "gl")
        k.blade(f"oh{sd}", (-0.2, s * 0.34, 0.3), (-0.9, s * 0.8, 0.35), 0.36, (0.3, 0, 1), 0.1, "gd")
        at = k.p((0.3, s * 0.33, 0.44))                                  # Drehaugen
        j = d.joint(f"Eye{sd}", "Head", at)
        f = Frame(at, mmul(k.f.r, yaw(66 * s)))
        d.box(f"ea{sd}", (0.36, 0.5, 0.36), (0.04, 0, 0), "g", j, frame=f)
        d.box(f"eb{sd}", (0.36, 0.36, 0.5), (0.04, 0, 0), "g", j, frame=f)
        d.box(f"ec{sd}", (0.12, 0.35, 0.33), (0.19, 0, 0), "am", j, frame=f)
        d.box(f"ed{sd}", (0.12, 0.13, 0.27), (0.215, 0, 0), "k", j, frame=f)
        d.box(f"ee{sd}", (0.12, 0.07, 0.07), (0.23, -0.09 * s, 0.08), "w", j, frame=f)
        d.box(f"ef{sd}", (0.42, 0.5, 0.1), (0.05, 0, 0.23), "bd", j, frame=f, rot=pitch(8))
    # Fächerschwingen: jedes Feld eine andere Opalfarbe
    bat_wing(d, (0.55, 0.42, 2.3), (0.1, 1.15, 3.2), (0.35, 1.8, 4.05), [(0.1, 2.9, 6.6), (-1.8, 3.7, 5.6), (-2.6, 3.5, 3.9), (-2.0, 2.2, 2.6)],
             (-0.9, 0.3, 2.05), bone=0.16, sag=0.1, inner_sag=0.2, membrane="gd", bone_role="g", finger_role="gdd", claw="gl")
    F = ("gd", "gl", "bd")
    for p in d.parts:
        if p.name[:3] in ("wma", "wmb"):
            p.role = F[int(p.name[4])]
        elif p.name[:3] in ("wmc", "wmd", "wme", "wmf"):
            p.role = "gd"
    for sd, s in SIDES:                                                  # schleichender Gang, Vorderbein greift aus
        drake_leg(d, sd, s, (-1.2, 0.4, 1.6), (-1.0 - 0.15 * s, 0.55, 0.95), (-1.2 - 0.2 * s, 0.62, 0.09), 0.58, toes=2, claw=0.34, dark="gdd", nail="b")
        drake_leg(d, sd, s, (0.45, 0.45, 1.65), (0.5 + 0.18 * s, 0.6, 0.95), (0.7 + 0.32 * s, 0.66, 0.09), 0.52, ("FrontUpper", "FrontLower", "FrontFoot"), pre="v", toes=2,
                  claw=0.34, dark="gdd", nail="b", front=True, bend=1.3)
    return finish(d, never=("w", "ta", "tr"))

"""Skystrider – Eis-Insel, Legendary, Grösse 8. Eleganter Himmelsdrache mit riesigen Schleierflügeln.

Erkennungsmerkmal: gewaltige Flügel aus Nordlicht-Haut (Grün, Türkis), an den Fingern wehen lange Schleier; S-förmig nach
vorne geschwungener Nachthimmel-Hals voller Sterne, Leuchtgeweih, langer Schwanz mit Schleierflosse.
Gelenke zusätzlich: WingL/R, WingTipL/R, Neck2, Neck3, Tail1..5.
"""
from dragons._bausteine import *

PAL = palette(
    (0.60, 0.64, 1.0),             # g   Flieder-Himmelblau
    light=(0.45, 0.96, 0.72),      # gl  Nordlicht-Grün
    dark=(0.32, 0.29, 0.78),       # gd  Nachtblau-Violett
    darker=(0.15, 0.13, 0.42),     # gdd Mitternacht
    belly=(0.94, 0.97, 1.0),       # b   Eisweiss
    belly_dark=(0.36, 0.82, 0.96), # bd  Türkis
    mouth=(0.92, 0.50, 0.72),
    eye=(1.0, 0.95, 0.55),         # am  Sternenlicht
)


def star(d, name, c, n, size, j):
    """Leuchtstern: zwei schmale gekreuzte Streifen."""
    n = norm(n)
    up = norm(vsub((0, 0, 1), vmul(n, n[2])))
    side = cross(n, up)
    plate(d, name + "a", vadd(c, vmul(up, size)), vadd(c, vmul(up, -size)), size * 0.42, 0.07, n, "am", j)
    plate(d, name + "b", vadd(c, vmul(side, size * 0.75)), vadd(c, vmul(side, -size * 0.75)), size * 0.42, 0.08, n, "am", j)


def build():
    d = Dino("Skystrider", PAL, "Sauropod", 0.84)
    # langgestreckter kräftiger Rumpf: tiefe Brust, schmale Taille
    d.joint("Body", "Root", (-0.2, 0, 2.6))
    B = [(-1.8, 0, 2.5), (-0.8, 0, 2.55), (0.2, 0, 2.6), (1.35, 0, 2.85)]
    for i, (w, h) in enumerate(((1.2, 1.2), (1.2, 1.2), (1.5, 1.65))):
        d.beam(f"bo{i}", B[i], B[i + 1], w, h * 0.74, "g", extend=0.25)
        d.beam(f"bq{i}", B[i], B[i + 1], w * 0.72, h, "g", extend=0.2)
    for i in range(5):
        d.box(f"be{i}", (0.52, 0.94, 0.15), (-1.45 + 0.56 * i, 0, (1.9, 1.93, 1.94, 1.82, 1.94)[i]), "b", rot=pitch((0, 2, -4, 4, 14)[i]))
    for sd, s in SIDES:
        star(d, f"sb{sd}0", (0.65, s * 0.77, 2.75), (0, s, 0), 0.42, "Body")
        star(d, f"sb{sd}1", (-0.65, s * 0.63, 2.7), (0, s, 0), 0.28, "Body")
    # Hals: S-Schwung nach vorne
    N = smooth([(1.25, 0, 3.0), (2.0, 0, 3.35), (2.3, 0, 4.2), (2.65, 0, 5.0), (3.5, 0, 5.3)], 5)
    J = ["Neck", "Neck", "Neck2", "Neck2", "Neck3"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2]), d.joint("Neck3", "Neck2", N[4])
    S = (1.12, 0.96, 0.84, 0.76, 0.7)
    for i in range(5):
        a, b, w = N[i], N[i + 1], S[i]
        d.beam(f"ne{i}", a, b, w * 0.92, w, "gd" if i else "g", J[i], up=(-1, 0, 0.6), extend=0.3 * w)
        f = norm(cross((0, 1, 0), vsub(b, a)))                  # zeigt nach vorne-unten
        o = vmul(f, w / 2)
        for q in range(2):
            d.beam(f"nb{i}{q}", vadd(vlerp(a, b, 0.05 + 0.5 * q), o), vadd(vlerp(a, b, 0.46 + 0.5 * q), o), w * 0.66, 0.14, "b", J[i], up=f)
        p = vadd(vlerp(a, b, 0.5), vmul(o, -0.85))
        blade(d, f"nm{i}", p, vadd(p, vadd(vmul(f, -0.8), vmul(norm(vsub(b, a)), -0.55))), 0.66, (0, 1, 0), 0.16, "bd" if i % 2 else "gl", J[i])
        if i:
            for sd, s in SIDES:
                star(d, f"ns{sd}{i}", vadd(vlerp(a, b, 0.5), (0, s * (w * 0.46 + 0.02), 0)), (0, s, 0), 0.34 - 0.03 * i, J[i])
    k = dhead(d, (3.75, 0, 5.12), pitch(-8), 1.45, parent="Neck3", jaw_open=14, skull=(0.92, 0.82, 0.62), snout=(1.15, 0.54, 0.33),
              bridge=0.7, taper=0.76, nose="bump", brow=18, eye=1.15, eye_x=0.3, eye_z=0.56, upper=4, lower=2,
              tooth=0.13, fang=1.2, jaw=(0.94, 0.18), cheek=False, lip="gd", top="gd")
    for sd, s in SIDES:                                         # Leuchtgeweih, nach hinten geschwungen
        antler(d, f"ge{sd}", k.p((-0.1, s * 0.22, 0.58)), (-0.95, 0.45 * s, 0.5), 2.7, 0.25, "am", "am", side=s, twigs=2)
        k.blade(f"oh{sd}", (-0.2, s * 0.34, 0.36), (-0.95, s * 0.85, 0.2), 0.4, (0.4, 0, 1), 0.09, "bd")
    # Schleierflügel: Hauptmerkmal
    tips = [(-0.9, 7.2, 9.2), (-2.9, 7.1, 6.9), (-3.7, 5.3, 4.9), (-3.1, 2.9, 3.6)]
    W = (0.35, 3.3, 6.9)
    bat_wing(d, (0.75, 0.65, 3.35), (0.5, 1.9, 5.4), W, tips, (-1.3, 0.55, 3.0), bone=0.24, sag=0.2, inner_sag=0.22, membrane="gl",
             membrane2="bd", bone_role="g", finger_role="gd", claw="am", th=0.06)
    for sd, s in SIDES:                                         # wehende Schleier an den Fingerspitzen
        for i, t in enumerate(tips[1:]):
            v = norm(vsub(t, W))
            e = vadd(t, vadd(vmul(v, 1.5), (-0.7, 0, 0.1)))
            blade(d, f"sv{sd}{i}", mirror(vadd(t, vmul(v, -0.45)), s), mirror(e, s), 0.6, mirror((0.55, -0.35, 0.8), s), 0.07,
                  ("bd", "gl", "gd")[i], f"WingTip{sd}")
    # Drachenbeine: kräftig, deutlich gewinkelt, grosse Krallen
    for sd, s in SIDES:
        stump_leg(d, sd, s, (-1.3, 0.62, 2.35), (-0.75, 0.82, 1.35), (-1.45, 0.88, 0.17), 0.95, dark="gd", nail="b", foot=1.2, claw=0.36)
        stump_leg(d, sd, s, (0.9, 0.7, 2.45), (0.5, 0.92, 1.35), (1.05, 0.95, 0.16), 0.84, dark="gd", nail="b", foot=1.2, claw=0.36,
                  names=("FrontUpper", "FrontLower", "FrontFoot"), pre="v")
    # langer Schwanz mit Schleierflosse
    T = smooth([(-1.75, 0, 2.5), (-3.0, 0, 2.1), (-4.4, 0, 1.45), (-5.9, 0, 1.6), (-6.8, 0, 2.7)], 5)
    J = ["Tail1", "Tail2", "Tail3", "Tail4", "Tail5"]
    for i in range(5):
        d.joint(J[i], "Body" if i == 0 else J[i - 1], T[i])
    tube(d, "ta", T, [(1.0, 1.02), (0.82, 0.84), (0.64, 0.66), (0.48, 0.5), (0.34, 0.34)], "g", J)
    for i, (x, z, j) in enumerate(((0.35, 3.35, "Body"), (-0.45, 3.13, "Body"), (-1.25, 3.08, "Body"), (-2.25, 2.78, "Tail1"), (-3.3, 2.32, "Tail2"))):
        blade(d, f"za{i}", (x + 0.15, 0, z - 0.2), (x - 0.5, 0, z + 0.55), 0.6, (0, 1, 0), 0.16, "bd" if i % 2 else "gl", j)
    e = T[5]
    for i, (v, L, w, r) in enumerate((((-0.35, 0, 1), 2.8, 0.9, "gl"), ((-1, 0, 0.75), 3.1, 0.9, "bd"), ((-1, 0, 0.05), 2.7, 0.85, "gd"),
                                      ((-0.75, 0, -0.6), 1.5, 0.55, "gl"))):
        v = norm(v)
        m = vadd(e, vmul(v, L * 0.42))
        blade(d, f"sf{i}", m, vadd(e, vmul(v, -0.15)), w, (0, 1, 0), 0.13, r, "Tail5")
        blade(d, f"sg{i}", vadd(m, vmul(v, -0.01)), vadd(e, vmul(v, L)), w, (0, 1, 0), 0.13, r, "Tail5")
    d.box("tst", (0.46, 0.46, 0.46), e, "am", "Tail5", rot=rot(roll(45), pitch(35)))
    return finish(d, never=("ge", "wfi", "tst"))

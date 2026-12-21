"""Leviafrost – Eis-Insel, Mythic, Grösse 9. Riesige Seeschlange, die in Bögen durch das Eis bricht.

Erkennungsmerkmal: nur Hals, zwei Rückenbögen und die Schwanzflosse ragen aus einer Platte aus Eisschollen; drei
Zackenkämme laufen über den ganzen Körper, grüngelbe Tiefsee-Augen. Gelenke zusätzlich: Hump (vorderer Bogen), Neck,
Neck2, Neck3, Tail1 (hinterer Bogen), Tail2, Tail3 (Schwanzflosse). Eisschollen hängen am Körper.
"""
from dragons._bausteine import *

PAL = palette(
    (0.12, 0.46, 0.68),            # g   Tiefseeblau
    light=(0.80, 0.95, 1.0),       # gl  Eis
    dark=(0.08, 0.30, 0.54),       # gd  dunkles Blau
    darker=(0.06, 0.16, 0.34),     # gdd
    belly=(0.93, 0.97, 0.96),      # b   Bauch, Schnee
    belly_dark=(0.18, 0.80, 0.84), # bd  Türkis (Kämme)
    mouth=(0.80, 0.36, 0.62),
    eye=(0.82, 1.0, 0.32),         # am  Tiefsee-Leuchten
)


def coil(d, name, P, size, J, crest=1.0, spots=True):
    """Körperstück entlang P: runder Querschnitt, Bauchplatte, drei Kämme (Mitte gross, Seiten klein)."""
    n = len(P) - 1
    for i in range(n):
        a, b = P[i], P[i + 1]
        x = norm(vsub(b, a))
        y = (0, 1, 0)
        z = norm(cross(x, y))
        w = size[i]
        j = J[i]
        L = vlen(vsub(b, a))
        c = vlerp(a, b, 0.5)
        d.beam(f"{name}a{i}", a, b, w, w * 0.72, "g", j, up=z, extend=w * 0.3)
        d.beam(f"{name}b{i}", a, b, w * 0.72, w, "gd" if i % 2 else "g", j, up=z, extend=w * 0.3)
        o = vmul(z, -w * 0.5)
        d.beam(f"{name}u{i}", vadd(a, o), vadd(b, o), w * 0.56, 0.12, "b", j, up=z)
        p = vadd(c, vmul(z, w * 0.42))
        blade(d, f"{name}c{i}", p, vadd(p, vadd(vmul(z, 0.95 * crest), vmul(x, -0.45 * crest))), L * 0.85, y, 0.2, "bd", j)
        for sd, s in SIDES:
            v = norm(vadd(vmul(z, 0.62), (0, s * 0.78, 0)))
            p = vadd(c, vmul(v, w * 0.42))
            blade(d, f"{name}d{i}{sd}", p, vadd(p, vadd(vmul(v, 0.55 * crest), vmul(x, -0.35 * crest))), L * 0.6, cross(v, x), 0.14, "gl", j)
            if spots and i % 2 == 0:
                d.beam(f"{name}s{i}{sd}", vadd(vlerp(a, b, 0.3), (0, s * w * 0.5, 0)), vadd(vlerp(a, b, 0.7), (0, s * w * 0.5, 0)), 0.08, 0.2,
                       "am", j, up=z)


def build():
    d = Dino("Leviafrost", PAL, "Other", 1.0)
    d.joint("Body", "Root", (-0.6, 0, 0.3))
    # Eisschollen
    for i, (x, y, a, l, w, h, r) in enumerate((
            (1.0, 0.0, 8, 3.0, 3.3, 0.36, "gl"), (-1.7, 0.2, -10, 3.0, 2.9, 0.3, "b"), (-4.4, -0.1, 14, 2.9, 2.6, 0.34, "gl"),
            (-6.8, 0.2, -18, 2.2, 2.0, 0.28, "b"), (2.4, 1.2, 35, 1.5, 1.2, 0.26, "b"), (2.3, -1.3, -25, 1.6, 1.1, 0.3, "bd"),
            (-0.4, -1.7, 20, 1.6, 1.0, 0.24, "gl"), (-3.1, 1.6, 40, 1.5, 1.1, 0.26, "bd"), (-5.4, -1.4, -35, 1.3, 1.0, 0.24, "b"))):
        d.box(f"ei{i}", (l, w, h), (x, y, h / 2), r, rot=yaw(a))
    for i, (x, y, v, L, w) in enumerate(((1.9, 0.95, (0.5, 0.6, 1), 1.0, 0.5), (1.9, -0.95, (0.5, -0.7, 1), 1.2, 0.55),
                                         (0.0, 1.0, (-0.4, 0.8, 1), 0.9, 0.45), (-2.9, -0.95, (-0.2, -0.8, 1), 1.0, 0.5),
                                         (-5.2, 0.85, (0.3, 0.8, 1), 0.8, 0.42))):                      # aufgebrochene Eiszapfen
        crystal(d, f"za{i}", (x, y, 0.42), v, L, w, "gl" if i % 2 else "bd", "Body", tip_role="b")
    # Hals
    N = smooth([(0.5, 0, 0.55), (0.15, 0, 1.6), (0.45, 0, 3.0), (1.3, 0, 4.1), (2.3, 0, 4.7)], 6)
    J = ["Neck", "Neck", "Neck2", "Neck2", "Neck3", "Neck3"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2]), d.joint("Neck3", "Neck2", N[4])
    coil(d, "n", N, [1.5, 1.45, 1.35, 1.25, 1.15, 1.05], J)
    # vorderer Bogen
    B = [(-2.05 + 1.35 * math.cos(math.radians(a)), 0.15, 0.5 + 2.25 * math.sin(math.radians(a))) for a in (180, 140, 100, 62, 28, 0)]
    d.joint("Hump", "Body", (-2.05, 0.15, 0.3))
    coil(d, "h", B, [1.2, 1.35, 1.4, 1.4, 1.3], ["Hump"] * 5)
    # hinterer Bogen
    T = [(-4.95 + 1.05 * math.cos(math.radians(a)), -0.1, 0.45 + 1.6 * math.sin(math.radians(a))) for a in (180, 132, 88, 45, 0)]
    d.joint("Tail1", "Body", (-4.95, -0.1, 0.3))
    coil(d, "t", T, [0.92, 1.05, 1.1, 1.1], ["Tail1"] * 4, 0.75, False)
    # Schwanzflosse
    F = [(-6.75, 0.1, 0.4), (-7.1, 0.1, 1.2), (-7.2, 0.1, 2.2), (-7.0, 0.1, 3.0)]
    d.joint("Tail2", "Body", F[0]), d.joint("Tail3", "Tail2", F[2])
    tube(d, "f", F, [(0.8, 0.8), (0.62, 0.62), (0.46, 0.46)], "g", ["Tail2", "Tail2", "Tail3"], up=(1, 0, 0))
    e = F[3]
    for sd, s in SIDES:
        a, m, b = vadd(e, (0, 0, -0.35)), vadd(e, (-0.3, s * 1.4, 1.2)), vadd(e, (-0.6, s * 2.5, 0.85))
        tri(d, f"fl{sd}0", a, vadd(e, (-0.05, 0, 0.55)), m, 0.14, "bd", "Tail3")
        tri(d, f"fl{sd}1", a, m, b, 0.14, "gl", "Tail3")
    # Kopf: breites Raubmaul, Flossenkragen, Leuchtaugen
    k = dhead(d, (2.7, 0, 4.6), pitch(-8), 1.7, parent="Neck3", jaw_open=24, skull=(0.95, 0.95, 0.62), snout=(1.25, 0.7, 0.36),
              bridge=0.62, taper=0.72, nose="bump", brow=24, eye=1.2, upper=6, lower=4, tooth=0.18, fang=1.3, lip="bd", top="gd",
              jaw=(0.96, 0.22), cheek=False)
    for sd, s in SIDES:
        for i, (x, y, z, w) in enumerate(((-0.65, 0.95, 1.05, 0.42), (-0.95, 1.2, 0.55, 0.42), (-0.95, 1.0, 0.0, 0.36))):       # Kragen
            k.blade(f"kr{sd}{i}", (-0.12, s * 0.4, 0.5 - 0.17 * i), (x, s * y, z), w, (1, 0, 0.2), 0.1, "bd" if i % 2 == 0 else "gl")
        k.horn(f"ho{sd}", (-0.1, s * 0.26, 0.6), (-0.9, s * 0.25, 0.55), 1.0, 0.22, 2, 16, (0, -1, 0), "gl", "b")
        whisker(d, f"ba{sd}", [k.p(q) for q in ((1.55, s * 0.24, 0.05), (1.7, s * 0.55, -0.3), (1.45, s * 0.75, -0.75))], 0.12, "bd", tip_role="am")
    for i in range(3):
        k.blade(f"km{i}", (0.45 - 0.35 * i, 0, 0.62), (0.05 - 0.4 * i, 0, 1.1 + 0.1 * i), 0.34, (0, 1, 0), 0.12, "bd")
    return finish(d, never=("ei", "kr", "fl", "hho", "ba"))

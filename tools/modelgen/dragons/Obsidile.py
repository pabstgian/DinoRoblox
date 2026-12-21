"""Obsidile – Feuer-Insel, Epic, Grösse 6. Sehr langer, flacher Drache mit goldgerahmten Obsidianflügeln.

Erkennungsmerkmal: Bauch dicht am Boden, Beine seitlich abgespreizt, langer erhobener Hals, lange goldene Hörner, zwei
Reihen aufgestellter Goldschuppen und eine Goldklinge am Schwanz. Zähne stehen aussen am Maul.
Flügel aus drei Glasscheiben mit Goldrand, flach nach hinten oben gestellt. Gelenke: Neck2, Neck3, Wing/WingTip, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.17, 0.25, 0.27),            # g   Obsidian grünlich
    light=(1.0, 0.76, 0.22),       # gl  Goldglas
    dark=(0.11, 0.15, 0.17),       # gd
    darker=(0.36, 0.48, 0.50),     # gdd Glanz
    belly=(0.95, 0.86, 0.62),      # b
    belly_dark=(0.74, 0.50, 0.16), # bd  Altgold
    mouth=(0.94, 0.52, 0.36), mouth_dark=(0.50, 0.16, 0.10),
    teeth=(1.0, 0.98, 0.90),
    eye=(1.0, 0.82, 0.18),         # am  Gold
)


def build():
    d = Dino("Obsidile", PAL, "Sprawler", 1.08)
    d.joint("Body", "Root", (0, 0, 0.95))
    Q = [(-1.9, 0, 0.9), (-0.9, 0, 0.98), (0.2, 0, 1.0), (1.2, 0, 0.98), (1.9, 0, 0.95)]
    WH = [(1.35, 0.72), (1.7, 0.82), (1.75, 0.82), (1.4, 0.74)]
    tube(d, "bo", Q, WH, "g", ["Body", "Body", "Body", "Neck"])
    d.joint("Neck", "Body", Q[3])
    d.box("bu", (3.3, 1.35, 0.16), (-0.3, 0, 0.55), "b")
    for sd, s in SIDES:
        d.box(f"bs{sd}", (3.0, 0.1, 0.16), (-0.35, 0.86 * s, 0.82), "bd")
    T = [(-1.8, 0, 0.9), (-2.8, 0, 0.8), (-3.8, 0.15, 0.7), (-4.8, 0.5, 0.62), (-5.7, 1.05, 0.6), (-6.4, 1.8, 0.62)]
    for i in range(4):
        d.joint(f"Tail{i + 1}", "Body" if i == 0 else f"Tail{i}", T[i])
    tj = ["Tail1", "Tail2", "Tail3", "Tail4", "Tail4"]
    tube(d, "ta", T, [(1.1, 0.66), (0.85, 0.6), (0.62, 0.52), (0.42, 0.44), (0.26, 0.34)], "g", tj)
    # Kopf: lang und flach, Augen auf Höckern
    N = [(1.65, 0, 1.0), (2.3, 0, 1.75), (2.55, 0, 2.9)]
    d.joint("Neck2", "Neck", N[0]), d.joint("Neck3", "Neck2", N[1])
    tube(d, "ne", N, [(1.0, 0.8), (0.8, 0.68)], "g", ["Neck2", "Neck3"])
    tube(d, "nu", [vadd(p, (0.2, 0, -0.26)) for p in N], [(0.74, 0.16), (0.62, 0.16)], "b", ["Neck2", "Neck3"])
    for i in range(2):
        q = vadd(vlerp(N[i], N[i + 1], 0.5), (-0.22, 0, 0.2))
        blade(d, f"nz{i}", q, vadd(q, (-0.5, 0, 0.55)), 0.46, (0, 1, 0), 0.14, "am" if i else "gl", f"Neck{i + 2}")
    k = dhead(d, (2.7, 0, 2.75), pitch(-10), 1.3, parent="Neck3", jaw_open=17, skull=(0.85, 0.92, 0.48), snout=(1.12, 0.64, 0.3),
              bridge=0.95, taper=0.68, nose="bump", brow=None, eye=0.0001, upper=0, lower=0, cheek=False, top="gd", under="b",
              socket="gd")
    d.remove(lambda p: p.name.startswith(("hso", "hey", "hpu", "hsh")))
    xe = k.a["xe"]
    for sd, s in SIDES:
        k.box(f"eb{sd}", (0.48, 0.34, 0.34), (0.2, s * 0.32, 0.5), "g")
        k.box(f"ey{sd}", (0.3, 0.06, 0.2), (0.23, s * 0.495, 0.52), "am")
        k.box(f"pu{sd}", (0.07, 0.08, 0.2), (0.27, s * 0.5, 0.52), "k")
        k.box(f"bw{sd}", (0.6, 0.2, 0.09), (0.22, s * 0.42, 0.7), "gl", r=pitch(-12))
        k.horn(f"ho{sd}", (-0.2, s * 0.34, 0.5), (-0.9, s * 0.35, 0.42), 1.5, 0.23, 3, 16, (0, -1, 0), "bd", "b", 0.5)
        k.horn(f"hq{sd}", (-0.2, s * 0.44, 0.15), (-0.9, s * 0.6, 0.0), 0.6, 0.17, 1, role="bd", tip_role="b")
        k.box(f"li{sd}", (0.62, 0.05, 0.08), (0.8, s * 0.33, 0.06), "bd")
        # grosse Zähne aussen am Maul: oben nach unten, unten nach oben, versetzt
        for i in range(5):
            x = 0.62 + 0.24 * i
            y = 0.31 if x < 1.05 else 0.21
            L = (0.24, 0.34, 0.26, 0.24, 0.32, 0.4)[i]
            k.blade(f"zo{sd}{i}", (x, s * (y + 0.02), 0.07), (x + 0.02, s * (y + 0.09), 0.05 - L), 0.17, (0, 1, 0), 0.08, "w")
            if i in (1, 3):
                k.blade(f"zu{sd}{i}", (x + 0.12, s * (y - 0.02), -0.1), (x + 0.12, s * (y + 0.07), L * 0.9), 0.15, (0, 1, 0), 0.08, "w", jaw=True)
    k.box("gb", (0.2, 0.4, 0.1), (0.95, 0, 0.46), "gl")                                               # Goldband auf der Schnauze
    k.box("gc", (0.18, 0.56, 0.1), (1.38, 0, 0.29), "bd")
    k.blade("gd", (xe - 0.35, 0, 0.32), (xe - 0.2, 0, 0.72), 0.3, (0, 1, 0), 0.14, "gl")
    # zwei Reihen Glasschuppen, zum Schwanz eine
    for i in range(5):
        x = 1.3 - 0.72 * i
        h = (0.55, 0.72, 0.82, 0.78, 0.62)[i]
        for sd, s in SIDES:
            a = (x, 0.36 * s, 1.34)
            blade(d, f"sc{sd}{i}", a, vadd(a, (-0.38, 0.24 * s, h)), 0.6, (0, 1, 0), 0.13, "gl" if i % 2 else "am",
                  "Neck" if i == 0 else "Body")
        d.box(f"sp{i}", (0.52, 0.5, 0.12), (x + 0.05, 0, 1.41 if i < 4 else 1.33), "gdd", "Neck" if i == 0 else "Body")
    for i in range(5):
        a, b = T[i], T[i + 1]
        x = norm(vsub(b, a))
        y = norm(cross((0, 0, 1), x))
        for q in range(1):
            p = vadd(vlerp(a, b, 0.45), (0, 0, 0.27 - 0.03 * i))
            blade(d, f"st{i}{q}", p, vadd(p, vadd(vmul(x, -0.3), (0, 0, 0.72 - 0.05 * i))), 0.62, y, 0.12,
                  "gl" if i % 2 else "am", tj[i])
    v = norm(vsub(T[5], T[4]))                                                  # Goldklinge am Schwanz
    w = norm(cross((0, 0, 1), v))
    for i, (a, L) in enumerate(((0, 1.7), (0.7, 0.95), (-0.7, 0.95))):
        blade(d, f"tk{i}", vadd(T[5], vmul(v, -0.08)), vadd(T[5], vmul(norm(vadd(v, vmul(w, a))), L)), 0.55, (0, 0, 1), 0.16, "am" if i == 0 else "gl", "Tail4")
    # Obsidianflügel: drei Glasscheiben mit Goldrand, flach nach hinten oben
    for sd, s in SIDES:
        A, E, W, R0 = (mirror(p, s) for p in ((0.95, 0.72, 1.3), (0.75, 1.65, 2.2), (0.2, 2.5, 2.95), (-1.2, 0.75, 1.25)))
        t = [mirror(p, s) for p in ((-2.3, 5.0, 4.1), (-3.0, 3.5, 3.0), (-2.7, 2.0, 2.05))]
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", A), d.joint(jt, jw, W)
        d.beam(f"wu{sd}", A, E, 0.32, 0.34, "g", jw, extend=0.2)
        d.beam(f"wv{sd}", E, W, 0.26, 0.28, "g", jw, extend=0.2)
        d.box(f"wk{sd}", (0.36, 0.36, 0.36), W, "bd", jt)
        for i in range(3):                                       # Finger = goldene Rippen
            d.beam(f"wf{sd}{i}", W, t[i], 0.13, 0.13, "gl", jt)
        for i in range(2):                                       # Scheiben und leuchtender Rand
            tri(d, f"wm{sd}{i}", W, t[i], t[i + 1], 0.07, "gdd" if i == 0 else "gd", jt)
            d.beam(f"wr{sd}{i}", t[i], t[i + 1], 0.12, 0.12, "am", jt, extend=0.08)
        tri(d, f"wn{sd}", W, t[2], E, 0.07, "gdd", jw)
        tri(d, f"wo{sd}", E, t[2], R0, 0.07, "gdd", jw)
        tri(d, f"wp{sd}", E, R0, A, 0.07, "gd", jw)
        d.beam(f"wq{sd}", t[2], R0, 0.12, 0.12, "am", jw, extend=0.08)
    # Beine seitlich abgespreizt
    for sd, s in SIDES:
        stump_leg(d, sd, s, (-1.35, 0.7, 0.95), (-1.2, 1.5, 0.95), (-1.5, 1.8, 0.13), 0.55, nail="gl", toes=2, claw=0.34, foot=1.15)
        stump_leg(d, sd, s, (1.0, 0.7, 0.95), (0.95, 1.5, 0.95), (1.2, 1.8, 0.13), 0.52,
                  names=("FrontUpper", "FrontLower", "FrontFoot"), pre="v", nail="gl", toes=2, claw=0.34, foot=1.15)
    return finish(d, never=("wm", "wn", "wo", "wp", "wr", "wq", "wf", "sc", "ne"))

"""Abyssling – Eis-Insel (Tiefsee), Rare, Grösse 4. Schwebender Tiefseedrache mit Leuchtangel.

Erkennungsmerkmal: die leuchtende Angel vor der Schnauze. Aal-schlanker Leib in S-Form, aufgerichteter Hals, zwei kräftige Hörner,
grosse gespreizte Flossenflügel mit Strahlen, kleine Vorderklauen, Nadelzähne.
Gelenke: Lure, Lure2, FlipperFront/WingTip L/R, FrontUpper L/R, Neck, Neck2, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.20, 0.32, 0.74),            # g   Tiefsee-Blau
    light=(0.36, 0.64, 0.98),      # gl  Flossenhaut
    dark=(0.13, 0.18, 0.50),       # gd  Nachtblau
    darker=(0.06, 0.07, 0.26),     # gdd
    belly=(0.56, 0.58, 0.95),      # b   Bauch blaulila
    belly_dark=(0.24, 0.46, 0.90), # bd  Flossenstrahl
    mouth=(0.86, 0.26, 0.52),
    mouth_dark=(0.42, 0.10, 0.34),
    eye=(0.78, 1.0, 0.35),         # am  Leuchtgelb-Grün
)


def build():
    d = Dino("Abyssling", PAL, "MarineReptile", 0.55)
    P = smooth([(-6.2, 0, 3.7), (-5.2, 0, 2.3), (-3.7, 0, 1.4), (-2.1, 0, 1.6), (-0.6, 0, 2.3), (0.7, 0, 2.8), (1.5, 0, 3.6), (1.75, 0, 4.5), (2.35, 0, 5.1)], 11)
    W = [0.32, 0.47, 0.62, 0.8, 1.0, 1.24, 1.4, 1.28, 1.0, 0.86, 0.78]
    S = serpent(d, P, lambda u: (W[min(10, int(u * 11))] * 0.88, W[min(10, int(u * 11))]), body=(0.44, 0.74), tails=3, necks=2,
                ring=None, fin="gl", fin_h=0.75, fin_every=2, belly="b")
    for i in (1, 3, 5, 8):                              # Leuchtpunkte
        q = S[i]
        for sd, s in SIDES:
            gem(d, f"lp{i}{sd}", q["at"](0, s * q["w"] * 0.52, 0.02), q["x"], q["y"], 0.2 + 0.014 * i, 0.08, "am", q["j"])
    t, v = P[0], norm(vsub(P[0], P[1]))                        # Schwanzfächer
    for i, a in enumerate((-50, 0, 50)):
        w = rotate_about(v, (0, 1, 0), a)
        blade(d, f"sf{i}", vadd(t, vmul(v, -0.15)), vadd(t, vmul(w, 1.7 if i == 1 else 1.35)), 0.6, (0, 1, 0), 0.12, "gl" if i != 1 else "bd", "Tail3")
    k = dhead(d, (2.45, 0, 4.85), pitch(-6), 1.4, parent=S[-1]["j"], jaw_open=22, skull=(0.95, 0.9, 0.68), snout=(1.0, 0.6, 0.34),
              bridge=0.75, taper=0.8, nose="flat", brow=20, eye=1.15, eye_z=0.56, upper=0, lower=0, fang=0, jaw=(0.98, 0.2), cheek=False)
    Lj = k.a["chin"][0]
    for sd, s in SIDES:
        for i, (x, y, l) in enumerate(((0.75, 0.27, 0.28), (1.05, 0.26, 0.4), (1.42, 0.2, 0.34))):
            k.fang(f"zo{sd}{i}", x, s * y, 0.02, l, 0.1, lod=LOD_CORE)
        for i, (x, y, l) in enumerate(((0.9, 0.25, 0.3), (1.22, 0.25, 0.38), (Lj - 0.06, 0.2, 0.46))):
            k.fang(f"zu{sd}{i}", x, s * y, -0.03, l, 0.1, down=False, jaw=True, lod=LOD_CORE)
        k.horn(f"ho{sd}", (-0.15, s * 0.32, 0.56), (-0.85, s * 0.42, 0.5), 1.75, 0.3, 3, 15, (0, -1, 0), "bd", "gl")
    # Leuchtangel
    A = smooth([k.p((0.32, 0, 0.66)), k.p((0.35, 0, 1.4)), k.p((1.05, 0, 1.75)), k.p((1.85, 0, 1.45)), k.p((2.1, 0, 0.95))], 6)
    d.joint("Lure", "Head", A[0]), d.joint("Lure2", "Lure", A[4])
    for i in range(6):
        w = 0.23 - 0.022 * i
        d.beam(f"an{i}", A[i], A[i + 1], w, w, "bd", "Lure" if i < 4 else "Lure2", extend=0.08)
    c = vadd(A[-1], (0.02, 0, -0.22))
    d.box("li", (0.48, 0.48, 0.48), c, "am", "Lure2")
    d.box("li2", (0.48, 0.48, 0.48), c, "am", "Lure2", rot=mmul(yaw(45), roll(45)))
    d.box("lh", (0.32, 0.32, 0.15), vadd(c, (0, 0, 0.3)), "gdd", "Lure2")
    # grosse Flossenflügel, hoch gespreizt
    H = (-0.1, 2.5, 4.7)
    tips = [(0.4, 5.7, 7.5), (-1.6, 6.4, 5.5), (-3.1, 4.4, 3.2)]
    bat_wing(d, (0.6, 0.55, 3.15), (0.2, 1.5, 4.0), H, tips, (-1.4, 0.5, 2.3), bone=0.22, th=0.08, sag=0.2, inner_sag=0.2, membrane="gl",
             bone_role="g", finger_role="gd", claw="b", names=("FlipperFront", "WingTip"))
    for sd, s in SIDES:
        # kleine Vorderklauen
        a, e, f = mirror((0.75, 0.5, 2.45), s), mirror((0.45, 0.8, 1.75), s), mirror((1.05, 0.8, 1.4), s)
        ju = f"FrontUpper{sd}"
        d.joint(ju, "Body", a)
        d.beam(f"ka{sd}", a, e, 0.42, 0.5, "g", ju, extend=0.2)
        d.beam(f"kb{sd}", e, f, 0.3, 0.32, "gd", ju, extend=0.2)
        for i in range(3):
            d.spike(f"kc{sd}{i}", 0.15, 0.42, vadd(f, (0.02, (i - 1) * 0.11, 0)), (1, (i - 1) * 0.4, -0.5), "b", ju)
        a = mirror((-2.4, 0.3, 1.45), s)                       # Bauchflossen
        d.joint(f"FlipperBack{sd}", "Tail1", a)
        blade(d, f"bf{sd}", a, vadd(a, (-1.2, 1.1 * s, -0.35)), 0.7, norm((0.4, 0, 1)), 0.1, "gl", f"FlipperBack{sd}")
    return finish(d, never=("hz", "an", "ka", "kb"))

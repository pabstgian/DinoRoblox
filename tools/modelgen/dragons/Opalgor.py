"""Opalgor – Kristall-Insel, Legendary, Grösse 7. Mächtiger Panzerdrache auf vier Beinen mit grossen Opalschwingen.

Erkennungsmerkmal: zwei Reihen perlweisser Panzerplatten laufen vom Nacken bis zur Schwanzkeule, dazwischen glühen Feueropale.
Tiefe Brust, hoher S-Hals, fünffingrige Schwingen mit Opalen in der Flughaut, Schwanzkeule aus einem Opal in Panzerklauen.
Gelenke zusätzlich: Wing/WingTip (L/R), Neck2, Neck3, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.68, 0.19, 0.33),            # g   Weinrot
    light=(0.95, 0.47, 0.50),      # gl  Koralle (Flughaut)
    dark=(0.46, 0.12, 0.29),       # gd  dunkles Weinrot
    darker=(0.25, 0.08, 0.21),     # gdd
    belly=(0.99, 0.94, 0.90),      # b   Panzer, Perlweiss
    belly_dark=(0.30, 0.95, 0.80), # bd  Opal mint (leuchtet)
    mouth=(0.98, 0.52, 0.42),
    eye=(1.0, 0.66, 0.16),         # am  Feueropal
)


def prof(*st):
    """Körperdicke: Stützstellen (u, Breite, Höhe), dazwischen linear."""
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def build():
    d = Dino("Opalgor", PAL, "Armored", 0.7)
    P = smooth([(-7.0, 0, 2.1), (-5.6, 0, 1.35), (-3.9, 0, 1.75), (-2.2, 0, 2.75), (-0.9, 0, 2.8), (0.5, 0, 3.0), (1.65, 0, 3.6), (2.2, 0, 4.55),
                (2.35, 0, 5.4), (3.05, 0, 6.0)], 14)
    S = serpent(d, P, prof((0, 0.42, 0.42), (0.16, 0.62, 0.62), (0.3, 0.95, 0.95), (0.42, 1.5, 1.5), (0.5, 1.4, 1.35), (0.62, 2.0, 1.95),
                           (0.74, 1.3, 1.35), (0.88, 0.98, 0.98), (1, 0.86, 0.86)),
                body=(0.36, 0.72), tails=4, necks=3, belly="b", ring=None, fin=None)
    # Panzer: je Körperstück zwei schräge Platten, dazwischen Opale
    for i, q in enumerate(S):
        w, h, L, at = q["w"], q["h"], q["L"], q["at"]
        if i < 1:
            continue
        if i % 2 or w > 1.2:
            gem(d, f"op{i}", at(0, 0, h * 0.5 + 0.1), q["x"], q["z"], min(0.62, w * 0.46), 0.3, "bd" if i % 4 == 2 else "am", q["j"])
        for sd, s in SIDES:
            R0 = mmul(cols(q["x"], q["y"], q["z"]), mmul(roll(-36 * s), pitch(19)))
            d.add(f"pl{i}{sd}", "box", (L * 1.04, w * 0.52, 0.2), at(0, s * w * 0.35, h * 0.44 + 0.03), R0, "b", q["j"])
    # grosse Schwingen, fünf Finger
    W = (1.0, 3.5, 5.9)                                                 # weit ausgebreitet, Vorderkante hoch, Hinterkante tief
    tips = [(0.3, 7.0, 7.5), (-1.7, 7.4, 6.1), (-3.2, 6.6, 4.8), (-3.8, 5.0, 3.9), (-3.2, 3.0, 3.4)]
    bat_wing(d, (0.75, 0.75, 3.6), (0.35, 2.0, 5.0), W, tips, (-1.5, 0.6, 3.3), bone=0.26, sag=0.2, inner_sag=0.2, membrane="gl",
             bone_role="g", finger_role="gd", claw="b", th=0.07)
    for sd, s in SIDES:
        for i in range(4):                                              # Opale in der Flughaut
            a, b = tips[i], tips[i + 1]
            c = vlerp(W, vlerp(a, b, 0.5), 0.5)
            gem(d, f"wo{sd}{i}", mirror(c, s), mirror(vsub(c, W), s), mirror(cross(vsub(a, W), vsub(b, W)), s), 0.62 - 0.06 * i, 0.2,
                "am" if i % 2 == 0 else "bd", f"WingTip{sd}")
        a, b = mirror((0.75, 0.75, 3.6), s), mirror((0.35, 2.0, 5.0), s)     # Panzer auf dem Flügelarm
        d.beam(f"wq{sd}", vadd(vlerp(a, b, 0.2), (0.12, 0, 0.12)), vadd(vlerp(a, b, 0.9), (0.12, 0, 0.12)), 0.48, 0.3, "b", f"Wing{sd}")
    # Schwanzkeule: grosser Opal in Panzerklauen
    v, j = norm(vsub(P[0], P[1])), S[0]["j"]
    c = vadd(P[0], vmul(v, 0.45))
    d.add("kc", "box", (0.92, 0.78, 0.78), c, rot(rot_x_to_dir(v), roll(45)), "am", j)
    for i in range(4):
        a = math.radians(90 * i + 45)
        o = vadd(vmul((0, 1, 0), math.cos(a)), vmul(cross(v, (0, 1, 0)), math.sin(a)))
        p = vadd(P[0], vmul(o, 0.4))
        blade(d, f"kt{i}", vadd(p, vmul(v, -0.25)), vadd(p, vadd(vmul(v, 1.3), vmul(o, 0.3))), 0.62, o, 0.2, "b", j)
    # Kopf: breit, gepanzert, Hörner nach hinten
    k = dhead(d, (3.2, 0, 5.75), pitch(-10), 1.45, parent=S[-1]["j"], jaw_open=15, skull=(0.95, 0.96, 0.7), snout=(1.05, 0.62, 0.38), bridge=0.62,
              taper=0.8, nose="bump", brow=22, eye=1.05, upper=4, lower=2, fang=1.5, jaw=(0.94, 0.22), top="gd", lip="gd", under="gl")
    k.box("he", (0.62, 0.5, 0.14), (0.02, 0, 0.74), "b", r=pitch(-3))
    k.box("ho", (0.26, 0.26, 0.14), (0.05, 0, 0.82), "am", r=yaw(45))
    for sd, s in SIDES:
        k.horn(f"hb{sd}", (-0.15, s * 0.32, 0.6), (-0.9, s * 0.42, 0.75), 1.9, 0.3, 4, -20, (0, 1, 0), "b", "gdd")
        k.horn(f"hc{sd}", (-0.2, s * 0.44, 0.28), (-1, s * 0.5, 0.1), 0.85, 0.2, 2, 12, (0, 1, 0), "b", "gdd")
    # Beine im Schritt: rechts vorne und links hinten stehen weiter vorne
    for sd, s in SIDES:
        x, u = -1.7 + 0.2 * s, 1.15 - 0.25 * s
        drake_leg(d, sd, s, (-1.6, 0.78, 2.7), (x + 0.1, 0.92, 1.5), (x, 0.98, 0.16), 1.06, toes=2, claw=0.32, nail="b", foot=1.1, scale="b")
        drake_leg(d, sd, s, (0.85, 0.85, 2.75), (0.5 * (u + 0.85), 1.0, 1.55), (u, 1.05, 0.16), 1.0, ("FrontUpper", "FrontLower", "FrontFoot"), pre="v", toes=2, claw=0.32,
                  nail="b", foot=1.1, front=True, bend=1.35, scale="b")
    return finish(d, neon=("am", "bd"), never=("wu", "wf", "wk", "wm", "sb", "pl", "hhb", "hsk", "hsn"))

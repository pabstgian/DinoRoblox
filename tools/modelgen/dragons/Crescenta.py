"""Crescenta – Kristall-Insel, Rare, Grösse 4. Der ganze Körper ist eine aufrecht schwebende Mondsichel.

Fliegender Drache; Erkennungsmerkmal: Sichelform in Rosenrot mit durchgehender Silberschneide am Rücken, Kopf an der oberen, Schwanzspitze
an der unteren Sichelspitze. Zwei geschwungene Flügel, kleine Klauenarme.
"""
from dragons._bausteine import *

PAL = palette(
    (0.94, 0.40, 0.60),            # g   Rosenrot
    light=(1.0, 0.70, 0.78),       # gl  Rosa hell
    dark=(0.74, 0.20, 0.46),       # gd  Himbeer
    darker=(0.38, 0.10, 0.32),     # gdd
    belly=(1.0, 0.94, 0.86),       # b   Mondcreme
    belly_dark=(0.66, 0.70, 0.82), # bd  Silber Schatten
    mouth=(1.0, 0.56, 0.52),
    teeth=(0.90, 0.93, 1.0),       # w   Silberschneide
    eye=(0.45, 1.0, 0.92),
)

C, RAD = (0.0, 0.0, 3.0), 1.95


def arc(a, r=RAD):
    a = math.radians(a)
    return (C[0] + r * math.cos(a), 0, C[2] + r * math.sin(a))


def at(q, dx, dy, dz):
    """Punkt am Körperstück q (serpent): dx vorwärts, dy links, dz zum Rücken."""
    return vadd(q["c"], vadd(vmul(q["x"], dx), vadd(vmul(q["y"], dy), vmul(q["z"], dz))))


def build():
    d = Dino("Crescenta", PAL, "Pterosaur", 0.8)
    n = 13
    pts = [arc(318 - 258 * i / n) for i in range(n + 1)]
    S = serpent(d, pts, lambda u: (0.26 + 0.86 * math.sin(math.pi * min(1, u * 0.93)) ** 0.9,
                                   0.22 + 1.18 * math.sin(math.pi * min(1, u * 0.93)) ** 1.1),
                body=(0.42, 0.72), tails=3, necks=2, up=(0, 0, -1), fin=None, ring=None, loop=True, extend=0.34)
    # Silberschneide: Grat (dunkler) und Klinge, laufen an beiden Enden als Spitze aus
    for i, q in enumerate(S):
        h, L = q["h"], q["L"]
        e = 0.5 + h * 0.18
        plate(d, f"gr{i}", at(q, -L * e, 0, h * 0.5), at(q, L * e, 0, h * 0.5), 0.3, q["w"] * 0.42, q["y"], "bd", q["j"])
        plate(d, f"kl{i}", at(q, -L * e * 1.12, 0, h * 0.5 + 0.28), at(q, L * e * 1.12, 0, h * 0.5 + 0.28), 0.42, 0.13,
              q["y"], "w", q["j"])
        if i in (3, 5, 7):
            for sd, s in SIDES:
                gem(d, f"ge{i}{sd}", at(q, 0, s * q["w"] * 0.5, 0), q["x"], q["y"], h * 0.52, 0.1, "gl", q["j"])
    q = S[0]
    blade(d, "sp", at(q, -0.1, 0, 0.2), arc(352, RAD + 0.35), 0.62, (0, 1, 0), 0.13, "w", q["j"])
    k = dhead(d, vadd(pts[-1], (0.12, 0, -0.18)), pitch(-14), 1.12, parent=S[-1]["j"], jaw_open=18, skull=(0.95, 0.9, 0.7),
              snout=(0.9, 0.56, 0.32), bridge=0.62, brow=12, eye=1.3, round_eye=True, upper=3, lower=2, fang=1.1,
              nose="flat", lip="b", cheek=False)
    # die Schneide endet als grosse Sichel-Klinge über dem Kopf
    H = [k.p((-0.62, 0, 0.55)), k.p((-0.2, 0, 1.12)), k.p((0.4, 0, 1.42)), k.p((1.35, 0, 1.4))]
    plate(d, "ka", H[0], H[1], 0.62 * 1.12, 0.14, (0, 1, 0), "w", "Head")
    plate(d, "kb", vlerp(H[0], H[1], 0.8), H[2], 0.52 * 1.12, 0.14, (0, 1, 0), "w", "Head")
    blade(d, "kc", vlerp(H[1], H[2], 0.85), H[3], 0.5, (0, 1, 0), 0.13, "w", "Head")
    plate(d, "kd", k.p((-0.4, 0, 0.55)), k.p((0.05, 0, 0.98)), 0.3, 0.3, (0, 1, 0), "bd", "Head")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.22, s * 0.34, 0.6), (-0.8, s * 0.62, 0.25), 0.75, 0.2, 2, 14, (0, -1, 0), "bd", "w")
        # kleine Klauenarme an der Brust
        q = S[10]
        a = at(q, 0, s * q["w"] * 0.42, -0.2)
        b, e = vadd(a, (0.1, 0.28 * s, -0.5)), vadd(a, (0.55, 0.3 * s, -0.62))
        j = d.joint(f"ArmUpper{sd}", q["j"], a)
        d.beam(f"ar{sd}", a, b, 0.24, 0.24, "g", j, extend=0.1)
        d.beam(f"as{sd}", b, e, 0.2, 0.2, "gd", j, extend=0.08)
        for i in (-1, 1):
            d.spike(f"ak{sd}{i + 1}", 0.12, 0.34, vadd(e, (0, 0.07 * i, 0)), (1, 0.3 * i, -0.4), "w", j)
    # Sichelflügel: weit nach hinten geschwungen
    bat_wing(d, (-1.45, 0.4, 4.0), (-1.8, 1.5, 5.2), (-1.45, 2.5, 5.9), [(-2.9, 4.2, 6.1), (-3.5, 2.9, 4.6)], (-2.1, 0.35, 3.0),
             bone=0.17, sag=0.3, membrane="gl", bone_role="gd", finger_role="gd", parent=S[8]["j"])
    return finish(d, never=("kl", "gr", "sp", "k"))

"""Glacierion – Eis-Insel, Mythic, Grösse 9. Gletscher-Koloss auf vier mächtigen Säbelbeinen.

Erkennungsmerkmal: der massige Leib ist ein Gletscher (Schneedecke, Eistürme, schwere Flankenplatten, glühende Spalten),
dicke Schenkel, Unterschenkel als Eissäbel mit grossen Klauen, Säbelzähne, zerrissene Flughaut-Flügel.
Gelenke: LegUpper/LegLower/Foot, FrontUpper/FrontLower/FrontFoot, Wing/WingTip, Neck..Neck3, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.20, 0.47, 0.88),            # g   Gletscherblau
    light=(0.60, 0.88, 1.0),       # gl  Klareis
    dark=(0.11, 0.29, 0.66),       # gd  Tiefeis
    darker=(0.05, 0.13, 0.36),     # gdd
    belly=(0.98, 0.99, 1.0),       # b   Schnee
    belly_dark=(0.76, 0.86, 0.98), # bd  Säbel
    mouth=(0.86, 0.34, 0.60),
    eye=(0.35, 1.0, 0.86),         # am  Spaltenlicht
)


def at(q, x, y, z):
    return vadd(q["c"], vadd(vmul(q["x"], x), vadd(vmul(q["y"], y), vmul(q["z"], z))))


def build():
    d = Dino("Glacierion", PAL, "Sprawler", 0.75)
    P = smooth([(-7.0, 0, 1.6), (-5.7, 0, 1.5), (-4.1, 0, 2.3), (-2.2, 0, 3.15), (-0.2, 0, 3.25), (1.7, 0, 3.45), (3.0, 0, 4.3), (3.95, 0, 5.2)], 14)
    W = [0.34, 0.55, 0.8, 1.3, 1.9, 2.4, 2.6, 2.6, 2.7, 2.65, 2.1, 1.55, 1.2, 1.05]
    S = serpent(d, P, lambda u: (W[min(13, int(u * 14))], W[min(13, int(u * 14))] * 0.82), body=(0.34, 0.74), tails=4, necks=3,
                ring=None, fin=None, belly="gdd")
    for i, q in enumerate(S):
        R = cols(q["x"], q["y"], q["z"])
        if 2 <= i <= 12:                                       # Schneedecke, abwechselnd breit
            d.add(f"sn{i}", "box", (q["L"] * 1.08, q["w"] * (1.12 if i % 2 else 0.95), 0.24), at(q, 0, 0, q["h"] / 2 + 0.04), R, "b", q["j"])
        if 3 <= i <= 11:                                       # Eistürme
            y = 0.22 * q["w"] * (1 if i % 2 else -1)
            L = (0.7, 0.9, 1.15, 1.45, 1.2, 1.5, 1.2, 0.95, 0.8)[i - 3]
            crystal(d, f"et{i}", at(q, 0, y, q["h"] / 2), vadd(q["z"], (-0.45, 0.12 * (1 if y > 0 else -1), 0)), L, 0.46 if L > 1 else 0.36,
                    "gl", q["j"], tip_role="b", spin=45 + 13 * i)
        if i in (4, 10):                                 # glühende Spalten rundum
            d.add(f"sp{i}", "box", (0.12, q["w"] * 1.03, q["h"] * 0.72), at(q, q["L"] * 0.45, 0, -q["h"] * 0.08), mmul(R, pitch(14)), "am", q["j"])
        elif i in (1, 2, 3, 11, 12):                                     # dunkle Schichten
            d.add(f"sc{i}", "box", (q["L"] * 0.95, q["w"] * 1.05, q["h"] * 0.2), at(q, 0, 0, -q["h"] * 0.2), R, "gd", q["j"])
    for i in (12, 13):
        q = S[i]
        blade(d, f"nz{i}", at(q, 0.1, 0, q["h"] * 0.45), at(q, -0.45, 0, q["h"] * 0.5 + 0.7), 0.6, q["y"], 0.18, "gl", q["j"])
    t = P[0]                                                   # Schwanz: Doppelsäbel
    blade(d, "te", vadd(t, (0.15, 0, 0)), vadd(t, (-1.3, 0, 1.2)), 0.6, (0, 1, 0), 0.18, "bd", "Tail4")
    blade(d, "tf", vadd(t, (0.15, 0, 0)), vadd(t, (-1.2, 0, -0.35)), 0.45, (0, 1, 0), 0.18, "gl", "Tail4")

    k = dhead(d, (4.1, 0, 4.9), pitch(-8), 1.65, parent=S[-1]["j"], jaw_open=20, skull=(0.95, 0.92, 0.7), snout=(1.0, 0.64, 0.4),
              bridge=0.7, taper=0.84, nose="bump", brow=20, eye=1.0, upper=2, lower=2, fang=0, tooth=0.13, top="b", lip="gl")
    xe = k.a["xe"]
    for sd, s in SIDES:
        k.blade(f"sz{sd}", (xe - 0.2, s * 0.27, 0.12), (xe - 0.32, s * 0.33, -1.05), 0.24, (0, 1, 0), 0.13, "w")      # Säbelzähne
        for n, (y, z, v, L) in enumerate(((0.26, 0.64, (-0.7, 0.18, 0.75), 1.25), (0.42, 0.45, (-0.85, 0.55, 0.25), 0.9))):
            crystal(d, f"ho{sd}{n}", k.p((-0.1, s * y, z)), k.dir(mirror(v, s)), L * 1.5, 0.34 - 0.07 * n, "gl", "Head", tip_role="b", cut=0.5)
    # Gletscherplatten an den Flanken: überlappen wie Schuppen, unten schräg gebrochen
    for n, (i, L, h) in enumerate(((5, 1.3, 1.2), (6, 1.4, 1.5), (7, 1.4, 1.4), (8, 1.4, 1.55))):
        q = S[i]
        for sd, s in SIDES:
            o = at(q, 0, s * (q["w"] * 0.5 + 0.06), q["h"] * 0.42)
            v = norm((-0.22, 0.2 * s, -1))
            nr = (0, s, 0.2)
            m = vadd(o, vmul(v, h * 0.6))
            plate(d, f"gp{n}{sd}", o, m, L, 0.24, nr, "gl" if n % 2 else "bd", q["j"])
            blade(d, f"gq{n}{sd}", vlerp(m, o, 0.04), vadd(o, vadd(vmul(v, h * 1.15), (-0.25, 0, 0))), L, nr, 0.24, "gl" if n % 2 else "bd", q["j"])
    # vier mächtige Säbelbeine: dicker Schenkel, Säbelklinge als Unterschenkel, grosse Klauen
    for n, (i, names, H, K, F) in enumerate(((5, ("LegUpper", "LegLower", "Foot"), (-2.35, 1.15, 2.95), (-1.75, 1.95, 1.85), (-2.45, 2.0, 0.3)),
                                             (9, ("FrontUpper", "FrontLower", "FrontFoot"), (1.55, 1.2, 3.05), (1.15, 2.05, 1.85), (1.75, 2.1, 0.3)))):
        for sd, s in SIDES:
            h, k_, f = mirror(H, s), mirror(K, s), mirror(F, s)
            ju, jl, jf = (x + sd for x in names)
            d.joint(ju, S[i]["j"], h), d.joint(jl, ju, k_), d.joint(jf, jl, f)
            p = f"b{n}"
            d.beam(f"{p}a{sd}", vadd(h, (0, 0, 0.25)), k_, 1.25, 1.45, "g", ju, up=(1, 0, 0), extend=0.35)
            d.beam(f"{p}c{sd}", k_, f, 0.8, 0.85, "g", jl, up=(1, 0, 0), extend=0.3)
            crystal(d, f"{p}k{sd}", vadd(k_, (0.2 if n else 0.3, 0.2 * s, -0.1)), (0.35, 0.45 * s, 1), 1.0, 0.55, "gl", jl, tip_role="b")
            # grosser Säbel: wächst aus dem Knie und schwingt nach hinten unten
            e0, e1, e2 = (vadd(k_, v) for v in ((0.25, 0.55 * s, 0.3), (-1.0, 0.68 * s, 0.0), (-2.3, 0.62 * s, -1.25)))
            nr = (0.1, s, 0)
            plate(d, f"{p}s{sd}", e0, e1, 0.78, 0.26, nr, "bd", jl)
            blade(d, f"{p}t{sd}", vlerp(e1, e0, 0.08), e2, 0.78, nr, 0.26, "b", jl)
            d.box(f"{p}f{sd}", (1.35, 1.25, 0.5), vadd(f, (0.25, 0, -0.02)), "gd", jf)
            for c in range(3):
                y = (c - 1) * 0.42
                blade(d, f"{p}z{sd}{c}", vadd(f, (0.8, y, 0.08)), vadd(f, (1.75 - 0.12 * abs(c - 1), y * 1.25, -0.24)), 0.42, (0, 1, 0.0), 0.3, "b", jf)
    # zerrissene Flügel, steil hochgestellt
    q = S[9]
    H = at(q, 0.1, 0, q["h"] * 0.4)
    bat_wing(d, (H[0], 0.6, H[2]), (H[0] - 0.7, 1.7, H[2] + 1.75), (H[0] - 0.2, 2.6, H[2] + 3.1),
             [(H[0] - 1.6, 5.2, H[2] + 4.4), (H[0] - 3.2, 4.4, H[2] + 2.5), (H[0] - 3.4, 2.7, H[2] + 1.2)],
             (H[0] - 1.6, 0.6, H[2] + 0.1), bone=0.27, th=0.09, sag=0.42, membrane="gl", bone_role="gd", finger_role="gd", claw="b", inner_sag=0.4)
    return finish(d, never=("b", "et", "te", "ta", "sb", "hsz"))

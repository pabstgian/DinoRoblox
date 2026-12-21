"""Ouroborox – Tempel-Insel, Mythic, Grösse 7. Golddrache, der sich als Ring in den eigenen Schwanz beisst.

Erkennungsmerkmal: stehender Ring aus dickem Schuppenleib mit rubinroten Zacken aussen (Rad), mächtiger gehörnter Kopf oben,
der den Schwanz packt, vier Krallenbeine. In der Mitte schwebt ein Kranz aus Goldschuppen um einen Rubin (dreht sich).
Gelenke: Tail1..4, Neck, Neck2, Scales (Goldschuppen-Kranz, schwebt), Core (Rubin, schwebt).
"""
from dragons._bausteine import *

PAL = palette(
    (0.98, 0.72, 0.20),            # g   Gold
    light=(1.0, 0.88, 0.48),       # gl  Hellgold (Schuppen)
    dark=(0.76, 0.45, 0.13),       # gd  Bronze
    darker=(0.32, 0.17, 0.14),     # gdd dunkle Bronze
    belly=(1.0, 0.95, 0.80),       # b   Elfenbein
    belly_dark=(0.12, 0.60, 0.48), # bd  Jade (Bänder)
    mouth=(0.86, 0.14, 0.24),      # p   Rubin
    mouth_dark=(0.52, 0.06, 0.16),
    eye=(1.0, 0.22, 0.34),         # am  Rubinlicht
)


def build():
    d = Dino("Ouroborox", PAL, "Other", 1.0)
    R, C = 2.6, (0.0, 0.0, 3.6)
    N = 18
    a0, a1 = 50.0, 50.0 - 318.0                                # Schwanzspitze vorne oben -> im Uhrzeigersinn bis zum Kopf

    def ring(t, r=R):
        a = math.radians(a0 + (a1 - a0) * t)
        return (C[0] + r * math.cos(a), 0.0, C[2] + r * math.sin(a))
    P = [ring(i / N, R + 0.06 * (1 - i / N)) for i in range(N + 1)]

    def size(u):
        w = 0.36 + 0.72 * min(1, u * 2.0) ** 0.85 - 0.14 * max(0, u - 0.8) / 0.2
        return w, w * 1.06
    S = serpent(d, P, size, body=(0.45, 0.62), tails=4, necks=2, up=norm(vsub(P[0], C)), ring=None, fin=None, extend=0.34, loop=True)
    for i, q in enumerate(S):
        Rm = cols(q["x"], q["y"], q["z"])

        def at(x, y, z, q=q):
            return vadd(q["c"], vadd(vmul(q["x"], x), vadd(vmul(q["y"], y), vmul(q["z"], z))))
        if i % 3 == 1:                                         # Jadebänder
            d.add(f"jb{i}", "box", (0.18, q["w"] * 1.16, q["h"] * 1.1), at(-q["L"] * 0.3, 0, 0), Rm, "bd", q["j"])
        if i >= 1:                                             # Rubinzacken aussen, gross und klein im Wechsel
            L = (0.95 if i % 2 else 0.62) * (0.55 + 0.45 * min(1, i / 6))
            blade(d, f"za{i}", at(0.06, 0, q["h"] * 0.42), at(-0.38, 0, q["h"] * 0.5 + L), q["L"] * 0.72, q["y"], 0.16 + 0.08 * q["w"],
                  "p" if i % 2 else "gd", q["j"])
        if i % 2 == 0 and i > 1:                               # grosse Schuppen an den Flanken
            for sd, s in SIDES:
                gem(d, f"sc{i}{sd}", at(0.05, s * (q["w"] * 0.5 + 0.02), 0.04), q["x"], q["y"], q["h"] * 0.86, 0.12, "gl", q["j"])
                gem(d, f"sd{i}{sd}", at(0.05, s * (q["w"] * 0.5 + 0.08), 0.04), q["x"], q["y"], q["h"] * 0.4, 0.12, "gd", q["j"])

    # Kopf: folgt dem Ring, Maul weit offen, packt den Schwanz
    e = S[-1]
    H = vadd(P[-1], vadd(vmul(e["x"], -0.05), vmul(e["z"], -0.3)))
    R0 = mmul(cols(e["x"], e["y"], e["z"]), pitch(-15))
    k = dhead(d, H, R0, 1.6, parent=e["j"], jaw_open=34, skull=(0.98, 0.94, 0.7), snout=(1.05, 0.68, 0.38), bridge=0.65, taper=0.82,
              nose="bump", brow=20, eye=1.2, upper=4, lower=3, tooth=0.15, fang=1.6, jaw=(0.94, 0.24), top="gd", lip="gd", under="b",
              socket="gdd")
    gem(d, "stg", k.p((0.12, 0, 0.8)), k.dir((1, 0, 0)), k.dir((0, 0, 1)), 0.75, 0.16, "am", "Head")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.3, 0.62), (-0.85, s * 0.35, 0.6), 1.9, 0.28, 4, -18, (0, 1, 0), "gdd", "gl")
        k.horn(f"hk{sd}", (-0.22, s * 0.45, 0.25), (-1, s * 0.55, 0.05), 0.75, 0.18, 1, role="gdd", tip_role="gl")
        k.blade(f"ob{sd}", (0.1, s * 0.45, -0.05), (-0.65, s * 0.95, -0.35), 0.42, (0.2, s, 0.4), 0.1, "p")
    mane(d, "ma", k.p((-0.36, 0, 0.32)), k.dir((1, 0, 0)), k.dir((0, 0, 1)), 0.68, 1.0, 7, 0.62, ("p", "gl"), "Head", back=0.75, th=0.12,
         arc=(-10, 190))
    # vier Krallenbeine: klammern sich an den Ring, hinten und vorne
    for i, nm, pre in ((6, ("LegUpper", "LegLower"), "l"), (13, ("FrontUpper", "FrontLower"), "v")):
        q = S[i]
        for sd, s in SIDES:
            A = vadd(q["c"], vmul(q["y"], s * q["w"] * 0.42))
            K = vadd(A, vadd(vmul(q["y"], s * 0.62), vadd(vmul(q["z"], -0.1), vmul(q["x"], -0.35))))
            F = vadd(K, vadd(vmul(q["y"], s * 0.12), vadd(vmul(q["z"], -0.55), vmul(q["x"], 0.55))))
            j1, j2 = f"{nm[0]}{sd}", f"{nm[1]}{sd}"
            d.joint(j1, q["j"], A), d.joint(j2, j1, K)
            d.beam(f"{pre}t{sd}", A, K, 0.56, 0.6, "g", j1, extend=0.25)
            d.beam(f"{pre}s{sd}", K, F, 0.4, 0.42, "gd", j2, extend=0.2)
            u = norm(vsub(F, K))
            d.beam(f"{pre}f{sd}", F, vadd(F, vmul(u, 0.3)), 0.5, 0.26, "g", j2)
            for t in range(3):
                d.spike(f"{pre}c{sd}{t}", 0.18, 0.46, vadd(F, vadd(vmul(u, 0.26), vmul(q["y"], (t - 1) * 0.17))),
                        vadd(u, vmul(q["y"], (t - 1) * 0.3)), "w", j2)
    # Kranz aus Goldschuppen, schwebt und dreht sich um den Rubin
    d.joint("Scales", "Body", C), d.joint("Core", "Body", C)
    for i in range(8):
        a = math.radians(45 * i + 22.5)
        o = (math.cos(a), 0, math.sin(a))
        c = vadd(C, vmul(o, 1.12))
        t = (-o[2], 0, o[0])
        gem(d, f"ks{i}", c, vadd(o, vmul(t, 0.35)), (0, 1, 0), 0.56, 0.18, "gl" if i % 2 else "g", "Scales")
        gem(d, f"kt{i}", c, vadd(o, vmul(t, 0.35)), (0, 1, 0), 0.26, 0.26, "p", "Scales")
    d.box("co1", (0.5, 0.5, 0.5), C, "am", "Core", rot=pitch(45))
    d.box("co2", (0.44, 0.44, 0.44), C, "am", "Core", rot=rot(roll(45), pitch(35)))
    return finish(d, never=("ks", "za"))

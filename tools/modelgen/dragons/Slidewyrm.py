"""Slidewyrm – Eis-Insel, Rare, Grösse 4. Langhalsiger Gleitdrache, der auf zwei Eiskufen über den Boden rast.

Erkennungsmerkmal: flacher, windschnittiger Körper mit weit nach vorne gestrecktem Hals, zurückgelegte Pfeilflügel und
zwei lange, vorne hochgebogene Kufen unter den kurzen Beinen. Gelenke: Neck..Neck3, Wing/WingTip, LegUpper/FrontUpper.
"""
from dragons._bausteine import *

PAL = palette(
    (0.22, 0.76, 0.74),            # g   Türkis
    light=(0.66, 0.96, 0.90),      # gl  Mint (Flughaut)
    dark=(0.09, 0.50, 0.58),       # gd  Petrol
    darker=(0.05, 0.27, 0.36),     # gdd
    belly=(0.98, 0.99, 1.0),       # b   Weiss
    belly_dark=(0.62, 0.78, 0.94), # bd  Kufenstahl
    mouth=(0.95, 0.36, 0.38),
    eye=(1.0, 0.84, 0.30),
)


def build():
    d = Dino("Slidewyrm", PAL, "Pterosaur", 0.66)
    P = smooth([(-5.6, 0, 1.9), (-4.4, 0, 1.35), (-2.9, 0, 1.4), (-1.3, 0, 1.7), (0.3, 0, 1.8), (1.5, 0, 2.15), (2.5, 0, 2.95),
                (3.5, 0, 3.4)], 12)
    W = [0.26, 0.38, 0.54, 0.76, 1.05, 1.32, 1.4, 1.3, 1.0, 0.78, 0.7, 0.64]
    serpent(d, P, lambda u: (W[min(11, int(u * 12))], W[min(11, int(u * 12))] * 0.92), body=(0.36, 0.68), tails=3, necks=3,
            ring=None, fin="gl", fin_h=0.45, belly="b")
    k = dhead(d, (3.7, 0, 3.25), pitch(-6), 1.12, parent="Neck3", jaw_open=15, skull=(0.95, 0.84, 0.64), snout=(1.1, 0.54, 0.32),
              bridge=0.85, taper=0.72, nose="flat", brow=16, eye=1.15, upper=3, lower=2, cheek=False)
    k.blade("fi", (0.4, 0, 0.62), (-0.7, 0, 1.12), 0.5, (0, 1, 0), 0.14, "gl")
    for sd, s in SIDES:                                        # nach hinten gelegte Stromlinien-Hörner
        k.horn(f"ho{sd}", (-0.12, s * 0.3, 0.56), (-1, s * 0.16, 0.2), 1.5, 0.22, 3, 6, (0, -1, 0), "bd", "b")
        k.blade(f"oh{sd}", (-0.15, s * 0.4, 0.3), (-0.95, s * 0.8, 0.2), 0.36, (0.3, 0, 1), 0.09, "gl")
    # Pfeilflügel
    bat_wing(d, (0.7, 0.55, 2.2), (-0.2, 1.7, 3.1), (0.1, 2.5, 3.6), [(-2.7, 4.9, 4.2), (-3.0, 3.4, 3.2), (-2.5, 2.0, 2.55)],
             (-1.5, 0.55, 2.1), bone=0.2, th=0.07, sag=0.2, membrane="gl", finger_role="gd", claw="b")
    # Beine mit Knie, die Pfoten krallen sich an den Kufen fest
    for x, kx, nm, pre in ((-1.0, 0.42, ("LegUpper", "LegLower", "Foot"), "l"), (0.8, -0.35, ("FrontUpper", "FrontLower", "FrontFoot"), "v")):
        for sd, s in SIDES:
            H, K, F = (mirror(p, s) for p in ((x, 0.55, 1.6), (x + kx, 1.0, 1.0), (x + 0.05, 0.95, 0.38)))
            ju, jl, jf = (q + sd for q in nm)
            d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
            d.beam(f"{pre}t{sd}", vadd(H, (0, 0, 0.1)), K, 0.6, 0.72, "g", ju, up=(1, 0, 0), extend=0.2)
            d.beam(f"{pre}s{sd}", K, F, 0.4, 0.42, "gd", jl, up=(1, 0, 0), extend=0.2)
            d.box(f"{pre}f{sd}", (0.72, 0.5, 0.26), vadd(F, (0.12, 0, 0.0)), "g", jf)
            for c in range(2):
                d.spike(f"{pre}z{sd}{c}", 0.2, 0.42, vadd(F, (0.42, (c - 0.5) * 0.26, 0.02)), (1, 0, -0.55), "b", jf)
    for sd, s in SIDES:
        y = 0.95 * s
        R0 = [(-2.3, y, 0.14), (1.6, y, 0.14), (2.3, y, 0.34), (2.75, y, 0.8), (2.65, y, 1.28)]
        for i, (a, b) in enumerate(zip(R0, R0[1:])):
            d.beam(f"ku{sd}{i}", a, b, 0.2, 0.24, "bd", extend=0.12)
        d.box(f"ks{sd}", (3.9, 0.09, 0.12), (-0.35, y, 0.0), "b")
    # Schwanzruder: Eisklinge
    t = P[0]
    for i, (v, L, w) in enumerate((((-1, 0, 0.95), 1.35, 0.5), ((-1, 0, -0.35), 0.95, 0.42))):
        blade(d, f"sr{i}", vadd(t, (0.15, 0, 0)), vadd(t, vmul(norm(v), L)), w, (0, 1, 0), 0.14, "gl", "Tail3")
    return finish(d, never=("ku", "sr"))

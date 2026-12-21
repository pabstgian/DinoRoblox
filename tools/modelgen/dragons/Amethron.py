"""Amethron – Kristall-Insel, Legendary, Grösse 8. Langhals-Koloss auf kräftigen Drachenbeinen mit einer Amethystreihe.

Erkennungsmerkmal: riesige Amethystzapfen in einer Reihe vom Kopf bis zur Schwanzspitze, am grössten über der
Schulter; hoher Hals, zwei hohe Segelflügel, vier Kristallsäulen als Beine. Gelenke: Wing/WingTip, Neck..Neck4, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.86, 0.82, 1.0),            # g   Silberflieder
    light=(0.92, 0.92, 1.0),       # gl  Silber hell
    dark=(0.60, 0.54, 0.88),       # gd  Schieferflieder
    darker=(0.30, 0.18, 0.52),     # gdd Amethyst tief
    belly=(1.0, 0.95, 0.88),       # b   Creme
    belly_dark=(0.58, 0.22, 0.88), # bd  Amethyst kräftig
    mouth=(0.92, 0.45, 0.62),
    eye=(0.90, 0.52, 1.0),         # am  Amethystlicht
)


def shard(d, name, a, v, L, w, role, tip_role, j, cut=0.5, spin=45.0):
    """Spitzer Kristall: Säule + Spitze über einer Kante."""
    u, R0 = norm(v), mmul(rot_to_dir(v), yaw(spin))
    s = L * (1 - cut)
    d.add(name + "s", "box", (w, w, s), vadd(a, vmul(u, s / 2)), R0, role, j)
    d.add(name + "p", "pyramid", (w, w, L * cut), vadd(vadd(a, mvec(R0, (w / 2, -w / 2, 0))), vmul(u, s + L * cut / 2 - 0.005)),
          R0, tip_role, j)


def build():
    d = Dino("Amethron", PAL, "Sauropod", 0.95)
    P = smooth([(-6.4, 0, 1.2), (-4.6, 0, 1.55), (-3.0, 0, 2.35), (-1.6, 0, 3.0), (0.2, 0, 3.1), (1.5, 0, 3.5), (2.35, 0, 4.7),
                (2.7, 0, 6.1), (3.15, 0, 7.1)], 18)

    def size(u):
        if u < 0.32:
            w = 0.28 + 1.25 * (u / 0.32) ** 1.3
        elif u < 0.6:
            w = 1.53 + 0.62 * math.sin(math.pi * (u - 0.32) / 0.28) ** 0.8
        else:
            w = 0.72 + 0.81 * (1 - (u - 0.6) / 0.4) ** 1.6
        return (w, w * (1.08 if 0.3 < u < 0.62 else 1.0))
    S = serpent(d, P, size, body=(0.32, 0.58), tails=4, necks=4, fin=None, ring=None, side=None, belly="b", extend=0.22)
    # Schulter und Hüfte
    for sd, s in SIDES:
        d.box(f"hf{sd}", (1.3, 0.6, 1.5), (-1.65, 0.9 * s, 2.75), "g", rot=roll(-6 * s))
        d.box(f"sf{sd}", (1.25, 0.6, 1.5), (0.55, 0.92 * s, 2.85), "g", rot=roll(-6 * s))
        gem(d, f"gm{sd}", (0.55, 1.26 * s, 3.0), (0, 0, 1), (0, s, 0.1), (0.85), 0.14, "bd")
        gem(d, f"gn{sd}", (0.55, 1.31 * s, 3.0), (0, 0, 1), (0, s, 0.1), (0.5), 0.14, "am")
        gem(d, f"go{sd}", (-1.65, 1.22 * s, 2.9), (0, 0, 1), (0, s, 0.1), (0.7), 0.14, "bd")
    def at(q, dx, dy, dz):
        return vadd(q["c"], vadd(vmul(q["x"], dx), vadd(vmul(q["y"], dy), vmul(q["z"], dz))))
    # Amethystreihe: Grösse folgt dem Körper, über der Schulter am grössten
    for i, q in enumerate(S):
        u = q["u"]
        big = 0.55 + 1.55 * max(0, 1 - abs(u - 0.5) / 0.3) ** 1.1 + 0.25 * (u > 0.6)
        w = 0.24 + 0.17 * big
        v = norm(vadd(q["z"], vmul(q["x"], -0.42)))
        a = at(q, 0, 0, q["h"] * 0.36)
        shard(d, f"am{i}", a, v, big + q["h"] * 0.15, w, "bd", "am" if i % 2 else "bd", q["j"], cut=0.55)
    # Kopf
    k = dhead(d, vadd(P[-1], (0.15, 0, 0.05)), pitch(-10), 1.55, parent=S[-1]["j"], jaw_open=12, skull=(0.95, 0.92, 0.68),
              snout=(1.05, 0.62, 0.38), bridge=0.7, taper=0.88, nose="bump", brow=14, eye=1.1, upper=4, lower=3, tooth=0.12, fang=1.3)
    for i, (x, y, L, v) in enumerate(((0.1, 0, 1.15, (-0.5, 0, 1)), (-0.12, 0.26, 0.95, (-0.7, 0.35, 0.9)), (-0.12, -0.26, 0.95, (-0.7, -0.35, 0.9)))):
        shard(d, f"kr{i}", k.p((x, y, 0.55)), k.dir(v), L, 0.26, "bd", "am", "Head", cut=0.6)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.2, s * 0.38, 0.45), (-1, s * 0.5, 0.35), 1.6, 0.24, 3, 12, (0, -1, 0), role="gdd", tip_role="am")
        k.blade(f"wk{sd}", (-0.05, s * 0.42, 0.12), (-0.45, s * 0.82, -0.1), 0.34, (0.3, 0, 1), 0.1, "gl")
    # hohe Segelflügel: stehen steil auf und zeigen nach hinten
    bat_wing(d, (0.35, 0.95, 3.5), (-0.1, 2.0, 5.3), (0.1, 2.9, 7.0), [(-1.6, 4.4, 9.2), (-3.5, 4.6, 7.4), (-4.0, 3.6, 5.2)],
             (-2.1, 0.85, 3.3), bone=0.25, membrane="bd", membrane2="gdd", bone_role="g", finger_role="gd", claw="am", sag=0.2, th=0.07)
    # kräftige Beine mit Kristallmanschetten
    drake_legs4(d, -1.75, 0.6, 0.98, 2.35, 1.0, wf=0.95, stance=1.08, nail="bd", claw=0.28)
    for sd, s in SIDES:
        for pre, x, jl in (("l", -1.35, "LegLower"), ("v", 0.35, "FrontLower")):
            d.box(f"{pre}kr{sd}", (0.78, 0.86, 0.22), (x, 1.05 * s, 1.18), "bd", jl + sd, rot=pitch(-20 if pre == "l" else 12))
    # Schwanzende: Kristallbüschel
    v = norm(vsub(P[0], P[1]))
    for i, (y, z, L) in enumerate(((0, 0.1, 1.5), (0.45, 0.25, 0.95), (-0.45, 0.25, 0.95))):
        shard(d, f"tk{i}", P[0], vadd(v, (0, y, z)), L, 0.3, "bd", "am", S[0]["j"], cut=0.6)
    return finish(d, first=("hut", "hlt", "hsh", "hnos", "hli", "hch", "vn", "ln", "gn"), never=("am", "tk", "w", "hho", "kr", "sb"))

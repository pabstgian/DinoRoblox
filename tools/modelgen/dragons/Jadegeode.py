"""Jadegeode – Hybrid Kristall + Tempel, Epic. Bulliger Jadedrache auf vier Beinen, Brust hoch aufgerichtet.

Erkennungsmerkmal: in der breiten Brust klafft eine Geode mit Goldrand und leuchtenden rosa-violetten Kristallen.
Goldene Widderhörner, lange nach hinten geschwungene Säbelflügel mit Amethysthaut.
Gelenke: Geode (Kristalle in der Brust), Neck, Neck2, Wing/WingTip, Leg*/Front*, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.16, 0.68, 0.42),            # g   Jade
    light=(0.62, 0.36, 0.92),      # gl  Amethyst (Flughaut)
    dark=(0.08, 0.46, 0.32),       # gd  Jade tief
    darker=(0.24, 0.10, 0.40),     # gdd Geode innen, dunkelviolett
    belly=(0.78, 0.95, 0.76),      # b   helle Jade
    belly_dark=(1.0, 0.74, 0.20),  # bd  Gold
    mouth=(0.92, 0.38, 0.50),
    eye=(1.0, 0.46, 0.90),         # am  Rosa-Kristall
)


def build():
    d = Dino("Jadegeode", PAL, "Sprawler", 0.55)
    d.joint("Body", "Root", (-0.4, 0, 2.6))
    torso(d, [(-2.3, 0, 1.75), (-1.3, 0, 2.05), (0.3, 0, 2.95), (1.0, 0, 3.75)], [(1.35, 1.3), (1.2, 1.15), (2.1, 1.9), (1.45, 1.35)], n=5, belly=None)
    for i, (a, b) in enumerate((((-2.0, 0, 1.08), (-1.35, 0, 1.28)), ((-1.3, 0, 1.3), (-0.65, 0, 1.62)), ((-0.6, 0, 1.65), (0.05, 0, 1.95)))):
        d.beam(f"bp{i}", a, b, 0.85, 0.22, "b")
    # Geode: Brust öffnet sich nach vorne
    nr = norm((1, 0, -0.1))
    fr = Frame((1.27, 0, 2.85), cols(nr, (0, 1, 0), cross(nr, (0, 1, 0))))
    d.box("gs", (1.2, 1.9, 1.5), (-0.5, 0, 0), "g", frame=fr)
    d.box("gh", (1.2, 1.35, 1.95), (-0.5, 0, 0), "g", frame=fr)
    for i in range(2):
        d.box(f"gg{i}", (0.2, 1.5, 1.5), (0.02, 0, 0), "gdd", frame=fr, rot=roll(45 * i))
    for i in range(8):
        a = math.radians(45 * i)
        d.box(f"gr{i}", (0.42, 0.26, 0.86), (0.1, math.cos(a) * 0.95, math.sin(a) * 0.95), "bd", frame=fr, rot=roll(45 * i))
    d.joint("Geode", "Body", fr.p((0, 0, 0)))
    for i in range(5):
        a = math.radians(72 * i + 90)
        crystal(d, f"gk{i}", fr.p((0.05, 0.5 * math.cos(a), 0.5 * math.sin(a))), fr.dir((1, 0.15 * math.cos(a), 0.15 * math.sin(a))), 0.55, 0.3,
                "gl" if i % 2 else "am", "Geode", tip_role="am", cut=0.6)
    crystal(d, "gm", fr.p((0.05, 0, 0)), nr, 0.95, 0.38, "am", "Geode", cut=0.55)
    # Hals steigt über der Geode auf
    N = smooth([(0.85, 0, 3.7), (1.2, 0, 4.7), (1.5, 0, 5.5), (2.2, 0, 5.95)], 3)
    J = ["Neck", "Neck2", "Neck2"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    for i, w in enumerate((1.18, 0.96, 0.82)):
        x = norm(vsub(N[i + 1], N[i]))
        f = norm(cross((0, 1, 0), x))
        d.beam(f"ne{i}", N[i], N[i + 1], w, w, "g", J[i], up=f, extend=0.26)
        o = vmul(f, w * 0.52)
        d.beam(f"nu{i}", vadd(vlerp(N[i], N[i + 1], 0.05), o), vadd(vlerp(N[i], N[i + 1], 0.92), o), w * 0.62, 0.13, "b", J[i], up=f)
    k = dhead(d, (2.3, 0, 5.7), pitch(-12), 1.4, parent="Neck2", jaw_open=16, skull=(0.94, 0.94, 0.68), snout=(0.92, 0.64, 0.38), bridge=0.68, taper=0.84,
              nose="bump", brow=20, eye=1.1, upper=2, lower=0, tooth=0.15, fang=1.4, jaw=(0.95, 0.24), cheek=False, top="gd", lip="gd")
    for sd, s in SIDES:                                          # goldene Widderhörner, seitlich eingerollt
        k.horn(f"ho{sd}", (-0.15, s * 0.38, 0.56), (-0.75, s * 0.7, 0.55), 2.6, 0.34, 5, -48, (0, 1, -0.15 * s), "bd", "b", 0.5)
    # Säbelflügel: lang, schmal, nach hinten geschwungen
    bat_wing(d, (0.4, 0.95, 3.7), (-0.5, 2.0, 5.3), (0.2, 3.2, 6.7), [(-3.6, 6.6, 8.4), (-3.4, 5.3, 6.1), (-2.9, 3.3, 4.2)], (-1.4, 0.6, 2.6), bone=0.27,
             th=0.09, sag=0.2, inner_sag=0.18, membrane="gl", membrane2="gdd", bone_role="g", finger_role="bd", claw="bd")
    for i, (x, z, L) in enumerate(((-0.55, 3.35, 0.8), (-1.45, 2.65, 0.75))):
        blade(d, f"rz{i}", (x + 0.2, 0, z - 0.2), (x - 0.55, 0, z + L), 0.7, (0, 1, 0), 0.26, "bd")
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.95, 0.82, 1.75), (-1.95, 1.05, 1.0), (-1.9, 1.15, 0.17), 1.08, nail="bd", claw=0.28)
        drake_leg(d, sd, s, (0.55, 1.15, 2.7), (0.55, 1.45, 1.5), (0.95, 1.5, 0.17), 1.05, names=("FrontUpper", "FrontLower", "FrontFoot"), pre="v",
                  front=True, nail="bd", claw=0.28)
    T = smooth([(-2.5, 0, 1.75), (-3.8, 0, 1.0), (-5.2, 0, 0.8), (-6.3, 0, 1.6)], 5)
    J = ["Tail1", "Tail2", "Tail2", "Tail3", "Tail3"]
    for i, t in enumerate((0, 1, 3)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    tube(d, "ta", T, [(1.08, 1.06), (0.88, 0.86), (0.7, 0.68), (0.54, 0.52), (0.4, 0.38)], "g", J)
    v = norm(vsub(T[5], T[4]))
    d.beam("tg", vsub(T[5], vmul(v, 0.12)), vadd(T[5], vmul(v, 0.12)), 0.56, 0.56, "bd", "Tail3")
    for i, (x, L) in enumerate(((0, 1.35), (1, 0.85), (-1, 0.85))):
        u = norm(vadd(v, vmul((-v[2], 0, v[0]), x)))
        crystal(d, f"tk{i}", T[5], u, L, 0.34, "gl", "Tail3", tip_role="am", cut=0.5)
    return finish(d, never=("g", "ho", "ta", "tk", "ne", "wfi"))

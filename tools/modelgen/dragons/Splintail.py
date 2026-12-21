"""Splintail – Kristall-Insel, Rare, Grösse 4. Schlanker, geflügelter Vierbeiner-Drache mit Skorpionschwanz.

Erkennungsmerkmal: der lange Drachenschwanz biegt sich hoch über den Rücken nach vorne und endet in einem riesigen
leuchtenden Kristallstachel. Dazu lange, nach hinten gepfeilte Flughaut-Flügel.
Gelenke: Neck2, Wing/WingTip, Tail1..4, Stinger.
"""
from dragons._bausteine import *

PAL = palette(
    (0.16, 0.76, 0.76),            # g   Türkis
    light=(0.66, 0.98, 0.92),      # gl  Aqua
    dark=(0.08, 0.50, 0.64),       # gd  Petrol
    darker=(0.06, 0.20, 0.36),     # gdd Marine
    belly=(0.90, 0.95, 1.0),       # b   Silberweiss
    belly_dark=(0.95, 0.30, 0.66), # bd  Pink-Kristall
    mouth=(0.95, 0.45, 0.60),
    eye=(1.0, 0.45, 0.86),         # am  Leuchtpink
)


def shard(d, name, a, v, L, w, role, tip_role, j, cut=0.5, spin=45.0):
    """Spitzer Kristall: Säule + Spitze über einer Kante (CornerWedge, Basis passend auf der Säule)."""
    u, R0 = norm(v), mmul(rot_to_dir(v), yaw(spin))
    s = L * (1 - cut)
    d.add(name + "s", "box", (w, w, s), vadd(a, vmul(u, s / 2)), R0, role, j)
    d.add(name + "p", "pyramid", (w, w, L * cut), vadd(vadd(a, mvec(R0, (w / 2, -w / 2, 0))), vmul(u, s + L * cut / 2 - 0.005)),
          R0, tip_role, j)


def build():
    d = Dino("Splintail", PAL, "Sprawler", 0.7)
    d.joint("Body", "Root", (0, 0, 1.6))
    # Rumpf: tiefe Brust, schmale Taille, hohe Hüfte
    d.box("ch", (1.35, 1.25, 1.1), (0.75, 0, 1.5), "g", rot=pitch(-8))
    d.box("mi", (1.5, 0.95, 0.85), (-0.35, 0, 1.68), "g")
    d.box("hi", (1.1, 1.15, 0.95), (-1.25, 0, 1.75), "g")
    for i, (x, z) in enumerate(((1.0, 0.95), (0.45, 1.03), (-0.2, 1.23))):
        d.box(f"bu{i}", (0.46, 0.86 - 0.05 * i, 0.16), (x, 0, z), "b", rot=pitch(-8))
    for i, (x, z, h) in enumerate(((1.05, 1.95, 0.55), (0.45, 2.02, 0.65), (-0.2, 2.06, 0.6), (-0.8, 2.12, 0.55))):
        blade(d, f"rz{i}", (x, 0, z - 0.08), (x - 0.5, 0, z + h), 0.62, (0, 1, 0), 0.16, "gl")
    # Hals: tief nach vorne gestreckt
    N = [(1.2, 0, 1.75), (1.85, 0, 2.2), (2.5, 0, 2.3)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    tube(d, "ne", N, [(0.82, 0.8), (0.62, 0.62)], "g", ["Neck", "Neck2"], role2="gd")
    d.beam("nu", vadd(N[0], (0.12, 0, -0.38)), vadd(N[1], (0.1, 0, -0.34)), 0.56, 0.14, "b", "Neck")
    for i, (a, j) in enumerate(((0.5, "Neck"), (1.4, "Neck2"))):
        q = vlerp(N[int(a)], N[int(a) + 1], a % 1)
        blade(d, f"nz{i}", vadd(q, (0, 0, 0.26)), vadd(q, (-0.45, 0, 0.72)), 0.5, (0, 1, 0), 0.14, "gl", j)
    k = dhead(d, (2.65, 0, 2.1), pitch(-6), 1.05, parent="Neck2", jaw_open=15, skull=(0.9, 0.84, 0.6),
              snout=(1.0, 0.54, 0.32), bridge=0.65, taper=0.75, nose="flat", brow=20, eye=1.1, upper=2, lower=1, tooth=0.13, fang=1.4)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.28, 0.52), (-1, s * 0.3, 0.42), 1.25, 0.2, 2, 14, (0, -1, 0), role="b", tip_role="bd")
    # vier Drachenbeine, vorne weit gespreizt
    for sd, s in SIDES:
        stump_leg(d, sd, s, (-1.25, 0.62, 1.6), (-1.0, 0.85, 0.95), (-1.4, 0.9, 0.12), 0.68, toes=2, nail="bd", knee=False)
        stump_leg(d, sd, s, (0.85, 0.65, 1.5), (0.65, 1.1, 0.95), (1.15, 1.25, 0.12), 0.62, ("FrontUpper", "FrontLower", "FrontFoot"),
                  toes=2, nail="bd", pre="v", claw=0.3, knee=False)
    # lange, nach hinten gepfeilte Flughaut-Flügel
    bat_wing(d, (0.75, 0.55, 1.95), (0.45, 1.65, 3.05), (1.15, 2.6, 3.45), [(-0.9, 5.3, 3.9), (-1.7, 3.9, 2.9), (-1.6, 2.3, 2.35)],
             (-0.9, 0.5, 1.95), bone=0.17, membrane="gl", membrane2="gl", bone_role="g", finger_role="gd", claw="bd", sag=0.24)
    # Schwanzbogen
    T = [(-1.65, 0, 1.85), (-2.5, 0, 1.8), (-3.35, 0, 2.25), (-3.75, 0, 3.15), (-3.5, 0, 4.1), (-2.75, 0, 4.75), (-1.85, 0, 4.85)]
    J = ["Tail1", "Tail1", "Tail2", "Tail3", "Tail4", "Tail4"]
    for i, t in enumerate((0, 2, 3, 4)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    for i in range(6):
        w = 0.8 - 0.075 * i
        d.beam(f"ta{i}", T[i], T[i + 1], w, w * 0.95, "g" if i % 2 == 0 else "gd", J[i], extend=0.1)
        x = norm(vsub(T[i + 1], T[i]))
        nr = cross(x, (0, 1, 0))                               # Aussenseite des Bogens
        m = vlerp(T[i], T[i + 1], 0.5)
        if i % 2 == 0:
            blade(d, f"tz{i}", vadd(m, vmul(nr, w * 0.4)), vadd(m, vadd(vmul(nr, w * 0.4 + 0.45), vmul(x, 0.3))), 0.62, (0, 1, 0),
                  0.16, "gl", J[i])
    S = (-1.5, 0, 4.8)
    d.joint("Stinger", "Tail4", T[6])
    ball(d, "sb", S, 0.5, "gd", "Stinger", simple=True)
    v = norm((1, 0, -0.5))
    shard(d, "sm", vadd(S, vmul(v, 0.2)), v, 2.4, 0.56, "bd", "am", "Stinger", cut=0.62)
    for i, (y, z) in enumerate(((0.75, 0.2), (-0.75, 0.2), (0, 0.9))):
        shard(d, f"sk{i}", S, norm((1, y, z - 0.25)), 1.25, 0.3, "bd", "am", "Stinger", cut=0.5)
    return finish(d, never=("s", "t", "a", "w"))

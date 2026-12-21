"""Quartzling – Kristall-Insel, Common, Grösse 3. Drachenbaby auf 4 Beinen mit viel zu grossen Flügeln.

Erkennungsmerkmal: die riesigen, steil aufgestellten Flughaut-Flügel (viel grösser als das ganze Baby), dazu kleine
Kristallhörnchen und violette Kristalle auf dem Rücken. Gelenke: Wing/WingTip, Tail1, Tail2.
"""
from dragons._bausteine import *

PAL = palette(
    (0.50, 0.90, 0.78),            # g   Minze
    light=(0.80, 0.62, 1.0),       # gl  Flughaut Flieder
    dark=(0.24, 0.66, 0.62),       # gd  Minze dunkel
    darker=(0.16, 0.40, 0.46),     # gdd
    belly=(1.0, 0.97, 0.86),       # b   Creme
    belly_dark=(0.58, 0.32, 0.90), # bd  Violettkristall
    mouth=(0.96, 0.50, 0.58),
    eye=(0.82, 0.48, 1.0),         # am  Leuchtviolett
)


def shard(d, name, a, v, L, w, role, tip_role, j, cut=0.5, spin=45.0):
    """Spitzer Kristall: Säule + Spitze über einer Kante."""
    u, R0 = norm(v), mmul(rot_to_dir(v), yaw(spin))
    s = L * (1 - cut)
    d.add(name + "s", "box", (w, w, s), vadd(a, vmul(u, s / 2)), R0, role, j)
    d.add(name + "p", "pyramid", (w, w, L * cut), vadd(vadd(a, mvec(R0, (w / 2, -w / 2, 0))), vmul(u, s + L * cut / 2 - 0.005)),
          R0, tip_role, j)


def build():
    d = Dino("Quartzling", PAL, "Ceratopsian", 0.9)
    d.joint("Body", "Root", (-0.1, 0, 1.15))
    d.box("bo", (1.7, 1.05, 1.0), (-0.1, 0, 1.2), "g")
    d.box("bp", (1.3, 1.25, 0.75), (-0.1, 0, 1.2), "g")
    d.box("bu", (1.5, 0.8, 0.16), (-0.05, 0, 0.7), "b")
    for i, (x, z, L) in enumerate(((0.3, 1.65, 0.62), (-0.2, 1.65, 0.8), (-0.7, 1.6, 0.62))):
        shard(d, f"kr{i}", (x, 0, z), (-0.45, 0, 1), L, 0.34, "bd", "am", "Body", cut=0.6)
    # kurzer Hals, grosser Kopf
    d.joint("Neck", "Body", (0.6, 0, 1.5))
    d.beam("ne", (0.55, 0, 1.35), (1.05, 0, 2.05), 0.72, 0.72, "g", "Neck", extend=0.15)
    d.beam("nb", (0.92, 0, 1.2), (1.32, 0, 1.8), 0.5, 0.2, "b", "Neck")
    k = dhead(d, (1.15, 0, 2.0), IDENT, 1.15, parent="Neck", jaw_open=11, skull=(0.88, 1.0, 0.8), snout=(0.62, 0.62, 0.36),
              bridge=0.75, nose="flat", brow=None, eye=1.45, eye_x=0.22, eye_z=0.52, round_eye=True, upper=2, lower=0, tooth=0.09,
              fang=1.2, jaw=(0.94, 0.16), cheek=False)
    for sd, s in SIDES:
        shard(d, f"ho{sd}", k.p((-0.02, s * 0.28, 0.76)), k.dir((-0.4, s * 0.25, 1)), 0.6, 0.2, "bd", "am", "Head", cut=0.6)
        k.blade(f"oh{sd}", (-0.15, s * 0.44, 0.42), (-0.65, s * 0.92, 0.5), 0.36, (0.3, 0, 1), 0.1, "gd")
        k.box(f"wa{sd}", (0.2, 0.05, 0.13), (0.42, s * 0.505, 0.14), "p")
    # Riesenflügel
    bat_wing(d, (0.25, 0.4, 1.6), (0.0, 1.0, 2.5), (0.15, 1.65, 3.45), [(-0.35, 3.15, 4.75), (-1.0, 3.3, 2.75)],
             (-0.7, 0.42, 1.55), bone=0.17, membrane="gl", membrane2="gl", bone_role="g", finger_role="gd", claw="am", sag=0.16,
             inner_sag=0.18)
    # kurze Drachenbeine
    drake_legs4(d, -0.72, 0.42, 0.44, 1.05, 0.5, toes=2, stance=1.15, claw=0.26)
    # Schwanz hochgebogen, Kristallspitze
    T = [(-0.85, 0, 1.15), (-1.5, 0, 0.95), (-2.1, 0, 1.15), (-2.45, 0, 1.7)]
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2])
    tube(d, "ta", T, [(0.56, 0.54), (0.42, 0.4), (0.3, 0.3)], "g", ["Tail1", "Tail1", "Tail2"])
    shard(d, "tk", (-2.4, 0, 1.62), (-0.25, 0, 1), 0.95, 0.38, "bd", "am", "Tail2", cut=0.6)
    return finish(d, never=("w", "ho", "tk", "kr"))

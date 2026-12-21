"""Magmolith – Hybrid Tempel + Feuer, Epic. Wasserspeier-Drache, geduckt auf vier Beinen wie auf einem Tempelsims.

Erkennungsmerkmal: Körper aus hellen Steinblöcken, zwischen denen Lava glüht; hohe, halb geöffnete Steinflügel mit Lavahaut,
breite Stierhörner. Gelenke: Neck, Neck2, Wing/WingTip, Leg*/Front*, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.74, 0.76, 0.64),            # g   Tempelstein, hell moosig
    light=(1.0, 0.50, 0.14),       # gl  Lavahaut
    dark=(0.40, 0.47, 0.38),       # gd  Moosstein
    darker=(0.20, 0.17, 0.17),     # gdd Kohle
    belly=(1.0, 0.74, 0.24),       # b   Glutgelb
    belly_dark=(0.86, 0.24, 0.12), # bd  Lavarot
    mouth=(0.85, 0.28, 0.22),
    eye=(1.0, 0.58, 0.10),         # am  Lava
)


def blocks(d, name, P, sizes, j, gap=0.09, role="g", alt=None, core=0.84):
    """Steinblöcke entlang P mit glühender Fuge dazwischen (Lavakern läuft durch)."""
    n = len(P) - 1
    for i in range(n):
        (w, h), jn = sizes[i], j[i] if isinstance(j, list) else j
        d.beam(f"{name}{i}", P[i], P[i + 1], w, h, alt if alt and i % 2 else role, jn, extend=-gap)
        d.beam(f"{name}k{i}", P[i], P[i + 1], w * core, h * core, "am", jn, extend=0.12)


def build():
    d = Dino("Magmolith", PAL, "Sprawler", 0.59)
    d.joint("Body", "Root", (-0.4, 0, 2.0))
    # geduckter Leib: Hüfte hoch, Taille schmal, breite Brust
    B = [(-2.35, 0, 2.05), (-1.35, 0, 2.2), (-0.45, 0, 2.1), (0.55, 0, 2.15), (1.55, 0, 2.55)]
    Z = [(1.35, 1.3), (1.25, 1.1), (1.7, 1.45), (1.5, 1.5)]
    blocks(d, "bo", B, Z, "Body")
    for i in range(4):                                           # abgerundete Flanken und Bauch
        (w, h) = Z[i]
        d.beam(f"bf{i}", B[i], B[i + 1], w * 1.16, h * 0.55, "g", extend=-0.14)
        d.beam(f"bu{i}", vadd(B[i], (0, 0, -h * 0.5)), vadd(B[i + 1], (0, 0, -h * 0.5)), w * 0.6, 0.2, "b", extend=-0.08)
    N = smooth([(1.35, 0, 2.6), (2.0, 0, 3.4), (2.35, 0, 4.2), (3.05, 0, 4.55)], 3)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    J = ["Neck", "Neck2", "Neck2"]
    blocks(d, "ne", N, [(1.12, 1.15), (0.94, 0.96), (0.82, 0.84)], J, gap=0.07)
    for i, (x, z, L, j) in enumerate(((1.35, 3.6, 0.75, "Neck"), (0.6, 2.85, 0.7, "Body"), (-0.4, 2.7, 0.62, "Body"))):
        blade(d, f"rz{i}", (x + 0.2, 0, z - 0.2), (x - 0.5, 0, z + L), 0.75, (0, 1, 0), 0.3, "gd", j)
    k = dhead(d, (3.2, 0, 4.3), pitch(-14), 1.4, parent="Neck2", jaw_open=20, skull=(0.95, 0.98, 0.66), snout=(0.92, 0.68, 0.38), bridge=0.7,
              taper=0.86, nose="bump", brow=24, eye=1.1, upper=2, lower=0, tooth=0.15, fang=1.6, jaw=(0.98, 0.26), cheek=False, top="gd", lip="gd", under="gd")
    for sd, s in SIDES:                                          # Stierhörner: weit zur Seite, Spitzen nach vorne oben
        k.horn(f"ho{sd}", (-0.12, s * 0.4, 0.52), (-0.1, s, 0.22), 1.75, 0.32, 3, 26 * s, (1, 0, 0.5), "gdd", "am", 0.55)
        k.blade(f"oh{sd}", (-0.18, s * 0.44, 0.22), (-0.85, s * 0.95, 0.12), 0.42, (0.4, 0, 1), 0.14, "gd")
    # hohe, halb geöffnete Flügel mit Lavahaut
    bat_wing(d, (0.75, 0.75, 2.75), (-0.45, 1.65, 4.3), (0.55, 2.35, 6.6), [(-0.35, 4.5, 8.5), (-2.1, 5.0, 6.7), (-3.1, 4.4, 4.7), (-2.8, 2.7, 3.1)],
             (-1.5, 0.55, 2.6), bone=0.27, th=0.1, sag=0.22, inner_sag=0.18, membrane="gl", membrane2="bd", bone_role="g", finger_role="gd", claw="gdd")
    drake_legs4(d, -1.75, 0.95, 0.95, 1.95, w=1.05, wf=0.96, stance=1.35, bend=1.35, nail="gdd", claw=0.3, foot=1.15)
    for sd, s in SIDES:                                          # Lavarisse auf Schulter und Schenkel
        for x, pre, z in ((-1.7, "l", 1.75), (0.85, "v", 1.8)):
            q = [(x + 0.4, s * 1.52, z + 0.45), (x + 0.02, s * 1.55, z + 0.12), (x - 0.3, s * 1.6, z - 0.25)]
            jn = f"{'LegUpper' if pre == 'l' else 'FrontUpper'}{sd}"
            for i in range(2):
                d.beam(f"{pre}r{sd}{i}", q[i], q[i + 1], 0.13, 0.13, "am", jn, extend=0.05)
    # Schwanz legt sich seitlich um den Sockel, Lavaspitze
    T = smooth([(-2.25, 0, 2.0), (-3.5, 0, 1.25), (-4.75, -0.25, 0.65), (-5.75, -1.1, 0.5), (-6.0, -2.3, 0.75)], 5)
    J = ["Tail1", "Tail2", "Tail2", "Tail3", "Tail4"]
    for i, t in enumerate((0, 1, 3, 4)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    blocks(d, "ta", T, [(1.0, 0.98), (0.84, 0.82), (0.7, 0.66), (0.56, 0.54), (0.42, 0.4)], J, gap=0.06)
    v = norm(vsub(T[5], T[4]))
    m = vadd(T[5], vmul(v, 0.55))
    blade(d, "te1", m, vadd(T[5], vmul(v, -0.2)), 1.15, (0, 0, 1), 0.26, "gd", "Tail4")
    blade(d, "te2", vsub(m, vmul(v, 0.02)), vadd(T[5], vmul(v, 1.7)), 1.15, (0, 0, 1), 0.26, "am", "Tail4")
    return finish(d, never=("ta", "wfi", "ho"))

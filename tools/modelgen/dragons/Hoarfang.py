"""Hoarfang – Eis-Insel, Legendary, Grösse 7. Schwerer, tief schreitender Reifdrache mit Eiszapfen-Pranken.

Erkennungsmerkmal: mächtige Vorderpranken mit drei dicken Eiszapfenkrallen und ein bereifter Rücken; der Hals steigt aus hohen
Schultern auf, Schneckenhörner, halb geöffnete zerschlissene Flügel mit Eiszapfen am Rand.
Gelenke: FrontUpper/FrontLower/FrontFoot L/R, LegUpper/LegLower/Foot L/R, Neck..Neck3, Wing/WingTip L/R, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.52, 0.46, 0.68),            # g   Reif-Violett
    light=(0.94, 0.98, 1.0),       # gl  Schnee
    dark=(0.50, 0.38, 0.82),       # gd  Pflaume
    darker=(0.20, 0.16, 0.33),     # gdd
    belly=(0.74, 0.86, 0.98),      # b   Bauch eisgrau-blau
    belly_dark=(0.42, 0.82, 1.0),  # bd  Eis
    mouth=(0.86, 0.42, 0.55),
    eye=(1.0, 0.76, 0.25),         # am  Bernstein
)


def plates(d, pre, sign, wide=1.14, thick=0.16):
    """Brust- und Kehlplatten breiter und dicker, damit sie die Kanten des Rumpfs schliessen (sign = Aussenseite in lokal z)."""
    for p in d.parts:
        if p.name[:2] == pre and p.name[2:].isdigit():
            p.size = (p.size[0] * 1.16, p.size[1] * wide, p.size[2] + thick)
            p.pos = vadd(p.pos, vmul((p.rot[0][2], p.rot[1][2], p.rot[2][2]), sign * 0.06))


def build():
    d = Dino("Hoarfang", PAL, "Armored", 0.7)
    d.joint("Body", "Root", (-0.3, 0, 2.6))
    torso(d, [(-2.1, 0, 2.2), (-1.0, 0, 2.45), (0.6, 0, 3.05), (1.6, 0, 3.55)], [(1.55, 1.45), (1.3, 1.25), (2.05, 1.95), (1.25, 1.3)], n=5, keel=0.18)
    # Reifdecke auf dem Rücken: geordnete Schneeplatten mit Eiskamm
    for i, (x, z, w, a) in enumerate(((1.15, 4.18, 1.0, 18), (0.35, 4.02, 1.3, 14), (-0.5, 3.62, 1.05, 24), (-1.35, 3.22, 0.95, 14))):
        d.box(f"sn{i}", (0.98, w, 0.2), (x, 0, z), "gl", rot=pitch(a))
    for i, (x, z, L) in enumerate(((1.0, 4.15, 0.95), (0.3, 4.0, 1.25), (-0.45, 3.6, 1.15), (-1.25, 3.2, 0.95))):
        crystal(d, f"kr{i}", (x, 0, z - 0.1), (-0.65, 0, 1), L, 0.42, "bd", "Body", tip_role="gl", cut=0.55)
    # Hals
    N = smooth([(1.4, 0, 3.5), (2.25, 0, 4.1), (2.7, 0, 4.95), (3.5, 0, 5.4)], 4)
    J = ["Neck", "Neck2", "Neck2", "Neck3"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1]), d.joint("Neck3", "Neck2", N[3])
    for i, w in enumerate((1.22, 1.04, 0.92, 0.84)):
        a, b = N[i], N[i + 1]
        t = norm(vsub(b, a))
        f = norm(cross((0, 1, 0), t))
        d.beam(f"ne{i}", a, b, w * 0.92, w, "g", J[i], up=(-1, 0, 0.6), extend=0.32 * w)
        d.beam(f"nb{i}", vadd(a, vmul(f, w * 0.53)), vadd(b, vmul(f, w * 0.53)), w * 0.62, 0.15, "b", J[i], up=f)
        p = vadd(vlerp(a, b, 0.5), vmul(f, -w * 0.45))
        d.beam(f"ns{i}", vadd(a, vmul(f, -w * 0.5)), vadd(b, vmul(f, -w * 0.5)), w * 0.62, 0.13, "gl", J[i], up=f)
        crystal(d, f"nz{i}", p, vadd(vmul(f, -1), vmul(t, -0.5)), 0.85 - 0.06 * i, 0.32, "bd", J[i], tip_role="gl", cut=0.55)
    # Kopf: breite Stirn, Schneckenhörner, Eisbart
    plates(d, "tb", -1)
    plates(d, "nb", 1)
    k = dhead(d, (3.62, 0, 5.12), pitch(-10), 1.5, parent="Neck3", jaw_open=15, skull=(0.95, 0.94, 0.7), snout=(1.0, 0.64, 0.38), bridge=0.75,
              taper=0.84, nose="bump", brow=20, eye=1.15, eye_z=0.55, upper=4, lower=2, fang=1.7, tooth=0.14, cheek=False, lip="bd")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.36, 0.58), (-0.75, s * 0.75, 0.45), 2.3, 0.33, 5, -34, (0, 1, 0.25 * s), "bd", "gl", taper=0.45)
    # Pranken
    for sd, s in SIDES:
        H, E, W = mirror((0.85, 1.05, 3.05), s), mirror((0.2, 1.75, 1.75), s), mirror((1.35, 1.8, 0.5), s)
        ju, jl, jf = f"FrontUpper{sd}", f"FrontLower{sd}", f"FrontFoot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, E), d.joint(jf, jl, W)
        d.beam(f"vt{sd}", vadd(H, (0, 0, 0.25)), vlerp(H, E, 0.7), 1.02, 1.3, "g", ju, up=(1, 0, 0), extend=0.1)
        d.beam(f"vu{sd}", vlerp(H, E, 0.4), E, 0.86, 0.9, "g", ju, up=(1, 0, 0), extend=0.25)
        d.beam(f"vw{sd}", vadd(H, (0, 0, 0.32)), vlerp(vadd(H, (0, 0, 0.25)), E, 0.2), 1.1, 1.4, "gl", ju, up=(1, 0, 0), extend=0.12)   # Schneekappe
        d.beam(f"vs{sd}", E, W, 0.78, 0.84, "g", jl, up=(1, 0, 0), extend=0.25)
        d.box(f"vf{sd}", (0.95, 1.05, 0.5), vadd(W, (0.15, 0, -0.18)), "gd", jf)
        d.box(f"vr{sd}", (0.5, 0.9, 0.16), vadd(W, (0.1, 0, 0.12)), "gl", jf)
        for i in range(3):
            q = i - 1
            a = vadd(W, (0.5, q * 0.35, -0.12))
            m = vadd(a, (0.5, q * 0.12, 0.05))
            d.beam(f"vc{sd}{i}", a, m, 0.29, 0.31, "bd", jf, extend=0.12)
            blade(d, f"vk{sd}{i}", vadd(m, (-0.05, 0, 0.03)), vadd(m, (0.68, q * 0.14, -0.38)), 0.33, (0, 1, 0), 0.26, "gl", jf)
        drake_leg(d, sd, s, (-1.75, 0.85, 2.15), (-1.55, 1.05, 1.25), (-1.5, 1.1, 0.17), 1.08, foot=1.1, claw=0.28, nail="bd")
    for sd, s in SIDES:                                       # Schneekappe auf dem Schenkel
        a, b = mirror((-1.75, 0.85, 2.5), s), mirror((-1.6, 0.95, 2.05), s)
        d.beam(f"lw{sd}", a, b, 1.14, 1.76, "gl", f"LegUpper{sd}", up=(1, 0, 0), extend=0.05)
    # halb geöffnete, zerschlissene Flügel: Bogen nach oben, Finger fallen nach aussen ab
    S, E, W = (0.75, 0.9, 3.75), (-0.05, 2.2, 5.6), (0.35, 4.0, 6.6)
    tips = [(-0.2, 7.2, 6.4), (-1.6, 6.8, 4.4), (-2.7, 5.2, 3.0), (-2.9, 3.1, 2.7)]
    bat_wing(d, S, E, W, tips, (-1.1, 0.7, 2.9), bone=0.27, sag=0.36, inner_sag=0.3, membrane="gd", membrane2="gd", bone_role="g", finger_role="gdd", claw="bd", th=0.08)
    for sd, s in SIDES:
        for i, t in enumerate(tips):                          # Eiszapfen an den Fingern
            v = norm(vsub(t, W))
            blade(d, f"wz{sd}{i}", mirror(vadd(t, vmul(v, -0.5)), s), mirror(vadd(t, vadd(vmul(v, 0.85), (0, 0, -0.2))), s), 0.4, (0.5, 0, 1), 0.2, "bd", f"WingTip{sd}")
        for i, (a, b, t, j) in enumerate(((S, E, 0.6, "Wing"), (E, W, 0.4, "Wing"))):   # Reif auf dem Arm
            p = mirror(vlerp(a, b, t), s)
            crystal(d, f"wr{sd}{i}", p, (0.1, 0.05 * s, 1), 0.75 - 0.08 * i, 0.3, "bd", f"{j}{sd}", tip_role="gl", cut=0.55)
    # langer schwerer Schwanz, Eiszapfen-Fächer am Ende
    T = smooth([(-2.05, 0, 2.2), (-3.4, 0, 1.6), (-4.8, 0, 0.85), (-6.2, 0, 0.75), (-7.2, 0, 1.4)], 6)
    J = ["Tail1", "Tail1", "Tail2", "Tail3", "Tail3", "Tail4"]
    for i, a in enumerate((0, 2, 3, 5)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[a])
    Q = (1.28, 1.06, 0.86, 0.7, 0.54, 0.4)
    tube(d, "ta", T, [(w, w * 0.95) for w in Q], "g", J)
    for i in range(3):
        crystal(d, f"tk{i}", vadd(vlerp(T[i], T[i + 1], 0.55), (0, 0, Q[i] * 0.42)), (-0.6, 0, 1), 0.85 - 0.08 * i, 0.32, "bd", J[i], tip_role="gl", cut=0.55)
    v = norm(vsub(T[6], T[5]))
    for i, (o, L) in enumerate((((0, 0, 0), 1.7), ((0, 0.7, 0), 1.2), ((0, -0.7, 0), 1.2))):
        u = norm(vadd(v, o))
        blade(d, f"tq{i}", vadd(T[6], vmul(v, -0.2)), vadd(T[6], vmul(u, L)), 0.42, (0, 1, 0) if i in (0, 3) else (0.5, 0, 0.9), 0.24, "bd" if i else "gl", "Tail4")
    return finish(d, keep=160, never=("w", "vc", "vk", "hho", "ta"))

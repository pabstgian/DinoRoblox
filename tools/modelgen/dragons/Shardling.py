"""Shardling – Kristall-Insel, Common, Grösse 2. Sitzendes Drachenbaby mit einem Rücken voller Kristallstacheln.

Erkennungsmerkmal: Kristallstacheln mit leuchtenden türkisen Spitzen den ganzen Rücken hinunter. Sitzt aufrecht wie ein Menschenbaby auf
dem Po, Ärmchen vor dem freien Bauch, Flügel hoch, Schwanz seitlich nach hinten. Rückenstacheln am Gelenk Quills (Splitterschuss).
"""
from dragons._bausteine import *

PAL = palette(
    (0.98, 0.58, 0.72),            # g   Rosa
    light=(0.94, 0.90, 1.0),       # gl  heller Kristall
    dark=(0.84, 0.38, 0.60),       # gd  Himbeer
    darker=(0.50, 0.20, 0.46),     # gdd Beere
    belly=(1.0, 0.94, 0.88),       # b   Creme
    belly_dark=(0.70, 0.74, 1.0),  # bd  Flieder-Kristall
    mouth=(0.93, 0.42, 0.50),
    eye=(0.20, 0.95, 0.90),        # am  Türkis
)


def quill(d, name, a, v, L, w, role, j, tip=0.46, spin=45.0):
    """Spitzer Kristallstachel: lange Pyramide (Basis steckt im Körper) + leuchtende Spitze mit derselben Spitze."""
    u, R0 = norm(v), mmul(rot_to_dir(v), yaw(spin))
    o = mvec(R0, (w / 2, -w / 2, 0))                           # Pyramiden sind CornerWedges: Basis auf die Achse schieben
    d.add(name + "s", "pyramid", (w, w, L), vadd(vadd(a, o), vmul(u, L / 2)), R0, role, j)
    t = w * tip * 1.12
    d.add(name + "p", "pyramid", (t, t, L * tip), vadd(vadd(a, vadd(o, mvec(R0, (0.012, -0.012, 0.01)))), vmul(u, L * (1 - tip / 2))), R0,
          "am", j)


def wing(d, S, W, tips, root, bone, r1, r2, bone_role):
    """Babyflügel mit wenigen Teilen: Arm, Finger, gezackte Haut."""
    for sd, s in SIDES:
        a, w, ro = (mirror(p, s) for p in (S, W, root))
        T = [mirror(p, s) for p in tips]
        jw, jt = d.joint(f"Wing{sd}", "Body", a), d.joint(f"WingTip{sd}", f"Wing{sd}", w)
        d.beam(f"wa{sd}", a, w, bone * 1.5, bone * 1.5, bone_role, jw, extend=bone)
        for i, t in enumerate(T):
            d.beam(f"wf{sd}{i}", w, t, bone * 0.85, bone * 0.85, bone_role, jt, extend=bone * 0.5)
        for i in range(len(T) - 1):
            m = vlerp(vlerp(T[i], T[i + 1], 0.5), w, 0.22)
            tri(d, f"wm{sd}{i}", w, T[i], m, 0.06, r1, jt), tri(d, f"wn{sd}{i}", w, m, T[i + 1], 0.06, r1, jt)
        tri(d, f"wo{sd}", w, T[-1], a, 0.06, r2, jw), tri(d, f"wp{sd}", a, T[-1], ro, 0.06, r2, jw)


def build():
    d = Dino("Shardling", PAL, "Ceratopsian", 0.72)
    c = (-0.2, 0, 1.05)
    d.joint("Body", "Root", c)
    torso(d, [(-0.4, 0, 0.4), (-0.25, 0, 1.0), (0.0, 0, 1.6), (0.2, 0, 2.1)], [(1.25, 1.2), (1.45, 1.4), (1.1, 1.05), (0.7, 0.7)], n=4)
    # Stacheln: zwei Reihen und eine Mittelreihe den Rücken hinunter
    d.joint("Quills", "Body", c)
    for n, (x, y, z, L) in enumerate(((0.0, 0, 2.45, 1.15), (-0.3, 0, 1.95, 1.6), (-0.65, 0, 1.4, 1.75), (-0.75, 0, 0.85, 1.4),
                                      (-0.6, 0.55, 0.95, 1.35), (-0.6, -0.55, 0.95, 1.35))):
        quill(d, f"st{n}", (x + 0.15, y, z), (-1, y * 1.5, (0.95, 0.75, 0.5, 0.3, 0.3, 0.3)[n]), L, 0.52, "gl" if n % 2 else "bd", "Quills")
    wing(d, (0.0, 0.42, 1.85), (-0.05, 1.45, 2.9), [(-0.35, 3.05, 3.85), (-1.0, 3.05, 2.55), (-0.9, 1.9, 1.8)], (-0.35, 0.5, 1.25), 0.15, "bd", "bd", "gd")
    N = [(0.15, 0, 2.0), (0.32, 0, 2.45), (0.5, 0, 2.8)]
    d.joint("Neck", "Body", N[0])
    tube(d, "ne", N, [(0.62, 0.62), (0.54, 0.54)], "g", "Neck", extend=0.18)
    d.beam("nb", (0.47, 0, 1.98), (0.62, 0, 2.5), 0.4, 0.1, "b", "Neck", up=(1, 0, 0))
    k = dhead(d, (0.62, 0, 2.65), pitch(-5), 1.22, parent="Neck", jaw_open=11, skull=(0.85, 0.92, 0.7), snout=(0.78, 0.56, 0.3),
              bridge=0.85, taper=0.7, nose="flat", brow=6, eye=1.35, eye_x=0.2, eye_z=0.5, round_eye=True, upper=2, lower=0,
              tooth=0.09, fang=1.5, jaw=(0.94, 0.15), cheek=False, socket="gdd")
    for sd, s in SIDES:                                        # zwei Kristallhörner, nach hinten gebogen
        k.horn(f"ho{sd}", (-0.12, s * 0.27, 0.6), (-0.75, s * 0.28, 0.9), 1.2, 0.27, 2, -26, (0, 1, 0), "gl", "am", 0.6)
        k.blade(f"oh{sd}", (-0.2, s * 0.4, 0.25), (-0.7, s * 0.85, 0.3), 0.34, (0.3, 0, 1), 0.1, "gd")
    # Hinterbeine seitlich angewinkelt (Sohlen nach vorne), Ärmchen vor der Brust
    for sd, s in SIDES:
        d.joint(f"LegUpper{sd}", "Body", (-0.2, 0.5 * s, 0.6)), d.joint(f"Foot{sd}", f"LegUpper{sd}", (0.75, 1.05 * s, 0.3))
        d.beam(f"th{sd}", (-0.35, 0.5 * s, 0.5), (0.5, 1.0 * s, 0.75), 0.6, 0.72, "g", f"LegUpper{sd}")
        d.beam(f"sh{sd}", (0.45, 1.0 * s, 0.72), (0.72, 1.08 * s, 0.25), 0.4, 0.42, "g", f"LegUpper{sd}", up=(1, 0, 0), extend=0.16)
        d.box(f"fo{sd}", (0.62, 0.48, 0.26), (0.88, 1.1 * s, 0.13), "gd", f"Foot{sd}", rot=yaw(12 * s))
        d.joint(f"FrontUpper{sd}", "Body", (0.2, 0.42 * s, 1.65)), d.joint(f"FrontFoot{sd}", f"FrontUpper{sd}", (0.45, 0.62 * s, 1.2))
        d.beam(f"ar{sd}", (0.1, 0.44 * s, 1.7), (0.42, 0.66 * s, 1.18), 0.3, 0.32, "g", f"FrontUpper{sd}", up=(1, 0, 0), extend=0.12)
        d.beam(f"ha{sd}", (0.42, 0.68 * s, 1.2), (1.08, 0.62 * s, 1.42), 0.25, 0.25, "gd", f"FrontFoot{sd}", extend=0.1)
        for i, y in enumerate((-0.13, 0.13)):
            d.spike(f"cf{sd}{i}", 0.14, 0.26, (1.16, 1.12 * s + y, 0.1), (1, 0.15 * s, -0.1), "w", f"Foot{sd}")
        d.spike(f"ch{sd}", 0.16, 0.24, (1.1, 0.62 * s, 1.42), (1, -0.1 * s, 0.2), "w", f"FrontFoot{sd}")
    # Schwanz nach hinten, Spitze seitlich hoch
    T = [(-0.7, 0, 0.42), (-1.4, 0.05, 0.3), (-2.05, 0.35, 0.3), (-2.5, 0.8, 0.55)]
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2])
    tube(d, "ta", T, [(0.62, 0.55), (0.46, 0.44), (0.32, 0.32)], "g", ["Tail1", "Tail1", "Tail2"])
    for i, v in enumerate(((-0.5, 0.5, 0.9), (-1, 0.1, 0.45), (0.2, 0.9, 0.5))):
        quill(d, f"tk{i}", T[3], v, 0.95 if i == 0 else 0.7, 0.32, "gl", "Tail2")
    quill(d, "tq", (-1.35, 0.03, 0.4), (-0.6, 0, 1), 0.65, 0.34, "bd", "Tail1")
    return finish(d, never=("w", "st", "ho", "tk"))

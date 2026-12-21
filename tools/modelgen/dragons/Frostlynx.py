"""Frostlynx – Eis-Insel, Epic, Grösse 5. Geschmeidiger Schleichdrache mit Klingenschwanz.

Erkennungsmerkmal: tief geduckte Lauerhaltung, langer Schwanz mit aufgestellter Eissichel, grosse angehobene Schwingen mit drei
Fingern (Reifweiss, Spitzen türkis), Sichelhörner nach hinten, Backenbart. Silbergrau mit Schieferflecken.
Gelenke: Neck2, Wing/WingTip L/R, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.76, 0.78, 0.88),            # g   Silbergrau
    light=(0.96, 0.98, 1.0),       # gl  Reifweiss
    dark=(0.38, 0.36, 0.56),       # gd  Schiefer
    darker=(0.18, 0.16, 0.30),     # gdd
    belly=(0.93, 0.93, 0.98),      # b   Bauch
    belly_dark=(0.28, 0.84, 0.90), # bd  Klingeneis türkis
    mouth=(0.94, 0.42, 0.58),
    eye=(0.80, 1.0, 0.30),         # am  Luchsgrün
)


def paw_leg(d, sd, s, names, P, w, pre):
    """Schleichbein: Oberschenkel, Unterschenkel, Mittelfuss, grosse Pfote mit Eissplittern."""
    H, K, A, F = (mirror(p, s) for p in P)
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    fw = (1, 0, 0)
    d.beam(f"{pre}t{sd}", vadd(H, (0, 0, w * 0.2)), K, w, w * 1.45, "g", ju, up=fw, extend=w * 0.3)
    d.beam(f"{pre}s{sd}", K, A, w * 0.62, w * 0.75, "g", jl, up=fw, extend=w * 0.3)
    d.beam(f"{pre}m{sd}", A, F, w * 0.52, w * 0.55, "gd", jf, up=fw, extend=w * 0.2)
    d.box(f"{pre}p{sd}", (w * 1.45, w * 1.25, w * 0.46), vadd(F, (w * 0.35, 0, 0)), "gl", jf)
    for i in range(3):
        d.spike(f"{pre}k{sd}{i}", w * 0.26, w * 0.5, vadd(F, (w * 1.0, (i - 1) * w * 0.38, -w * 0.06)), (1, 0, -0.2), "bd", jf)
    blade(d, f"{pre}e{sd}", vadd(F, (0, w * 0.55 * s, -0.05)), vadd(F, (-w * 0.5, w * 1.15 * s, w * 0.95)), w * 0.55, (0.6, s, 0), 0.12, "bd", jf)


def build():
    d = Dino("Frostlynx", PAL, "Sprawler", 0.7)
    d.joint("Body", "Root", (-0.3, 0, 1.9))
    # geduckt: Schulter und Hüfte hoch, Rücken hängt durch
    d.box("ch", (1.45, 1.2, 1.15), (0.9, 0, 1.9), "g", rot=pitch(-10))
    d.box("wa", (1.8, 0.85, 0.85), (-0.45, 0, 1.85), "g", rot=pitch(-4))
    d.box("hi", (1.35, 1.1, 1.15), (-1.65, 0, 2.05), "g", rot=pitch(-14))
    for i, (x, z, w) in enumerate(((1.2, 1.32, 0.85), (0.62, 1.34, 0.85), (0.02, 1.42, 0.7), (-0.55, 1.45, 0.66), (-1.1, 1.5, 0.7))):
        d.box(f"bp{i}", (0.54, w, 0.18), (x, 0, z), "b")
    for sd, s in SIDES:                                        # Schieferflecken
        for i, (x, z, y, q) in enumerate(((1.1, 2.15, 0.6, 0.42), (0.55, 1.85, 0.6, 0.3), (-0.2, 2.0, 0.43, 0.36), (-0.75, 1.75, 0.43, 0.28), (-1.35, 2.3, 0.55, 0.4))):
            gem(d, f"fl{sd}{i}", (x, y * s, z), (0.3, 0, 1), (0, 1, 0), q, 0.08, "gd")
    for i, (x, z, L) in enumerate(((1.2, 2.45, 0.5), (0.65, 2.45, 0.6), (0.05, 2.25, 0.5), (-0.6, 2.25, 0.5), (-1.25, 2.5, 0.55))):
        blade(d, f"rz{i}", (x + 0.1, 0, z - 0.12), (x - 0.42, 0, z + L), 0.45, (0, 1, 0), 0.16, "bd")
    # Hals flach nach vorne
    N = [(1.4, 0, 2.15), (2.05, 0, 2.6), (2.65, 0, 2.8)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    tube(d, "ne", N, [(0.85, 0.85), (0.7, 0.7)], "g", ["Neck", "Neck2"])
    blade(d, "nz", (2.0, 0, 2.85), (1.5, 0, 3.35), 0.4, (0, 1, 0), 0.14, "bd", "Neck")
    k = dhead(d, (2.85, 0, 2.5), pitch(-7), 1.15, parent="Neck2", jaw_open=15, skull=(0.95, 0.98, 0.7), snout=(0.75, 0.6, 0.38),
              bridge=0.6, taper=0.8, nose="bump", brow=20, eye=1.25, eye_z=0.55, upper=4, lower=3, fang=1.7, tooth=0.13, cheek=False, lip="gd")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.34, 0.6), (-0.85, s * 0.45, 0.62), 1.75, 0.3, 3, 17, (0, -1, 0), "gd", "bd")   # Sichelhörner
        for i, (z, L) in enumerate(((0.34, 0.7), (0.1, 0.8))):   # Backenbart
            k.blade(f"bb{sd}{i}", (0.05, s * 0.46, z), (-0.35, s * (0.55 + L * 0.6), z - 0.35 - 0.12 * i), 0.36, (0.7, s, 0.2), 0.13, "gl")
    # Schwingen: angehoben zum Absprung, tiefe Haut mit drei Fingern, Aussenfeld türkis
    bat_wing(d, (0.85, 0.5, 2.35), (0.55, 1.6, 3.55), (0.75, 2.75, 4.7), [(-0.9, 5.2, 5.75), (-2.8, 5.0, 4.6), (-3.2, 3.5, 3.4)], (-1.15, 0.45, 2.35),
             bone=0.19, sag=0.24, inner_sag=0.2, membrane="bd", membrane2="gl", bone_role="gd", finger_role="gd", claw="gl", th=0.08)
    for p in d.parts:                                          # Innenfeld reifweiss
        if p.name[:3] in ("wmc", "wmd", "wme", "wmf"):
            p.role = "gl"
    # langer Schwanz mit Eissichel
    T = smooth([(-2.15, 0, 2.2), (-3.4, 0, 1.6), (-4.7, 0, 1.4), (-5.8, 0, 1.9), (-6.4, 0, 2.9)], 7)
    for i, a in enumerate((0, 2, 4, 6)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[a])
    js = [f"Tail{i // 2 + 1}" for i in range(7)]
    tube(d, "ta", T, [(0.66 - 0.055 * i, 0.64 - 0.055 * i) for i in range(7)], "g", js)
    for i in (1, 3, 5):
        q = vlerp(T[i], T[i + 1], 0.5)
        r = rot_x_to_dir(vsub(T[i + 1], T[i]))
        d.add(f"tr{i}", "box", (0.26, 0.74 - 0.055 * i, 0.72 - 0.055 * i), q, r, "gd", js[i])
    A = T[7]
    B = [vadd(A, p) for p in ((0.22, 0, -0.1), (0.36, 0, 0.65), (0.18, 0, 1.35), (-0.3, 0, 1.95), (-1.1, 0, 2.4))]    # Aussenbogen
    J = [vadd(A, p) for p in ((-0.3, 0, 0.0), (-0.3, 0, 0.6), (-0.42, 0, 1.1), (-0.68, 0, 1.55))]                      # Schneide
    for i in range(3):
        tri(d, f"si{i}a", B[i], B[i + 1], J[i + 1], 0.2, "bd", "Tail4")
        tri(d, f"si{i}b", B[i], J[i + 1], J[i], 0.2, "gl", "Tail4")
    tri(d, "si3", B[3], B[4], J[3], 0.18, "bd", "Tail4")
    d.box("sk", (0.42, 0.42, 0.42), A, "gdd", "Tail4", rot=pitch(30))
    for sd, s in SIDES:
        paw_leg(d, sd, s, ("LegUpper", "LegLower", "Foot"), ((-1.75, 0.55, 2.0), (-1.05, 0.78, 1.25), (-2.1, 0.8, 0.75), (-1.75, 0.8, 0.16)), 0.62, "l")
        x = 0.22 * s
        paw_leg(d, sd, s, ("FrontUpper", "FrontLower", "FrontFoot"), ((1.05, 0.6, 1.85), (0.7 + x, 0.82, 1.1), (1.25 + x, 0.84, 0.5), (1.45 + x, 0.84, 0.16)), 0.58, "v")
    return finish(d, keep=158, never=("si", "ta", "wm", "wa", "lp", "vp", "lm", "vm"))

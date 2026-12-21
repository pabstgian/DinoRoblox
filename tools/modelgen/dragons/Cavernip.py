"""Cavernip – Kristall-Insel, Rare, Grösse 3. Kleiner Höhlen-Wyvern mit grossen Schwingen, Lauschohren und Kristallfüssen.

Erkennungsmerkmal: rosa Lauschohren unter zwei langen Hörnern und Füsse aus Kristallkrallen. Weite, nach hinten gezogene Flughaut.
Hängt im Spiel gern kopfüber (das Modell steht aufrecht, die Animation dreht es).
Gelenke: EarL/EarR, Wing/WingTip, LegUpper/LegLower/Foot, Neck2, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.58, 0.40, 0.90),            # g   Violett
    light=(0.98, 0.66, 0.84),      # gl  Rosa (Ohren innen, Flughaut)
    dark=(0.34, 0.20, 0.60),       # gd  Dunkelviolett
    darker=(0.20, 0.11, 0.38),     # gdd
    belly=(0.96, 0.90, 1.0),       # b   Brust hell
    belly_dark=(0.90, 0.42, 0.70), # bd  Pink
    mouth=(0.95, 0.45, 0.58),
    eye=(0.35, 1.0, 0.86),         # am  Kristallmint
)


def quill(d, name, a, v, L, w, role, j, spin=45.0):
    """Kristallzapfen als lange Pyramide, Basis mittig auf a."""
    u, R0 = norm(v), mmul(rot_to_dir(v), yaw(spin))
    d.add(name, "pyramid", (w, w, L), vadd(vadd(a, mvec(R0, (w / 2, -w / 2, 0))), vmul(u, L / 2)), R0, role, j)


def build():
    d = Dino("Cavernip", PAL, "Pterosaur", 0.52)
    d.joint("Body", "Root", (-0.1, 0, 2.3))
    # durchgehender schlanker Rumpf: Hüfte, Taille, Brust, Halsansatz
    torso(d, [(-0.6, 0, 1.6), (-0.25, 0, 2.1), (0.2, 0, 2.7), (0.42, 0, 3.25)], [(0.86, 0.84), (0.74, 0.7), (1.08, 1.05), (0.66, 0.68)], n=4)
    N = [(0.38, 0, 3.15), (0.5, 0, 3.7), (0.85, 0, 4.2)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    tube(d, "ne", N, [(0.62, 0.64), (0.52, 0.54)], "g", ["Neck", "Neck2"], extend=0.2)
    for i, j in enumerate(("Neck", "Neck2")):
        f = norm(cross((0, 1, 0), vsub(N[i + 1], N[i])))
        o = vmul(f, 0.33 - 0.05 * i)
        d.beam(f"nb{i}", vadd(N[i], o), vadd(N[i + 1], o), 0.42 - 0.06 * i, 0.1, "b", j, up=f)
    for i, (x, z, j) in enumerate(((0.22, 3.65, "Neck2"), (-0.02, 3.2, "Neck"), (-0.42, 2.7, "Body"), (-0.72, 2.1, "Body"))):
        blade(d, f"rz{i}", (x + 0.08, 0, z), (x - 0.5, 0, z + 0.34), 0.42, (0, 1, 0), 0.13, "am", j)
    k = dhead(d, (0.95, 0, 4.02), pitch(-6), 1.15, parent="Neck2", jaw_open=15, skull=(0.88, 0.88, 0.66), snout=(0.92, 0.54, 0.31),
              bridge=0.75, taper=0.74, nose="bump", brow=14, eye=1.2, eye_x=0.24, eye_z=0.52, upper=3, lower=0, tooth=0.1,
              fang=1.8, jaw=(0.92, 0.17), cheek=False)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.1, s * 0.2, 0.6), (-0.75, s * 0.12, 0.85), 1.75, 0.2, 3, -17, (0, 1, 0), role="b", tip_role="am")
        # Lauschohr: Blatt aus zwei Dreiecken, innen ein kleineres rosa Blatt
        j, a = f"Ear{sd}", k.p((-0.18, s * 0.38, 0.45))
        d.joint(j, "Head", a)
        up = norm((-0.55, 0.95 * s, 0.6))
        out = norm(cross((1, 0.3 * s, 0.25), up))
        out = vmul(out, 1 if out[2] < 0 else -1)
        nr = norm(cross(up, out))
        nr = vmul(nr, 1 if nr[0] > 0 else -1)
        for pre, sc, f, role, th in (("oa", 1.0, 0.0, "gd", 0.13), ("oi", 0.66, 0.06, "gl", 0.1)):
            def E(u, o):
                return vadd(a, vadd(vmul(up, u), vadd(vmul(out, o), vmul(nr, f))))
            B_, I, O, T = E(-0.1 + 0.32 * (1 - sc), 0), E(0.62, -0.34 * sc), E(0.62, 0.34 * sc), E(0.62 + 1.0 * sc, -0.12 * sc)
            tri(d, f"{pre}u{sd}", I, O, B_, th, role, j), tri(d, f"{pre}o{sd}", I, O, T, th, role, j)
    # weite Schwingen, nach hinten gezogen
    bat_wing(d, (0.1, 0.48, 3.0), (-0.45, 1.5, 4.0), (-0.3, 2.6, 4.45), [(-1.3, 5.2, 4.7), (-2.3, 4.9, 3.1), (-2.45, 3.6, 2.0), (-1.9, 2.1, 1.65)],
             (-0.75, 0.36, 1.9), bone=0.17, membrane="gl", membrane2="bd", bone_role="g", finger_role="gd", claw="am", sag=0.2, inner_sag=0.25)
    # kräftige Schenkel, Kristallkrallen
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-0.4, 0.4, 1.7), (-0.1, 0.55, 1.05), (0.0, 0.6, 0.12), 0.58, toes=0, dark="gd")
        for i, y in enumerate((-0.42, 0.0, 0.42)):
            quill(d, f"kf{sd}{i}", (0.16, 0.6 * s + y * 0.32, 0.14), (1, y, -0.12), 0.62, 0.22, "am", f"Foot{sd}")
        quill(d, f"kg{sd}", (-0.05, 0.6 * s, 0.14), (-1, 0, -0.1), 0.4, 0.2, "am", f"Foot{sd}")
    # langer Drachenschwanz mit Pfeilspitze
    T = smooth([(-0.65, 0, 1.55), (-1.4, 0, 1.0), (-2.5, 0, 0.85), (-3.6, 0, 1.6)], 5)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3"]
    for n, i in (("Tail1", 0), ("Tail2", 2), ("Tail3", 4)):
        d.joint(n, {"Tail1": "Body", "Tail2": "Tail1", "Tail3": "Tail2"}[n], T[i])
    tube(d, "ta", T, [(0.6, 0.6), (0.47, 0.47), (0.36, 0.36), (0.27, 0.27), (0.2, 0.2)], "g", J, extend=0.15)
    v = norm(vsub(T[5], T[4]))
    o = cross((0, 1, 0), v)
    for i, e in enumerate((1, -1)):
        tri(d, f"tp{i}", vadd(T[5], vmul(v, -0.2)), vadd(T[5], vmul(v, 1.0)), vadd(T[5], vadd(vmul(o, 0.5 * e), vmul(v, -0.02))), 0.14, "gl" if i else "bd", "Tail3")
    return finish(d, never=("o", "k", "w", "ta", "tp"))

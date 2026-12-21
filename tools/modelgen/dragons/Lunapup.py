"""Lunapup – Kristall-Insel, Common, Grösse 3. Junger Monddrache auf vier Beinen mit leuchtendem Mond-Stirnzeichen.

Erkennungsmerkmal: kleine leuchtende Mondsichel auf der Stirn und eine Leuchtspitze am hochgestellten Schwanz. Erhobener Hals, lange
Schnauze, zwei grosse nach hinten geschwungene Hörner, gezackte Flughaut. Vom Wolfswelpen bleiben nur die kräftigen hellen Tatzen.
"""
from dragons._bausteine import *

PAL = palette(
    (0.66, 0.75, 0.95),            # g   Silberblau
    light=(0.95, 0.96, 1.0),       # gl  Mondweiss (Tatzen, Hörner)
    dark=(0.40, 0.48, 0.80),       # gd  Dämmerblau
    darker=(0.21, 0.25, 0.50),     # gdd Nachtblau
    belly=(1.0, 0.96, 0.86),       # b   Mondcreme
    belly_dark=(0.52, 0.60, 0.95), # bd
    mouth=(0.96, 0.55, 0.68),
    eye=(1.0, 0.84, 0.32),         # am  Mondlicht
)


def sichel(d, name, c, u, v, r, w, a0, a1, n, th, role, j="Body", mat=None):
    """Flache Mondsichel: Aussenradius r, grösste Breite w, Winkel a0..a1 in der Ebene u/v, n Streifen + 2 Spitzen."""
    nr = cross(u, v)
    A = [math.radians(a0 + (a1 - a0) * i / (n + 2)) for i in range(n + 3)]

    def pt(a, q):
        return vadd(c, vadd(vmul(u, q * math.cos(a)), vmul(v, q * math.sin(a))))
    for i in range(1, n + 1):
        q = w * math.sin(math.pi * (i + 0.5) / (n + 2)) ** 0.7
        a, b = pt(A[i], r - q / 2), pt(A[i + 1], r - q / 2)
        e = vmul(norm(vsub(b, a)), q * 0.14)
        plate(d, f"{name}{i}", vsub(a, e), vadd(b, e), q, th, nr, role, j, mat=mat)
    q = w * math.sin(math.pi * 1.5 / (n + 2)) ** 0.7 * 0.95
    for nm, i, t in (("x", 1, 0), ("y", n + 1, n + 2)):
        blade(d, name + nm, pt(A[i], r - q / 2), pt(A[t], r), q, nr, th * 0.95, role, j, mat=mat)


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


def leg(d, sd, s, H, K, A, F, w, names, pre):
    """Kurzes Drachenbein mit wenigen Teilen: Schenkel, Unterschenkel, Tatze, zwei Krallen."""
    H, K, A, F = (mirror(p, s) for p in (H, K, A, F))
    ju, jf = d.joint(f"{names[0]}{sd}", "Body", H), d.joint(f"{names[1]}{sd}", f"{names[0]}{sd}", A)
    d.beam(f"{pre}t{sd}", vadd(H, (0, 0, w * 0.2)), K, w * 0.9, w * 1.1, "g", ju, up=(1, 0, 0), extend=w * 0.1)
    d.beam(f"{pre}s{sd}", K, A, w * 0.62, w * 0.68, "g", ju, up=(1, 0, 0), extend=w * 0.25)
    d.beam(f"{pre}e{sd}", A, F, w * 0.6, w * 0.6, "gl", jf, up=(1, 0, 0), extend=w * 0.1)
    d.box(f"{pre}f{sd}", (w * 1.05, w * 1.0, w * 0.4), vadd(F, (w * 0.2, 0, 0)), "gl", jf)
    for i, y in enumerate((-0.24, 0.24)):
        d.spike(f"{pre}c{sd}{i}", w * 0.27, w * 0.42, vadd(F, (w * 0.68, y * w, -0.03 * w)), (1, 0, -0.2), "gdd", jf)


def build():
    d = Dino("Lunapup", PAL, "Ceratopsian", 0.8)
    d.joint("Body", "Root", (-0.2, 0, 1.4))
    torso(d, [(-1.15, 0, 1.32), (-0.5, 0, 1.36), (0.3, 0, 1.45), (0.8, 0, 1.8)], [(0.86, 0.86), (0.76, 0.74), (1.0, 1.05), (0.7, 0.74)], n=4)
    N = [(0.7, 0, 1.75), (1.12, 0, 2.2), (1.3, 0, 2.75)]
    d.joint("Neck", "Body", N[0])
    tube(d, "ne", N, [(0.64, 0.68), (0.56, 0.58)], "g", "Neck", extend=0.2)
    for i in range(2):
        o = ((0.24, 0, -0.24), (0.3, 0, -0.06))[i]
        d.beam(f"nb{i}", vadd(N[i], o), vadd(N[i + 1], o), 0.42, 0.1, "b", "Neck", up=o)
    k = dhead(d, (1.42, 0, 2.6), pitch(-5), 1.2, parent="Neck", jaw_open=11, skull=(0.85, 0.92, 0.68),
              snout=(0.9, 0.54, 0.3), bridge=0.8, taper=0.7, nose="flat", brow=8, eye=1.3, eye_x=0.2, eye_z=0.48,
              round_eye=True, upper=2, lower=0, tooth=0.09, fang=1.5, jaw=(0.93, 0.16), cheek=False)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.28, 0.58), (-1, s * 0.3, 0.55), 1.4, 0.24, 3, 16, (0, 1, 0), "gl", "gdd")
    up = norm((-0.45, 0, 1))
    sichel(d, "hmo", k.p((0.42, 0, 0.86)), (0, 1, 0), up, 0.36, 0.2, 172, 368, 3, 0.14, "am", "Head")
    wing(d, (0.3, 0.42, 1.95), (-0.05, 1.45, 3.2), [(-0.7, 3.2, 4.1), (-1.75, 3.05, 2.9), (-1.7, 1.75, 2.0)], (-0.85, 0.36, 1.65), 0.15, "bd", "bd", "gdd")
    for sd, s in SIDES:
        leg(d, sd, s, (-0.9, 0.4, 1.2), (-0.55, 0.52, 0.62), (-1.1, 0.54, 0.22), (-0.92, 0.55, -0.18), 0.6, ("LegUpper", "Foot"), "l")
        leg(d, sd, s, (0.42, 0.42, 1.3), (0.12, 0.54, 0.58), (0.46, 0.56, 0.08), (0.48, 0.56, -0.18), 0.54, ("FrontUpper", "FrontFoot"), "v")
    T = smooth([(-1.05, 0, 1.32), (-1.9, 0, 1.0), (-2.75, 0, 1.15), (-3.2, 0, 1.95)], 4)
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2])
    tube(d, "ta", T, [(0.62, 0.62), (0.48, 0.48), (0.36, 0.36), (0.27, 0.27)], "g", ["Tail1", "Tail1", "Tail2", "Tail2"], extend=0.16)
    v = norm(vsub(T[4], T[3]))
    blade(d, "lt", vadd(T[4], vmul(v, 0.05)), vadd(T[4], vmul(v, 1.15)), 0.62, (0, 1, 0), 0.24, "am", "Tail2")
    blade(d, "lu", vadd(T[4], vmul(v, 0.06)), vadd(T[4], vmul(v, -0.4)), 0.62, (0, 1, 0), 0.3, "am", "Tail2")
    for i, (x, z, j) in enumerate(((0.62, 2.25, "Neck"), (0.0, 2.0, "Body"), (-0.7, 1.75, "Body"))):
        blade(d, f"za{i}", (x + 0.08, 0, z - 0.12), (x - 0.36, 0, z + 0.32), 0.42, (0, 1, 0), 0.14, "gdd", j)
    return finish(d)

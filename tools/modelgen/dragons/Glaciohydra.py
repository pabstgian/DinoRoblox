"""Glaciohydra – Hybrid Tempel + Eis, Mythic. Fünfköpfige Eis-Hydra mit Eisflügeln.

Erkennungsmerkmal: fünf schlanke S-Hälse in drei Stufen (Mitte hoch und hinten, innen mittig, aussen tief und vorne), jeder mit Goldband.
Eisweiss mit Jade-Platten und Gold, grosse Flügel aus Eis mit Zapfen am Rand.
Hauptkopf: Neck, Neck2, Neck3, Head, Jaw. Zusatzköpfe H1..H4 (links aussen -> rechts aussen): H1Neck, H1Neck2, H1Head, H1Jaw ...
"""
from dragons._bausteine import *

PAL = palette(
    (0.76, 0.93, 1.0),             # g   Eisweiss
    light=(0.40, 0.82, 1.0),       # gl  Eisblau
    dark=(0.10, 0.62, 0.54),       # gd  Jade
    darker=(0.07, 0.27, 0.36),     # gdd
    belly=(0.70, 0.96, 0.88),      # b   helle Jade
    belly_dark=(1.0, 0.76, 0.22),  # bd  Gold
    mouth=(0.92, 0.36, 0.48),
    eye=(1.0, 0.62, 0.12),
)

#        Kopf (x, y, z), Halswurzel, Bauch nach vorne, Kopfdrehung
NECKS = ((4.2, 3.4, 4.0), (1.1, 0.95, 2.95), 1.1, 26), ((3.4, 1.9, 6.1), (1.0, 0.5, 3.35), 1.5, 12), ((1.9, 0, 8.4), (0.6, 0, 3.5), 1.7, 0)


def build():
    d = Dino("Glaciohydra", PAL, "Sauropod", 0.59)
    d.joint("Body", "Root", (-0.8, 0, 2.5))
    torso(d, [(-2.7, 0, 2.3), (-1.4, 0, 2.45), (0.2, 0, 2.65), (1.15, 0, 3.05)], [(1.6, 1.55), (1.35, 1.3), (2.25, 2.0), (1.9, 1.5)], n=4, belly="b", keel=0.18, shoulder="gd")
    for i, (x, z, L) in enumerate(((-0.75, 3.25, 1.0), (-1.55, 3.1, 0.9), (-2.35, 2.95, 0.75))):
        d.wedge(f"ba{i}", (0.95, 0.26, L + 0.2), (x, 0, z + L / 2 - 0.2), "gd")
    for t0, (hp, p0, bow, yw) in enumerate(NECKS):
        for s in ((1, -1) if hp[1] else (1,)):
            mid = hp[1] == 0
            i = 0 if mid else 1 + t0 if s > 0 else 4 - t0
            J = ("Neck", "Neck2", "Neck3", "Head", "Jaw") if mid else tuple(f"H{i}{x}" for x in ("Neck", "Neck2", "Neck2", "Head", "Jaw"))
            A, H = mirror(p0, s), mirror(hp, s)
            y = H[1] - A[1]
            P = bez(A, vadd(A, (bow * 1.5, y * 0.55, (H[2] - A[2]) * 0.3)), vadd(H, (-1.9, -y * 0.1, -0.1)), H, 5 if mid else 3)
            m = len(P) - 1
            jn = [J[0], J[0], J[1], J[1], J[2]] if mid else [J[0], J[1], J[1]]
            d.joint(J[0], "Body", P[0]), d.joint(J[1], J[0], P[2 if mid else 1])
            if mid:
                d.joint(J[2], J[1], P[4])
            w = 1.15 if mid else 0.95
            for t in range(m):
                q = w * (0.92 - 0.42 * t / (m - 1))
                v = norm(vsub(P[t + 1], P[t]))
                f = norm(vsub((1, 0, -0.2), vmul(v, dot((1, 0, -0.2), v))))
                d.beam(f"n{i}_{t}", P[t], P[t + 1], q, q, "gd" if t == m - 1 else "g", jn[t], up=f, extend=0.2 * q)
                if t < (3 if mid else 2):
                    o = vmul(f, q / 2 + 0.02)
                    d.beam(f"nb{i}_{t}", vadd(P[t], o), vadd(P[t + 1], o), q * 0.62, 0.1, "b", jn[t], up=f)
            v = vsub(P[m], P[m - 1])
            d.add(f"col{i}", "box", (0.24, 0.74 * w, 0.74 * w), vlerp(P[m - 1], P[m], 0.45), rot_x_to_dir(v), "bd", jn[-1])
            k = dhead(d, vadd(P[m], (0.05, 0, -0.16)), rot(yaw(yw * s), pitch(-10)), 1.32 if mid else 1.08, j=J[3], jj=J[4], parent=J[2], pre=f"h{i}",
                      jaw_open=17 if mid else 19, lite=not mid, skull=(0.86, 0.76, 0.6), snout=(1.0, 0.5, 0.32), bridge=0.62, taper=0.74, nose="bump" if mid else None,
                      brow=20, eye=1.15, upper=2 if mid else 1, lower=0, fang=1.3, tooth=0.17, cheek=False, top="gd", lip="gd", under="b", jaw=(0.94, 0.19))
            if mid:                                              # Goldkrone und Eishörner
                k.box("cb", (0.3, 0.9, 0.16), (-0.05, 0, 0.66), "bd")
                for e, (yy, L) in enumerate(((-0.32, 0.55), (0, 0.85), (0.32, 0.55))):
                    k.blade(f"cr{e}", (-0.05, yy, 0.68), (-0.2, yy * 1.5, 0.7 + L), 0.36, (1, 0, 0.2), 0.12, "bd")
            for sd, z in SIDES:
                if mid:
                    k.blade(f"ho{sd}", (-0.12, z * 0.28, 0.48), (-1.55, z * 0.72, 1.18), 0.36, (0, 1, 0), 0.22, "gl")
                else:                                            # ein Keil je Horn, Spitze nach hinten oben
                    k.wedge(f"ho{sd}", (1.15, 0.2, 0.36), (-0.62, z * 0.34, 0.78), "gl", r=rot(yaw(180 - 12 * z), pitch(24)))
    # Eisflügel
    tips = [(-1.6, 7.6, 8.3), (-3.6, 7.2, 5.9), (-4.2, 5.2, 4.1)]
    W = (-0.6, 3.6, 7.0)
    bat_wing(d, (0.0, 0.95, 3.35), (-0.9, 2.2, 5.1), W, tips, (-1.8, 0.7, 2.9), bone=0.27, th=0.1, sag=0.16, inner_sag=0.2, membrane="gl",
             membrane2="g", bone_role="g", finger_role="gd", claw="bd")
    for sd, s in SIDES:                                          # Eiszapfen als Fingerspitzen
        for i, t in enumerate(tips[:2]):
            v = norm(vsub(t, W))
            blade(d, f"wz{sd}{i}", mirror(vsub(t, vmul(v, 0.3)), s), mirror(vadd(t, vmul(v, 1.15)), s), 0.55, mirror((0.6, -0.4, 0.7), s), 0.18, "g", f"WingTip{sd}")
    drake_legs4(d, -2.1, 0.55, 1.0, 2.35, w=1.12, wf=1.0, stance=1.25, nail="bd", claw=0.3, toes=2)
    T = smooth([(-2.9, 0, 2.2), (-4.2, 0, 1.4), (-5.7, 0, 0.9), (-7.1, 0, 1.2), (-8.0, 0, 2.2)], 5)
    J = ["Tail1", "Tail2", "Tail2", "Tail3", "Tail4"]
    for i, t in enumerate((0, 1, 3, 4)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    tube(d, "ta", T, [(1.3, 1.25), (1.08, 1.02), (0.86, 0.8), (0.66, 0.62), (0.46, 0.42)], "g", J, extend=0.16)
    v = norm(vsub(T[5], T[4]))
    for i, (x, L) in enumerate(((0, 1.8), (0.9, 1.2), (-0.9, 1.2))):
        u = norm(vadd(v, vmul((-v[2], 0, v[0]), x)))
        blade(d, f"te{i}", vsub(T[5], vmul(u, 0.15)), vadd(T[5], vmul(u, L)), 0.6, (0, 1, 0), 0.22, "gl", "Tail4")
    return finish(d, keep=160, first=("nb", "tb", "ba", "te", "ltk", "li", "wk", "lto", "vto", "lcl", "vcl"), never=("n", "ta", "tr", "wu", "wf", "wm", "lth", "lsh", "lf", "vtk", "vth", "vsh", "vf") + tuple(f"h{i}{x}" for i in range(5) for x in ("s", "jw", "ey", "ho", "cr", "cb")))

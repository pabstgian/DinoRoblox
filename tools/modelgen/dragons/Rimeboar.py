"""Rimeboar – Eis-Insel, Rare, Grösse 4. Hauer-Drache: bulliger Rammdrache mit zwei grossen Eishauern.

Erkennungsmerkmal: zwei schlanke Eishauer, die aus dem Unterkiefer nach vorne oben wachsen, durchgehender Kamm aus Reifborsten vom Kopf
bis zum Schwanz, grosse Flügel mit Borstenfingern. Breite Brust, stolz gebogener Hals. Rostbraun mit Reif.
Gelenke: Neck2, Wing/WingTip L/R, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.68, 0.38, 0.24),            # g   Rostbraun
    light=(0.92, 0.97, 1.0),       # gl  Reif
    dark=(0.46, 0.24, 0.18),       # gd  Dunkelbraun
    darker=(0.27, 0.14, 0.14),     # gdd
    belly=(0.95, 0.80, 0.60),      # b   Bauch Sand
    belly_dark=(0.50, 0.84, 1.0),  # bd  Hauer-Eis
    mouth=(0.92, 0.38, 0.42),
    eye=(0.45, 1.0, 1.0),
)


def build():
    d = Dino("Rimeboar", PAL, "Ceratopsian", 0.55)
    d.joint("Body", "Root", (-0.2, 0, 2.1))
    torso(d, [(-2.15, 0, 2.0), (-1.0, 0, 2.05), (0.55, 0, 2.35), (1.35, 0, 2.95)], [(1.35, 1.25), (1.2, 1.1), (1.8, 1.75), (1.15, 1.2)], n=5, keel=0.2)
    # Hals: kräftiger Bogen nach vorne oben
    N = smooth([(1.15, 0, 2.75), (2.0, 0, 3.4), (2.6, 0, 4.15), (3.25, 0, 4.5)], 4)
    nj = ["Neck", "Neck", "Neck2", "Neck2"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    tube(d, "ne", N, [(1.12, 1.2), (0.96, 1.02), (0.84, 0.88), (0.78, 0.8)], "g", nj)
    for i in range(3):
        a, b = N[i], N[i + 1]
        x = norm(vsub(b, a))
        o = norm(cross((0, 1, 0), x))
        o = o if o[2] < 0 else vmul(o, -1)
        d.add(f"np{i}", "box", (0.62, 0.78 - 0.07 * i, 0.2), vadd(vlerp(a, b, 0.5), vmul(o, 0.58 - 0.07 * i)), rot_x_to_dir(x), "b", nj[i])
    # Reifkamm
    for i, (x, z, L, j) in enumerate(((2.75, 4.7, 0.75, "Neck2"), (2.1, 4.3, 0.95, "Neck2"), (1.5, 3.75, 1.1, "Neck"), (0.85, 3.25, 1.2, "Body"), (0.1, 2.95, 1.2, "Body"),
                                      (-0.7, 2.65, 1.05, "Body"), (-1.55, 2.5, 0.9, "Body"))):
        blade(d, f"bo{i}", (x + 0.15, 0, z - 0.15), (x - 0.65, 0, z + L), 0.62, (0, 1, 0), 0.26, "gl" if i % 2 == 0 else "bd", j)
    k = dhead(d, (3.45, 0, 4.1), pitch(-9), 1.3, parent="Neck2", jaw_open=15, skull=(0.95, 0.96, 0.72), snout=(1.2, 0.6, 0.38),
              bridge=0.55, taper=0.78, nose="bump", brow=24, eye=1.1, eye_z=0.56, upper=4, lower=0, fang=1.1, tooth=0.13, jaw=(0.93, 0.2),
              cheek=False, top="gd", under="b", lip="gd")
    for sd, s in SIDES:
        A = k.p((0.98, s * 0.27, -0.1), True)                  # Hauer wächst vorne aus dem Unterkiefer
        P = smooth([A, vadd(A, (0.42, 0.34 * s, -0.02)), vadd(A, (0.9, 0.62 * s, 0.35)), vadd(A, (1.1, 0.68 * s, 1.0)), vadd(A, (0.95, 0.55 * s, 1.75))], 5)
        d.box(f"su{sd}", (0.34, 0.3, 0.3), A, "gdd", "Jaw", rot=pitch(-9))
        for i in range(4):
            q = 0.29 - 0.035 * i
            d.beam(f"st{sd}{i}", P[i], P[i + 1], q, q, "bd", "Jaw", extend=q * 0.4)
        blade(d, f"sp{sd}", vlerp(P[4], P[3], 0.12), P[5], 0.18, (0, 1, 0), 0.16, "gl", "Jaw")
        k.horn(f"ho{sd}", (-0.15, s * 0.38, 0.62), (-0.95, s * 0.5, 0.4), 1.45, 0.27, 3, 14, (0, -1, 0), "gdd", "gl")
    # grosse Flügel mit Borstenfingern
    for sd, s in SIDES:
        S, E, W = (0.2, 0.7 * s, 2.95), (-0.45, 1.75 * s, 4.1), (0.05, 2.7 * s, 5.05)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", S), d.joint(jt, jw, E)
        d.beam(f"wa{sd}", S, E, 0.42, 0.46, "g", jw, extend=0.25)
        d.beam(f"wb{sd}", E, W, 0.32, 0.34, "g", jt, extend=0.2)
        T = [mirror(p, s) for p in ((-1.35, 5.1, 5.75), (-2.75, 4.7, 4.2), (-3.0, 3.3, 2.95))]
        n = norm((0.75, -0.45 * s, 0.45))
        for i, t in enumerate(T):
            blade(d, f"wq{sd}{i}", W, vadd(t, vmul(norm(vsub(t, W)), 0.6)), 0.34, n, 0.2, "gl" if i % 2 == 0 else "bd", jt)
        Ro = (-1.45, 0.55 * s, 2.45)
        tri(d, f"wm{sd}0", W, T[0], T[1], 0.09, "b", jt)
        tri(d, f"wm{sd}1", W, T[1], T[2], 0.09, "b", jt)
        tri(d, f"wm{sd}2", W, T[2], E, 0.09, "b", jt)
        tri(d, f"wm{sd}3", E, T[2], Ro, 0.09, "b", jw)
        tri(d, f"wm{sd}4", E, Ro, S, 0.09, "b", jw)
    # langer Schwanz mit Reifpinsel
    T = smooth([(-2.25, 0, 2.0), (-3.4, 0, 1.35), (-4.7, 0, 1.2), (-5.7, 0, 1.75)], 5)
    for i, a in enumerate((0, 2, 4)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[a])
    js = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3"]
    tube(d, "sw", T, [(0.92, 0.88), (0.74, 0.7), (0.58, 0.55), (0.44, 0.42), (0.34, 0.34)], "g", js)
    for i in (1, 2, 3):
        blade(d, f"bs{i}", vadd(T[i], (0.12, 0, 0.18)), vadd(T[i], (-0.45, 0, 0.95 - 0.08 * i)), 0.48, (0, 1, 0), 0.2, "gl" if i % 2 else "bd", js[i])
    v = norm(vsub(T[5], T[4]))
    for i, (a, L) in enumerate(((0, 1.35), (0.55, 1.05), (-0.55, 1.05))):
        blade(d, f"sq{i}", vadd(T[5], vmul(v, -0.15)), vadd(T[5], vmul(norm(vadd(v, (a * v[2], 0, -a * v[0]))), L)), 0.44, (0, 1, 0), 0.22, "gl" if i else "bd", "Tail3")
    drake_legs4(d, -1.7, 0.85, 0.72, 1.95, 0.82, wf=0.9, toes=2, claw=0.32, dark="gdd")
    return finish(d)

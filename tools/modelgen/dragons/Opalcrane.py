"""Opalcrane – Hybrid Eis + Kristall, Epic, Grösse 5. Eleganter Kranich-Drache mit Opalfächern.

Haltung wie beim Kranichtanz: Körper waagrecht, Hals nach vorne geschwungen, Schwingen hoch über dem Rücken.

Erkennungsmerkmal: zwei hoch geöffnete Fächerschwingen aus breiten Opalblättern (weiss, rosa, türkis, flieder) an einem klaren
Armknochen. Langer S-Hals mit Verlauf Flieder -> Rosa -> Eisweiss, zwei schlanke gerade Hörner. Gelenke: Neck, Neck2, Neck3, Wing/WingTip L/R, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.82, 0.72, 1.0),             # g   helles Flieder
    light=(0.40, 0.88, 0.90),      # gl  Eistürkis
    dark=(0.62, 0.44, 0.94),       # gd  Violett
    darker=(0.36, 0.27, 0.64),     # gdd Amethyst
    belly=(0.92, 0.98, 1.0),       # b   Eisweiss
    belly_dark=(1.0, 0.60, 0.82),  # bd  Rosa
    mouth=(0.96, 0.44, 0.56),
    eye=(1.0, 0.86, 0.42),         # am  Opalfeuer
)


def build():
    d = Dino("Opalcrane", PAL, "Avian", 0.56)
    d.joint("Body", "Root", (-0.1, 0, 2.9))
    torso(d, [(-1.6, 0, 2.8), (-0.6, 0, 2.75), (0.75, 0, 3.0), (1.5, 0, 3.45)], [(0.95, 0.95), (0.85, 0.82), (1.3, 1.3), (0.78, 0.8)], n=4, belly="b", belly2="b")
    # langer S-Hals: Flieder -> Rosa -> Eisweiss
    N = smooth([(1.3, 0, 3.3), (2.35, 0, 3.7), (2.85, 0, 4.6), (2.75, 0, 5.6), (3.15, 0, 6.5), (4.0, 0, 6.8)], 6)
    J = ["Neck", "Neck", "Neck2", "Neck2", "Neck3", "Neck3"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2]), d.joint("Neck3", "Neck2", N[4])
    Z = (0.76, 0.64, 0.56, 0.52, 0.5, 0.48)
    for i in range(6):
        a, b, w = N[i], N[i + 1], Z[i]
        d.beam(f"ne{i}", a, b, w * 0.94, w, ("g", "g", "bd", "bd", "b", "b")[i], J[i], up=(-1, 0, 0.3), extend=0.3 * w)
        f = norm(cross((0, 1, 0), vsub(b, a)))
        o = vmul(f, w * 0.5)
        d.beam(f"nb{i}", vadd(a, o), vadd(b, o), w * 0.6, 0.12, "b", J[i], up=f, extend=0.03)
        if i % 2 == 0:
            c = vadd(vlerp(a, b, 0.5), vmul(o, -0.85))
            blade(d, f"nz{i}", c, vadd(c, vadd(vmul(f, -0.5), vmul(norm(vsub(b, a)), -0.4))), 0.5, (0, 1, 0), 0.13, "gd", J[i])
    k = dhead(d, (4.15, 0, 6.6), pitch(-10), 1.15, parent="Neck3", jaw_open=15, skull=(0.9, 0.78, 0.62), snout=(1.2, 0.5, 0.32), bridge=0.65, taper=0.72,
              nose="bump", brow=16, eye=1.2, eye_z=0.55, upper=3, lower=0, fang=1.3, tooth=0.13, jaw=(0.94, 0.18), main="b", top="gl", lip="gd", under="bd", cheek=False)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.22, 0.56), (-0.8, s * 0.3, 0.85), 2.0, 0.2, 3, -5, (0, 1, 0), "gdd", "bd", taper=0.4)
        k.blade(f"oh{sd}", (-0.2, s * 0.34, 0.3), (-1.05, s * 0.75, 0.05), 0.36, (0.3, 0, 1), 0.09, "bd")
    # Fächerschwingen
    S, E, W, Ro = (0.7, 0.6, 3.4), (-0.2, 1.3, 4.7), (0.2, 2.0, 5.9), (-1.2, 0.45, 3.1)
    m0 = norm((-0.5, 0.45, 0.85))                              # Mitte des Fächers: steil nach oben
    u0 = norm(vsub((0.8, 0.45, 0.2), vmul(m0, dot((0.8, 0.45, 0.2), m0))))
    A, L = (50, 24, -2, -28, -56, -86), (4.0, 4.5, 4.6, 4.3, 3.7, 3.1)
    IN, OUT = ("gl", "b", "gl", "b", "gl"), ("bd", "gd", "bd", "gd", "bd")
    U = [vadd(vmul(m0, math.cos(math.radians(a))), vmul(u0, math.sin(math.radians(a)))) for a in A]
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        q = [mirror(p, s) for p in (S, E, W, Ro)]
        d.joint(jw, "Body", q[0]), d.joint(jt, jw, q[2])
        d.beam(f"wa{sd}", q[0], q[1], 0.42, 0.42, "g", jw, extend=0.2)
        d.beam(f"wb{sd}", q[1], q[2], 0.34, 0.34, "g", jw, extend=0.15)
        d.box(f"wk{sd}", (0.44, 0.44, 0.44), q[2], "gdd", jt, rot=mmul(roll(45), pitch(35)))
        T = [vadd(W, vmul(u, l * 0.7)) for u, l in zip(U, L)]
        for i, u in enumerate(U):
            d.beam(f"wr{sd}{i}", q[2], mirror(vadd(W, vmul(u, L[i] * 0.74)), s), 0.14, 0.14, "gdd", jt)
        for i in range(5):                                      # Opalblatt: Innenfeld + zugespitzte Kristallkante
            a, b = T[i], T[i + 1]
            tri(d, f"wm{sd}{i}", q[2], mirror(a, s), mirror(b, s), 0.08, IN[i], jt)
            e = vadd(W, vmul(norm(vadd(U[i], U[i + 1])), (L[i] + L[i + 1]) * 0.56))
            tri(d, f"wt{sd}{i}", mirror(a, s), mirror(b, s), mirror(e, s), 0.1, OUT[i], jt)
        e = T[5]
        m = vlerp(vlerp(e, Ro, 0.5), E, 0.15)
        for nm, (a, b, c) in dict(wi=(W, e, E), wj=(E, e, m), wl=(E, m, Ro), wn=(E, Ro, S)).items():
            tri(d, nm + sd, mirror(a, s), mirror(b, s), mirror(c, s), 0.07, "gd", jw)
    for sd, s in SIDES:                                        # kräftige, kürzere Beine
        drake_leg(d, sd, s, (-0.55, 0.52, 2.6), (-0.2, 0.68, 1.45), (0.0, 0.72, 0.15), 0.82, main="g", dark="gl", nail="gdd", claw=0.34, foot=1.15, scale="gd")
    # Drachenschwanz mit drei Opalklingen
    T = smooth([(-1.7, 0, 2.8), (-3.0, 0, 2.55), (-4.3, 0, 2.7), (-5.4, 0, 3.6)], 5)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3"]
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2]), d.joint("Tail3", "Tail2", T[4])
    for i, (w, r) in enumerate(((0.76, "g"), (0.6, "g"), (0.46, "g"), (0.35, "gl"), (0.27, "gl"))):
        d.beam(f"ta{i}", T[i], T[i + 1], w, w, r, J[i], extend=0.25 * w)
    for i, (x, z, j) in enumerate(((0.45, 3.68, "Body"), (-0.6, 3.2, "Body"), (T[1][0], T[1][2] + 0.3, "Tail1"))):
        blade(d, f"tz{i}", (x + 0.15, 0, z - 0.2), (x - 0.4, 0, z + 0.45), 0.5, (0, 1, 0), 0.14, "gd", j)
    v = norm(vsub(T[5], T[4]))
    for i, (y, z, l, r) in enumerate(((0, 0.25, 2.0, "gl"), (0.6, -0.1, 1.7, "bd"), (-0.6, -0.1, 1.7, "bd"))):
        w = norm(vadd(v, (0, y, z)))
        m = vadd(T[5], vmul(w, l * 0.5))
        n = norm((0.3, 0.6 if y >= 0 else -0.6, 1))
        blade(d, f"tf{i}", m, vadd(T[5], vmul(w, -0.2)), 0.56, n, 0.12, r, "Tail3")
        blade(d, f"tg{i}", vadd(m, vmul(w, -0.01)), vadd(T[5], vmul(w, l)), 0.56, n, 0.12, "gd", "Tail3")
    for p in d.parts:                                          # Fliederband über Rücken und Kiel
        if p.name[:2] == "tk":
            p.role = "gd"
    d.parts = [p for p in d.parts if p.name not in ("hshL", "hshR", "hbrt", "hto")]
    return finish(d, keep=158, never=("wr", "wm", "wt", "ne", "wi", "wj", "wl", "wn", "ho", "ta", "tf", "tg"))

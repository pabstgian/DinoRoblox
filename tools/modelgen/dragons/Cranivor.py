"""Cranivor – Eis-Insel, Epic, Grösse 5. Eleganter Wyvern mit Fächerschwingen.

Erkennungsmerkmal: jeder Flügel öffnet sich vom Handgelenk wie ein Kampffächer: sechs Strahlen, wechselnd weisse und eisblaue
Felder, dunkles Frostband und spitze nachtblaue Klingen am Rand. S-Hals, roter Scheitelkamm. Gelenke: Neck2, Neck3, WingTip L/R.
"""
from dragons._bausteine import *

PAL = palette(
    (0.94, 0.96, 1.0),             # g   Schneeweiss
    light=(0.58, 0.82, 1.0),       # gl  Eisblau
    dark=(0.17, 0.26, 0.56),       # gd  Nachtblau
    darker=(0.09, 0.13, 0.32),     # gdd
    belly=(0.80, 0.88, 0.97),      # b   Bauch
    belly_dark=(0.90, 0.16, 0.24), # bd  Kranichrot
    mouth=(0.92, 0.40, 0.48),
    eye=(1.0, 0.80, 0.22),
)


def build():
    d = Dino("Cranivor", PAL, "Avian", 0.62)
    d.joint("Body", "Root", (-0.1, 0, 2.7))
    torso(d, [(-1.35, 0, 2.45), (-0.55, 0, 2.55), (0.6, 0, 3.0), (1.2, 0, 3.7)], [(1.0, 1.0), (0.85, 0.82), (1.4, 1.35), (0.8, 0.82)], n=5, belly="b", belly2="b")
    # S-Hals mit Bauchplatten und Zacken
    N = smooth([(1.0, 0, 3.4), (1.65, 0, 4.1), (1.6, 0, 4.95), (1.55, 0, 5.6), (2.1, 0, 6.25)], 5)
    nj = ["Neck", "Neck", "Neck2", "Neck2", "Neck3"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2]), d.joint("Neck3", "Neck2", N[4])
    Z = (0.8, 0.68, 0.6, 0.54, 0.52)
    for i in range(5):
        a, b, w = N[i], N[i + 1], Z[i]
        d.beam(f"ne{i}", a, b, w * 0.94, w, "g", nj[i], up=(-1, 0, 0.3), extend=0.3 * w)
        f = norm(cross((0, 1, 0), vsub(b, a)))                 # nach vorne
        o = vmul(f, w * 0.5)
        d.beam(f"nb{i}", vadd(a, o), vadd(b, o), w * 0.62, 0.13, "b", nj[i], up=f, extend=0.03)
        c = vadd(vlerp(a, b, 0.5), vmul(o, -0.85))
        blade(d, f"nz{i}", c, vadd(c, vadd(vmul(f, -0.5), vmul(norm(vsub(b, a)), -0.35))), 0.48, (0, 1, 0), 0.13, "gl" if i % 2 else "gd", nj[i])
    # Kopf: kräftige Drachenschnauze mit Nüstern, roter Scheitelkamm
    k = dhead(d, (2.3, 0, 6.0), pitch(-8), 1.2, parent="Neck3", jaw_open=15, skull=(0.9, 0.82, 0.64), snout=(1.1, 0.52, 0.35),
              bridge=0.7, taper=0.76, nose="bump", brow=20, eye=1.15, eye_z=0.55, upper=5, lower=3, fang=1.4, tooth=0.13, jaw=(0.94, 0.18),
              top="gd", lip="gd")
    for i, (x, L) in enumerate(((0.32, 0.55), (0.08, 0.8), (-0.18, 0.7))):       # roter Scheitelkamm
        k.blade(f"rk{i}", (x, 0, 0.58), (x - 0.55, 0, 0.6 + L), 0.4, (0, 1, 0), 0.18, "bd")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.18, s * 0.28, 0.5), (-1, s * 0.35, 0.25), 1.5, 0.21, 3, 13, (0, -1, 0), "gd", "gl")
        k.blade(f"oh{sd}", (-0.15, s * 0.36, 0.3), (-0.8, s * 0.8, 0.05), 0.36, (0.3, 0, 1), 0.09, "bd")
    # Fächerschwingen: Arm, dann sechs Strahlen vom Handgelenk, Fläche nach hinten gekippt
    S0, E0, W0, R0 = (0.75, 0.6, 3.55), (0.15, 1.5, 4.7), (0.55, 2.4, 5.7), (-0.95, 0.5, 2.95)
    u1, u2 = norm((-0.35, 0.72, 0.62)), (-0.85, 0.1, -0.55)
    u2 = norm(vsub(u2, vmul(u1, dot(u2, u1))))
    n0 = norm(cross(u2, u1))
    n0 = n0 if n0[0] > 0 else vmul(n0, -1)
    A, L = (-14, 9, 32, 55, 78, 101), (3.5, 3.6, 3.45, 3.2, 2.95, 2.75)
    for sd, s in SIDES:
        S, E, W, Ro, n = (mirror(p, s) for p in (S0, E0, W0, R0, n0))
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", S), d.joint(jt, jw, W)
        d.beam(f"wa{sd}", S, E, 0.36, 0.36, "g", jw, extend=0.2)
        d.beam(f"wb{sd}", E, W, 0.29, 0.29, "g", jw, extend=0.15)
        d.box(f"wk{sd}", (0.4, 0.4, 0.4), W, "bd", jt, rot=mmul(roll(45), pitch(35)))
        U = [mirror(vadd(vmul(u1, math.cos(math.radians(a))), vmul(u2, math.sin(math.radians(a)))), s) for a in A]
        T = [vadd(W, vmul(u, q)) for u, q in zip(U, L)]
        for i, t in enumerate(T):
            d.beam(f"wr{sd}{i}", W, t, 0.13, 0.13, "gdd", jt)
        for i in range(5):
            a, b = vlerp(W, T[i], 0.82), vlerp(W, T[i + 1], 0.82)
            tri(d, f"wm{sd}{i}", W, a, b, 0.07, "gl" if i % 2 else "g", jt)
            m = vlerp(a, b, 0.5)                               # spitze Randklinge, lehnt zum vorderen Strahl
            tri(d, f"wt{sd}{i}", vlerp(m, a, 1.0), vlerp(m, b, 1.0), vadd(W, vmul(norm(vsub(vlerp(a, b, 0.3), W)), L[i] * 1.16)), 0.09, "gd", jt)
            d.beam(f"wg{sd}{i}", vadd(vlerp(W, T[i], 0.56), vmul(n, 0.03)), vadd(vlerp(W, T[i + 1], 0.56), vmul(n, 0.03)), 0.16, 0.11, "gd", jt, up=n)
        e = vlerp(W, T[5], 0.82)                               # Haut vom letzten Strahl bis zum Rumpf
        m = vlerp(vlerp(e, Ro, 0.5), E, 0.18)
        tri(d, f"wi{sd}", W, e, E, 0.07, "gl", jw), tri(d, f"wj{sd}", E, e, m, 0.07, "gl", jw)
        tri(d, f"wl{sd}", E, m, Ro, 0.07, "gl", jw), tri(d, f"wn{sd}", E, Ro, S, 0.07, "gl", jw)
    for sd, s in SIDES:                                        # kräftige Wyvernbeine
        drake_leg(d, sd, s, (-0.75, 0.55, 2.35), (-0.45, 0.72, 1.35), (-0.55, 0.78, 0.16), 0.86, dark="gd", nail="w", claw=0.32, foot=1.15)
    # langer Schwanz mit Fächerspitze
    T = smooth([(-1.5, 0, 2.45), (-2.7, 0, 2.0), (-4.0, 0, 1.9), (-5.1, 0, 2.7)], 5)
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2]), d.joint("Tail3", "Tail2", T[4])
    js = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3"]
    tube(d, "ta", T, [(0.78, 0.78), (0.6, 0.6), (0.46, 0.46), (0.34, 0.34), (0.25, 0.25)], "g", js)
    for i, (x, z, j) in enumerate(((0.2, 3.35, "Body"), (-0.6, 3.0, "Body"), (T[1][0], T[1][2] + 0.32, "Tail1"), (T[2][0], T[2][2] + 0.25, "Tail2"))):
        blade(d, f"tz{i}", (x + 0.15, 0, z - 0.15), (x - 0.38, 0, z + 0.48), 0.48, (0, 1, 0), 0.14, "gl" if i % 2 else "gd", j)
    v = norm(vsub(T[5], T[4]))
    q = (-v[2], 0, v[0])
    for i, y in enumerate((0, 0.62, -0.62)):                   # drei spitze Fächerklingen
        w = norm(vadd(v, vmul(q, y)))
        Lf = 1.9 if i == 0 else 1.5
        m = vadd(T[5], vmul(w, Lf * 0.42))
        blade(d, f"tf{i}", m, vadd(T[5], vmul(w, -0.15)), 0.62, (0, 1, 0), 0.14, "gl" if i == 0 else "gd", "Tail3")
        blade(d, f"tg{i}", vadd(m, vmul(w, -0.01)), vadd(T[5], vmul(w, Lf)), 0.62, (0, 1, 0), 0.14, "gl" if i == 0 else "gd", "Tail3")
    return finish(d, keep=158, never=("wr", "wm", "ne", "wi", "wj", "wl", "wn"))

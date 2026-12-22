"""XmasDragonSnow – Drachen-Weihnachtsei, Epic. Wuchtiger Schneemann-Drache aus Schneekugeln.

Erkennungsmerkmal: Rumpf, Hals und Schwanz aus Schneekugeln, Zylinder mit Stechpalme, Rübennase als Nasenhorn, flatternder
rot-grüner Schal und Flügel, deren Knochen Äste sind: darin spannt Schnee mit Eisrand.
"""
from dragons._weihnacht import *

PAL = palette(
    (0.96, 0.98, 1.0),             # g   Schnee
    light=(0.80, 0.91, 1.0),       # gl  Schnee im Schatten
    dark=(0.56, 0.76, 0.96),       # gd  Eisblau
    darker=(0.09, 0.10, 0.14),     # gdd Kohle
    belly=(0.70, 0.93, 1.0),       # b   Eis hell
    belly_dark=(0.34, 0.62, 0.94), # bd  Eis tief
    eye=(1.0, 0.72, 0.16),         # am  Laternengelb
)


def build():
    d = Dino("XmasDragonSnow", PAL, "Sauropod", 0.43)
    zubehoer(d, "hr", "hw", "hk", "hy", "hg", "hb", "ho")
    d.joint("Body", "Root", (-0.2, 0, 3.3))
    schneekugel(d, "bh", (-1.55, 0, 2.95), 1.45, "g", "Body")               # Hüftkugel, Brustkugel
    schneekugel(d, "bb", (0.75, 0, 3.75), 1.8, "g", "Body")
    d.beam("bm", (-1.4, 0, 3.0), (0.5, 0, 3.6), 1.9, 1.9, "gl", "Body")
    for i, (x, z, r) in enumerate(((2.45, 4.35, 0.3), (2.62, 3.55, 0.3), (2.3, 2.75, 0.3))):    # Kohleknöpfe
        d.box(f"ko{i}", (0.34, 0.46, 0.46), (x, 0, z), "gdd", "Body", rot=mmul(pitch(-14 + 18 * i), roll(20 * i)))
    N = [(1.35, 0, 5.35), (1.95, 0, 6.35), (2.25, 0, 7.35)]
    d.joint("Neck", "Body", (1.1, 0, 4.9))
    d.joint("Neck2", "Neck", (1.75, 0, 6.0))
    schneekugel(d, "n0", N[0], 1.0, "g", "Neck")
    schneekugel(d, "n1", N[1], 0.86, "g", "Neck2")
    d.beam("n2", N[1], (2.55, 0, 7.75), 0.95, 0.95, "gl", "Neck2", extend=0.3)
    k = dhead(d, (2.75, 0, 7.6), pitch(-5), 2.0, parent="Neck2", jaw_open=15, skull=(1.0, 1.0, 0.74), snout=(0.86, 0.68, 0.38), bridge=0.55,
              taper=0.82, nose=None, brow=16, eye=1.2, upper=2, lower=2, fang=1.0, main="g", top="gl", lip="gd", under="b", cheek=False)
    R0 = [k.p((1.28 + x, 0, 0.36 + 0.17 * x)) for x in (0, 0.38, 0.76, 1.14)]            # Rübennase
    for i, w in enumerate((0.36, 0.28, 0.2)):
        d.beam(f"hrn{i}", R0[i], R0[i + 1], w * 2, w * 2, "ho", "Head", extend=0.06)
    d.spike("hrt", 0.28, 0.75, R0[3], vsub(R0[3], R0[2]), "ho", "Head")
    # Zylinder mit Band und Stechpalme
    k.box("zk", (1.24, 1.24, 0.12), (0.06, 0, 0.82), "hk", r=pitch(5))
    k.box("zh", (0.84, 0.84, 0.86), (0.02, 0, 1.28), "hk", r=pitch(5))
    k.box("zo", (0.96, 0.96, 0.12), (-0.02, 0, 1.73), "hk", r=pitch(5))
    k.box("zb", (0.88, 0.88, 0.2), (0.05, 0, 0.98), "hr", r=pitch(5))
    k.box("zs", (0.06, 0.3, 0.26), (0.49, 0, 1.0), "hy", r=pitch(5))
    for sd, s in SIDES:
        k.blade(f"sp{sd}", (0.3, 0.44 * s, 1.0), (0.05, 0.62 * s, 1.5), 0.32, (0.3, s, 0.2), 0.1, "hg")
        k.blade(f"sq{sd}", (0.3, 0.44 * s, 1.02), (0.72, 0.6 * s, 1.32), 0.3, (0.3, s, 0.2), 0.1, "hg")
        kugel(d, f"hbe{sd}", k.p((0.33, 0.5 * s, 1.02)), 0.17, "hr", "Head")
        # Ast-Geweih
        P = [k.p(q) for q in ((-0.34, 0.42 * s, 0.5), (-0.72, 0.86 * s, 0.85), (-0.88, 1.2 * s, 1.4))]
        d.beam(f"ga{sd}", P[0], P[1], 0.2, 0.2, "hb", "Head", extend=0.1), d.beam(f"gb{sd}", P[1], P[2], 0.15, 0.15, "hb", "Head", extend=0.05)
        d.beam(f"gc{sd}", P[1], k.p((-1.25, 1.12 * s, 0.98)), 0.12, 0.12, "hb", "Head"), d.beam(f"gd{sd}", vlerp(P[1], P[2], 0.5), k.p((-0.45, 1.3 * s, 1.35)), 0.11, 0.11, "hb", "Head")
    # Schal: Ring und zwei wehende Enden
    c = (1.62, 0, 5.9)
    ax = vsub(N[1], N[0])
    ring(d, "sr", c, ax, 1.02, 0.62, 0.34, ("hr", "hg"), "Neck2", n=10)
    for sd, s in SIDES:
        P = smooth([vadd(c, (0.62, 0.72 * s, -0.35)), vadd(c, (0.95, 1.5 * s, -1.0)), vadd(c, (0.45, 2.05 * s, -1.9)), vadd(c, (-0.35, 2.75 * s, -2.35))], 4)
        for i in range(4):
            plate(d, f"se{sd}{i}", P[i], vadd(P[i + 1], vmul(norm(vsub(P[i + 1], P[i])), 0.08)), 0.78, 0.2, (1, 0.45 * s, 0.35), ("hr", "hg")[i % 2], "Neck2")
        for i in range(3):
            q = vadd(P[4], (0.0, 0.12 * (i - 1) * s, 0.26 * (i - 1)))
            d.beam(f"sf{sd}{i}", q, vadd(q, vmul(norm(vsub(P[4], P[3])), 0.45)), 0.09, 0.09, "hw", "Neck2", lod=LOD_DETAIL)

    # Ast-Flügel
    def rand(sd, i, Q, a, b, n, o, e, j):
        for q, (t0, t1, L) in enumerate(((0.0, 0.36, 1.0), (0.33, 0.68, 1.35), (0.65, 1.0, 0.9))):     # Eiszapfen am Rand
            p0, p1 = vadd(vlerp(a, b, t0), vmul(o, -0.35)), vadd(vlerp(a, b, t1), vmul(o, -0.35))
            tri(d, f"wz{sd}{i}{q}", p0, p1, vadd(vlerp(p0, p1, 0.5), vadd(vmul(o, L), (0, 0, -0.55))), 0.16, "b" if q % 2 else "bd", j)
        c = vlerp(Q, vlerp(a, b, 0.5), 0.62)                        # Schneeflocke im Feld
        x, y = e, cross(n, e)
        for q in range(3):
            v = vadd(vmul(x, math.cos(math.pi * q / 3)), vmul(y, math.sin(math.pi * q / 3)))
            plate(d, f"wo{sd}{i}{q}", vadd(c, vmul(v, -0.62)), vadd(c, vmul(v, 0.62)), 0.15, 0.24 + 0.02 * q, n, "bd", j)
        for q, (t, g, L) in enumerate(((0.38, 1, 0.75), (0.62, -1, 0.9))):   # kleine Zweige an den Ästen
            p = vlerp(Q, a, t)
            u = norm(vsub(a, Q))
            w = vadd(vmul(u, 0.8), vmul(norm(vsub(vlerp(a, b, 0.5), p)), 0.6 * g))
            d.beam(f"wy{sd}{i}{q}", p, vadd(p, vmul(norm(w), L)), 0.12, 0.2, "hb", j, up=n, lod=LOD_DETAIL)
        kugel(d, f"we{sd}{i}", vlerp(Q, a, 0.96), 0.27, "g", j)      # Schnee auf den Astspitzen
        kugel(d, f"wd{sd}{i}", vadd(vlerp(Q, a, 0.5), (0, 0, 0.1)), 0.2, "g", j, LOD_DETAIL)

    def knob(sd, s, W, j):
        kugel(d, f"wk{sd}", W, 0.55, "g", j)
    F = [(-0.1, 6.7, 10.6), (-2.3, 7.8, 8.7), (-3.6, 7.2, 6.5), (-3.8, 5.3, 4.9)]
    fluegel(d, (0.5, 1.2, 4.9), (-0.5, 2.8, 6.8), (0.3, 4.4, 8.3), (-1.8, 1.0, 3.8), F, arm=0.36, finger=0.2, bone="hb", haut=("g", "gl"), innen="gd",
            th=0.14, knob=knob, rand=rand)
    for sd, s in SIDES:                                            # Schneehaube und Eiszapfen am Flügelarm
        A, B, G = mirror((0.5, 1.2, 4.9), s), mirror((-0.5, 2.8, 6.8), s), mirror((0.3, 4.4, 8.3), s)
        for i, (p, q) in enumerate(((vlerp(A, B, 0.45), vlerp(A, B, 0.95)), (vlerp(B, G, 0.12), vlerp(B, G, 0.72)))):
            d.beam(f"wh{sd}{i}", vadd(p, (0, 0, 0.24)), vadd(q, (0, 0, 0.24)), 0.46, 0.22, "g", f"Wing{sd}")
        F3, R3 = mirror(F[3], s), mirror((-1.8, 1.0, 3.8), s)         # grosse Schneeflocke auf dem inneren Feld
        n = norm(cross(vsub(F3, B), vsub(R3, B)))
        x = norm(vsub(F3, B))
        y = cross(n, x)
        c = vlerp(R3, vlerp(B, F3, 0.5), 0.62)
        for i in range(3):
            v = vadd(vmul(x, math.cos(math.pi * i / 3)), vmul(y, math.sin(math.pi * i / 3)))
            plate(d, f"wq{sd}{i}", vadd(c, vmul(v, -0.85)), vadd(c, vmul(v, 0.85)), 0.18, 0.26 + 0.02 * i, n, "bd", f"Wing{sd}")
        for i, (p, L) in enumerate(((vlerp(A, B, 0.6), 0.75), (vlerp(A, B, 0.9), 1.05), (vlerp(B, G, 0.35), 0.85), (vlerp(B, G, 0.7), 0.6))):
            d.spike(f"wc{sd}{i}", 0.2, L, vadd(p, (0.12, 0, -0.1)), (0, 0, -1), "b", f"Wing{sd}")
    drake_legs4(d, -1.65, 0.85, 1.05, 2.85, w=1.45, wf=1.3, dark="gl", nail="gdd", claw=0.28, toes=2)
    # Schwanz aus kleiner werdenden Schneekugeln, Spitze Eiszapfen-Stern
    T = smooth([(-2.6, 0, 2.6), (-4.2, 0, 2.0), (-5.9, 0, 2.1), (-7.2, 0, 3.3)], 4)
    last = "Body"
    for i, r in enumerate((1.05, 0.88, 0.72, 0.56)):
        c = vlerp(T[i], T[i + 1], 0.45)
        d.joint(f"Tail{i + 1}", last, T[i])
        last = f"Tail{i + 1}"
        schneekugel(d, f"ta{i}", c, r, "g" if i % 2 == 0 else "gl", last)
        blade(d, f"tz{i}", vadd(c, (0, 0, r * 0.7)), vadd(c, (-0.5, 0, r + 0.85 - 0.1 * i)), 0.75 - 0.08 * i, (0, 1, 0), 0.2, "b", last)
    for i, (v, L) in enumerate((((-0.2, 0, 1), 1.9), ((-0.8, 0, 0.75), 2.2), ((-1, 0, 0.0), 1.7))):
        blade(d, f"tf{i}", vadd(T[4], (0.25, 0, -0.25)), vadd(T[4], vmul(norm(v), L)), 0.62, (0, 1, 0), 0.24, ("bd", "b", "bd")[i], "Tail4")
    for i, (x, z, L) in enumerate(((0.55, 5.45, 1.5), (-0.5, 5.0, 1.35), (-1.6, 4.35, 1.2))):       # Eiszacken auf dem Rücken
        blade(d, f"rz{i}", (x, 0, z - 0.4), (x - 0.75, 0, z - 0.3 + L), 1.0, (0, 1, 0), 0.24, "b", "Body")
    return finish(d, keep=205, first=("lto", "lcl", "vto", "vcl", "neu", "hlt", "hut", "wz", "sf"), never=("hz", "hrn", "hrt", "se", "sr", "tf", "ta", "ga", "gb", "wo", "wq", "wh", "we"))

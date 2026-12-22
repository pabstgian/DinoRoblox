"""XmasDragonGinger – Drachen-Weihnachtsei, Epic. Kräftiger Lebkuchen-Drache mit Zuckerguss.

Erkennungsmerkmal: Flügel wie riesige Lebkuchen-Plätzchen mit weissem Zuckerguss-Rand, Zickzack und Bonbons an den Spitzen, dazu
Bonbon-Kugeln auf dem Rücken, ein Lebkuchen-Stern als Schwanzspitze, Nikolausmütze und rote Schleife mit Glöckchen.
"""
from dragons._weihnacht import *

PAL = palette(
    (0.66, 0.38, 0.17),            # g   Lebkuchen
    light=(0.80, 0.52, 0.26),      # gl  heller Lebkuchen
    dark=(0.43, 0.21, 0.08),       # gd  dunkel gebacken
    darker=(0.27, 0.13, 0.06),     # gdd Schokolade
    belly=(1.0, 0.97, 0.92),       # b   Zuckerguss
    belly_dark=(0.96, 0.84, 0.66), # bd  Teig hell
    eye=(0.40, 1.0, 0.45),         # am  Zuckergrün
)


def build():
    d = Dino("XmasDragonGinger", PAL, "Sauropod", 0.42)
    zubehoer(d, "hr", "hw", "hk", "hy", *BUNT)
    d.joint("Body", "Root", (-0.3, 0, 3.2))
    torso(d, [(-2.0, 0, 2.8), (-0.8, 0, 3.05), (0.6, 0, 3.75), (1.4, 0, 4.7)], [(1.75, 1.7), (1.5, 1.45), (2.3, 2.3), (1.35, 1.4)], n=4,
          belly="bd", keel=0.2, shoulder="gl")
    for i, (x, z) in enumerate(((1.62, 3.55), (1.3, 2.85))):       # Bonbon-Knöpfe auf der Brust
        kugel(d, f"kn{i}", (x, 0, z), 0.24, BUNT[i], "Body")
    N = smooth([(1.2, 0, 4.5), (2.0, 0, 5.3), (2.25, 0, 6.3), (2.9, 0, 7.2)], 4)
    SN = [(1.3, 1.34), (1.14, 1.18), (1.02, 1.06), (0.98, 1.0)]
    kette(d, "ne", N, SN, ["Neck", "Neck", "Neck2", "Neck2"], belly="b")
    for i in range(4):
        kugel(d, f"bn{i}", ruecken(N, i, SN[i][1] + 0.1), 0.27, BUNT[(i + 1) % 5], ["Neck", "Neck", "Neck2", "Neck2"][i])
    for i, (x, z) in enumerate(((0.3, 4.95), (-0.7, 4.15), (-1.7, 3.95))):
        kugel(d, f"br{i}", (x, 0, z), 0.4, BUNT[i], "Body")
    k = dhead(d, (3.12, 0, 7.0), pitch(-8), 1.9, parent="Neck2", jaw_open=17, skull=(0.98, 0.92, 0.66), snout=(0.98, 0.62, 0.36), bridge=0.66,
              taper=0.8, nose="bump", brow=14, eye=1.2, upper=2, lower=2, fang=1.1, main="g", top="gd", lip="b", under="bd", cheek=False)
    for sd, s in SIDES:                                            # geschwungene Hörner mit Zuckerguss-Spitze
        k.horn(f"ho{sd}", (-0.24, 0.42 * s, 0.42), (-0.85, 0.75 * s, 0.35), 1.35, 0.27, 3, 24, (0, 1, 0), "gd", "b")
        k.blade(f"oh{sd}", (-0.22, 0.47 * s, 0.2), (-0.95, 0.95 * s, 0.05), 0.4, (0.3, 0, 1), 0.12, "gl")
        k.box(f"zs{sd}", (0.62, 0.05, 0.08), (0.95, 0.32 * s, 0.2), "b", r=pitch(10))
    nikolausmuetze(k, 0.08, 0.74, 1.0)
    # Schleife mit Glöckchen am Halsansatz
    ring(d, "hb", N[1], vsub(N[2], N[0]), 0.74, 0.42, 0.18, "hr", "Neck", n=6)
    schleife(d, "sl", vadd(N[1], (0.72, 0, -0.42)), 0.75, "Neck", vorne=(0.8, 0, -0.5))
    schelle(d, "gl", vadd(N[1], (0.98, 0, -0.88)), 0.27, "Neck")

    # Plätzchen-Flügel
    def rand(sd, i, Q, a, b, n, o, e, j):
        m = vadd(vlerp(a, b, 0.5), vmul(o, 0.85))                   # runder Rand: zwei weitere Teigstücke, darauf Guss
        tri(d, f"wx{sd}{i}", a, b, m, 0.24, "gl", j)
        plate(d, f"wi{sd}{i}", a, m, 0.26, 0.34, n, "b", j)
        plate(d, f"wj{sd}{i}", m, b, 0.26, 0.34, n, "b", j)
        kugel(d, f"wb{sd}{i}", m, 0.27, BUNT[(i + 2) % 5], j)
        zickzack(d, f"wz{sd}{i}", vlerp(Q, a, 0.6), vlerp(Q, b, 0.6), n, 2, 0.75, 0.26, 0.36, "b", j)
        for q, (u, v) in enumerate(((0.36, 0.5), (0.8, 0.27), (0.84, 0.7))):      # Schokostückchen im Teig
            c = vlerp(Q, vlerp(a, b, v), u)
            plate(d, f"wo{sd}{i}{q}", vadd(c, vmul(e, -0.16)), vadd(c, vmul(e, 0.16)), 0.28, 0.32, n, "gdd", j, LOD_CORE if q else LOD_DETAIL)
        for q, t in enumerate((0.3, 0.55)):                          # Zuckerguss-Tupfen auf den Streben
            kugel(d, f"wt{sd}{i}{q}", vlerp(Q, a, t), 0.2, "b", j, LOD_DETAIL)

    def knob(sd, s, W, j):
        kugel(d, f"wk{sd}", W, 0.44, "c1", j)
    F = [(-0.2, 6.6, 9.9), (-2.2, 7.6, 8.2), (-3.5, 7.0, 6.0), (-3.7, 5.2, 4.3)]
    fluegel(d, (0.35, 0.85, 4.6), (-0.4, 2.5, 6.2), (0.3, 4.1, 7.4), (-1.7, 0.7, 3.5), F, arm=0.52, finger=0.26, bone="gd", haut=("gl",), innen="g",
            th=0.2, knob=knob, rand=rand)
    for sd, s in SIDES:                                            # Guss-Schneeflocke auf dem grossen inneren Feld
        A, B, G = mirror((-0.4, 2.5, 6.2), s), mirror(F[3], s), mirror((-1.7, 0.7, 3.5), s)
        n = norm(cross(vsub(B, A), vsub(G, A)))
        x = norm(vsub(B, A))
        y = cross(n, x)
        c = vlerp(G, vlerp(A, B, 0.5), 0.62)
        for i in range(3):
            v = vadd(vmul(x, math.cos(math.pi * i / 3)), vmul(y, math.sin(math.pi * i / 3)))
            plate(d, f"ws{sd}{i}", vadd(c, vmul(v, -0.68)), vadd(c, vmul(v, 0.68)), 0.2, 0.42 + 0.02 * i, n, "b", f"Wing{sd}")
    # Zuckerguss läuft über den Rücken, mit Tropfen an den Seiten
    for i, (x, z, w, h) in enumerate(((0.62, 4.92, 1.7, 1.5), (-0.55, 4.02, 1.25, 1.2), (-1.75, 3.78, 1.45, 1.35))):
        d.box(f"gu{i}", (1.15, w, 0.2), (x, 0, z), "b", "Body", rot=pitch(-34 if i == 0 else (-14 if i == 1 else 4)))
        for sd, s in SIDES:
            for q, (dx, L) in enumerate(((-0.32, 0.95), (0.3, 0.6))):
                d.box(f"gt{sd}{i}{q}", (0.34, 0.2, L * h / 1.35), (x + dx, 0.5 * w * s, z - 0.42 * L), "b", "Body", rot=roll(-6 * s), lod=LOD_CORE if q == 0 else LOD_DETAIL)
    drake_legs4(d, -1.75, 0.65, 0.92, 2.9, w=1.35, wf=1.2, dark="gd", nail="gdd", claw=0.3, toes=2)
    for sd, s in SIDES:                                            # Zuckerguss-Stulpen
        d.box(f"sv{sd}", (0.86, 0.9, 0.24), (0.42, 1.03 * s, 0.98), "b", f"FrontLower{sd}", rot=pitch(-10))
        d.box(f"sh{sd}", (0.98, 0.98, 0.24), (-1.75, 1.03 * s, 1.2), "b", f"LegLower{sd}", rot=pitch(38))
        zickzack(d, f"zf{sd}", (0.72, 1.76 * s, 2.0), (0.42, 1.76 * s, 3.0), (0, 1, 0), 3, 0.42, 0.15, 0.16, "b", f"FrontUpper{sd}")   # Guss-Zickzack
        zickzack(d, f"zh{sd}", (-1.55, 1.9 * s, 2.2), (-1.85, 1.9 * s, 3.3), (0, 1, 0), 3, 0.5, 0.16, 0.16, "b", f"LegUpper{sd}")
    T = smooth([(-2.0, 0, 2.8), (-3.5, 0, 2.1), (-5.1, 0, 1.6), (-6.5, 0, 2.3), (-7.1, 0, 3.7)], 6)
    ST = [(1.36, 1.34), (1.16, 1.14), (0.98, 0.96), (0.8, 0.78), (0.62, 0.6), (0.46, 0.44)]
    JT = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail3"]
    kette(d, "ta", T, ST, JT, schwanz=True)
    for i in range(6):
        ring_p, ring_q = vlerp(T[i], T[i + 1], 0.42), vlerp(T[i], T[i + 1], 0.58)
        d.beam(f"tg{i}", ring_p, ring_q, ST[i][0] * 1.08, ST[i][1] * 1.08, "b", JT[i])
        if i < 5:
            kugel(d, f"bt{i}", ruecken(T, i, ST[i][1] + 0.08, True, 0.05 if i else 0.2), 0.26 - 0.015 * i, BUNT[(i + 3) % 5], JT[i])
    C = vadd(T[6], (-0.1, 0, 0.95))                               # Lebkuchen-Stern mit Guss
    d.joint("Star", "Tail3", T[6])
    stern(d, "st", C, (0, 1, 0), (0, 0, 1), 1.75, 0.95, 0.42, "gl", "Star", mat=None)
    for i in range(5):
        a = math.pi / 2 + 2 * math.pi * i / 5
        plate(d, f"su{i}", C, vadd(C, (-1.2 * math.cos(a), 0, 1.2 * math.sin(a))), 0.24, 0.54, (0, 1, 0), "b", "Star")
    kugel(d, "sk", C, 0.42, "c1", "Star")
    for p in d.parts:                                              # körnige Keks-Oberfläche
        if p.role in ("g", "gl", "gd"):
            p.material = "Plaster"
    return finish(d, keep=205, first=("lto", "lcl", "vto", "vcl", "neu", "tb", "hlt", "hut", "bt", "bn", "wj", "zs"),
                  never=("hm", "st", "hsk", "wi", "wx", "ta", "ne", "ws", "wz", "gu", "zf", "zh"))

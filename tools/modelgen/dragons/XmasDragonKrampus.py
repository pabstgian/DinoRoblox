"""XmasDragonKrampus – Drachen-Weihnachtsei, SECRET. Der Krampus als riesiger schwarzer Glut-Drache.

Erkennungsmerkmal: gewaltige, eingerollte Ziegenhörner mit Goldringen und glühender Spitze, dazwischen eine Nikolausmütze mit Glocke;
glühende Risse im schwarzen Fell, lange rote Zunge, zwei Paar zerrissene Schwingen mit Glutrand, roter Mantel mit weissem Pelz,
Kette mit Goldglocken vor der Brust, ein Korb voller geraubter Geschenke auf dem Rücken und eine grosse Glocke am Schwanz.
"""
from dragons._weihnacht import *

PAL = palette(
    (0.17, 0.13, 0.16),            # g   Russschwarz
    light=(0.36, 0.28, 0.31),      # gl  Fell heller
    dark=(0.62, 0.05, 0.09),       # gd  Krampusrot
    darker=(0.09, 0.06, 0.09),     # gdd Kohle
    belly=(1.0, 0.40, 0.04),       # b   Glut
    belly_dark=(0.42, 0.04, 0.07), # bd  dunkles Rot
    mouth=(0.95, 0.10, 0.16),
    teeth=(0.96, 0.90, 0.76),
    eye=(1.0, 0.66, 0.12),         # am  Feuergelb
)


def build():
    d = Dino("XmasDragonKrampus", PAL, "Sauropod", 0.57)
    zubehoer(d, "hr", "hw", "hk", "hy", "hb", "hg", "c4")
    d.joint("Body", "Root", (-0.4, 0, 3.5))
    torso(d, [(-2.1, 0, 3.0), (-0.9, 0, 3.25), (0.55, 0, 4.1), (1.3, 0, 5.05)], [(1.7, 1.65), (1.4, 1.35), (2.35, 2.4), (1.3, 1.35)], n=4, belly=None)
    # glühende Risse: Brust und Flanken
    zickzack(d, "rb", (1.72, 0, 4.5), (1.4, 0, 3.0), (1, 0, 0), 2, 0.6, 0.24, 0.24, "b", "Body", mat="Neon")
    for sd, s in SIDES:
        # roter Mantel über den Schultern mit Pelzrand
        d.box(f"mn{sd}", (1.7, 0.26, 1.35), (0.35, 1.18 * s, 4.45), "hr", "Body", rot=mmul(roll(-24 * s), pitch(28)))
        d.box(f"mp{sd}", (1.8, 0.4, 0.34), (0.55, 1.45 * s, 3.8), "hw", "Body", rot=mmul(roll(-24 * s), pitch(28)))
    N = smooth([(1.1, 0, 4.9), (1.95, 0, 5.7), (2.15, 0, 6.8), (2.35, 0, 7.8), (3.2, 0, 8.6)], 5)
    kette(d, "ne", N, [(1.26, 1.3), (1.1, 1.14), (0.98, 1.02), (0.92, 0.95), (0.9, 0.92)], ["Neck", "Neck", "Neck2", "Neck2", "Neck3"], fin=("gd", "b"), fin_h=1.5, fin_w=1.25, fin_th=0.22)
    ax = norm(vsub(N[1], N[0]))
    zz = norm(vsub((0, 0, 1), vmul(ax, ax[2])))
    yy = cross(zz, ax)
    for i in range(6):                                             # weisser Pelzkragen
        a = 2 * math.pi * (i + 0.5) / 6 - math.pi / 2
        o = vadd(vmul(yy, math.cos(a)), vmul(zz, math.sin(a)))
        p = vadd(vlerp(N[0], N[1], 0.35), vmul(o, 0.55))
        d.beam(f"pk{i}", p, vadd(p, vadd(vmul(o, 0.55), vmul(ax, -0.32))), 0.98, 0.48, "hw", "Neck", up=ax)
    k = dhead(d, (3.42, 0, 8.36), pitch(-8), 1.95, parent="Neck3", jaw_open=22, skull=(0.98, 0.9, 0.68), snout=(1.12, 0.58, 0.36), bridge=0.7, taper=0.78,
              nose="bump", brow=26, eye=1.15, upper=2, lower=1, fang=1.7, tooth=0.17, main="g", top="gl", lip="gd", under="gl", socket="gd", cheek=False)
    for sd, s in SIDES:                                            # eingerollte Hörner
        P = smooth([k.p(q) for q in ((-0.12, 0.34 * s, 0.5), (-0.5, 0.75 * s, 1.35), (-1.2, 1.2 * s, 1.85), (-1.95, 1.55 * s, 1.45), (-2.05, 1.75 * s, 0.6),
                                     (-1.4, 1.95 * s, 0.1), (-0.7, 2.05 * s, 0.45))], 8)
        for i in range(8):
            w = 0.8 - 0.066 * i
            d.beam(f"ho{sd}{i}", P[i], P[i + 1], w, w, "b" if i == 7 else ("hy" if i in (2, 5) else ("gl" if i % 2 else "gdd")), "Head", up=(0, 1, 0), extend=0.16,
                   ).material = "Neon" if i == 7 else None
        k.blade(f"oh{sd}", (-0.22, 0.44 * s, 0.24), (-0.95, 1.0 * s, 0.05), 0.44, (0.3, 0, 1), 0.14, "gl")
    k.blade("ba", (0.8, 0, -0.2), (0.45, 0, -1.25), 0.62, (0, 1, 0), 0.3, "gl", jaw=True)    # Ziegenbart
    nikolausmuetze(k, 0.06, 0.76, 0.86)
    # Zunge hängt weit heraus
    Z = [k.p(q, True) for q in ((1.1, 0, 0.1), (1.85, 0, 0.1), (2.05, 0, -0.42), (2.3, 0, -0.85))]
    for i in range(3):
        d.beam(f"zu{i}", Z[i], Z[i + 1], 0.62 - 0.08 * i, 0.22, "p", "Jaw", up=(1, 0, 1), extend=0.1)

    # obere Schwingen: zerrissen, Glutrand
    def rand(sd, i, Q, a, b, n, o, e, j):
        for q, (t0, t1, L) in enumerate(((-0.02, 0.75, 1.9),) if i else ((-0.02, 0.5, 1.9), (0.5, 1.02, 1.2))):
            p0, p1 = vadd(vlerp(a, b, t0), vmul(o, -0.5)), vadd(vlerp(a, b, t1), vmul(o, -0.5))
            tri(d, f"wz{sd}{i}{q}", p0, p1, vadd(vlerp(p0, p1, 0.35), vadd(vmul(o, L + 0.5), vmul(e, 0.6))), 0.2, "gd", j)
        p0, p1 = vlerp(vlerp(a, b, 0.3), Q, 0.12), vlerp(vlerp(a, b, 1.0), Q, 0.12)
        tri(d, f"wy{sd}{i}", p0, p1, vadd(vlerp(p0, p1, 0.35), vadd(vmul(o, 1.5), vmul(e, 0.5))), 0.3, "b", j, mat="Neon")

    def knob(sd, s, W, j):
        kugel(d, f"wg{sd}", vadd(W, (0.1, 0, 0)), 0.5, "am", j, mat="Neon")
    F = [(-0.4, 8.3, 12.2), (-2.6, 9.3, 9.8), (-4.0, 8.4, 7.2), (-4.2, 6.0, 5.4)]
    fluegel(d, (0.35, 0.9, 5.0), (-0.6, 2.9, 7.2), (0.5, 5.2, 9.1), (-1.7, 0.6, 3.9), F, arm=0.58, finger=0.2, bone="gl", fbone="b", haut=("g", "gdd"), innen="bd",
            th=0.12, knob=knob, rand=rand)
    # untere, kleinere Schwingen
    G = [(-3.2, 6.6, 4.4), (-4.4, 4.4, 2.7)]
    fluegel(d, (-0.9, 0.7, 3.9), (-1.6, 2.1, 4.8), (-1.5, 3.7, 5.2), (-2.4, 0.7, 3.2), G, names=("Wing2", "WingTip2"), pre="x", arm=0.34, finger=0.2, bone="gl",
            haut=("gd",), innen="bd", th=0.12)
    drake_legs4(d, -1.85, 0.65, 0.95, 3.05, w=1.35, wf=1.2, dark="gl", nail="hy", claw=0.34, toes=2)
    # Kette mit Glocken
    for sd, s in SIDES:
        P = smooth([(1.0, 1.25 * s, 4.6), (1.75, 0.85 * s, 3.85), (2.0, 0, 3.55)], 3)
        for i in range(3):
            d.beam(f"kt{sd}{i}", P[i], P[i + 1], 0.26 if i % 2 else 0.12, 0.12 if i % 2 else 0.26, "hy", "Body", extend=0.04)
    glocke(d, "kg", (2.05, 0, 3.6), 0.46, "Body")
    # Korb mit Geschenken
    d.box("kb", (1.35, 1.5, 1.0), (-1.45, 0, 4.45), "hb", "Body", rot=pitch(8))
    d.box("kc", (1.55, 1.7, 0.26), (-1.52, 0, 4.98), "hy", "Body", rot=pitch(8))
    for i, (c, g, f, b, w) in enumerate((((-1.2, 0.36, 5.4), 0.85, "hr", "hy", 14), ((-1.85, -0.3, 5.45), 0.9, "hg", "hr", -12), ((-1.45, 0.05, 6.05), 0.62, "c4", "hw", 30))):
        fr = Frame(c, mmul(yaw(w), pitch(10)))
        d.box(f"gs{i}", (g, g, g), (0, 0, 0), f, "Body", frame=fr), d.box(f"gx{i}", (g * 1.06, g * 0.24, g * 1.06), (0, 0, 0), b, "Body", frame=fr)
    # Schwanz mit Glutzacken und grosser Glocke
    T = smooth([(-2.0, 0, 3.0), (-3.7, 0, 2.2), (-5.6, 0, 1.7), (-7.4, 0, 2.6), (-8.4, 0, 4.6), (-9.3, 0, 5.2)], 6)
    JT = ["Tail1", "Tail1", "Tail2", "Tail3", "Tail4", "Tail4"]
    kette(d, "ta", T, [(1.28, 1.26), (1.1, 1.08), (0.9, 0.9), (0.72, 0.72), (0.55, 0.55), (0.42, 0.42)], JT, fin=("gd", "b"), fin_h=1.35, fin_w=1.35,
          fin_th=0.22, fin_every=2, schwanz=True)
    d.joint("Bell", "Tail4", vadd(T[6], (-0.1, 0, 0)))
    glocke(d, "tg", vadd(T[6], (-0.1, 0, 0.05)), 0.85, "Bell")
    for p in d.parts:                                             # Glut-Zacken leuchten
        if p.role == "b":
            p.material = "Neon"
    klein = ("hsh", "hnos", "hbrt", "hju", "hroof", "gx2", "kgn", "kgo")                                # winzige Kopfdetails weglassen (Teile-Budget)
    d.remove(lambda p: p.name.startswith(klein))
    return finish(d, keep=162, first=("lto", "lcl", "vto", "vcl", "neu", "hlt", "hut", "tb", "gx", "gy", "kt", "xv"),
                  never=("ho", "hsk", "wz", "wm", "ne", "ta", "tg", "zu", "pk", "hm"))

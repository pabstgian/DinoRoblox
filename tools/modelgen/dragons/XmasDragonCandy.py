"""XmasDragonCandy – Drachen-Weihnachtsei, Legendary. Schlanker Zuckerstangen-Drache auf zwei Beinen.

Erkennungsmerkmal: rot-weiss gestreifter Schwanenhals und ein Schwanz, der sich hinten zur riesigen Zuckerstange hochbiegt; zwei
Zuckerstangen als Hörner, Flügel im Pfefferminz-Fächer mit Minz-Lutschern, Tannenkranz mit Beeren, Schleife und Goldglocke am Hals.
"""
from dragons._weihnacht import *

PAL = palette(
    (0.87, 0.08, 0.15),            # g   Zuckerrot
    light=(1.0, 0.98, 0.97),       # gl  Zuckerweiss
    dark=(0.12, 0.62, 0.36),       # gd  Minzgrün
    darker=(0.05, 0.32, 0.19),     # gdd Tannengrün
    belly=(1.0, 0.95, 0.94),       # b   Sahne
    belly_dark=(1.0, 0.60, 0.70),  # bd  Rosa
    eye=(0.50, 1.0, 0.72),         # am  Minze leuchtend
)


def build():
    d = Dino("XmasDragonCandy", PAL, "BigTheropod", 0.5)
    zubehoer(d, "hr", "hw", "hk", "hy", "hg")
    d.joint("Body", "Root", (0, 0, 4.7))
    torso(d, [(-1.7, 0, 4.2), (-0.5, 0, 4.5), (1.2, 0, 5.3), (2.4, 0, 6.3)], [(1.55, 1.6), (1.3, 1.3), (2.15, 2.15), (1.3, 1.35)], n=4,
          belly="b", belly2="bd", keel=0.2, shoulder="gl")
    N = smooth([(2.2, 0, 6.1), (3.2, 0, 6.8), (3.35, 0, 8.3), (3.45, 0, 9.7), (4.4, 0, 10.5)], 8)
    JN = ["Neck"] * 3 + ["Neck2"] * 3 + ["Neck3"] * 2
    kette(d, "ne", N, [(1.22 - 0.05 * i, 1.24 - 0.05 * i) for i in range(8)], JN, role=("gl", "g"), fin="gd", fin_h=0.95, fin_w=0.8, fin_th=0.2,
          fin_every=2, ext=0.12)
    k = dhead(d, (4.55, 0, 10.25), pitch(-10), 1.75, parent="Neck3", jaw_open=16, skull=(0.95, 0.84, 0.64), snout=(1.12, 0.52, 0.33), bridge=0.72,
              taper=0.76, nose="bump", brow=20, eye=1.15, upper=2, lower=1, fang=1.3, cheek=False, main="g", top="gl", lip="gl", under="b")
    for sd, s in SIDES:                                            # Zuckerstangen-Hörner: hoch und vorne wieder herunter
        P = smooth([k.p(q) for q in ((-0.2, 0.3 * s, 0.5), (-0.62, 0.52 * s, 1.2), (-0.72, 0.68 * s, 2.0), (-0.3, 0.76 * s, 2.6), (0.24, 0.8 * s, 2.42),
                                     (0.34, 0.82 * s, 1.98))], 9)
        zuckerstange(d, f"ho{sd}", P, 0.5, "Head")
        k.blade(f"oh{sd}", (-0.2, 0.42 * s, 0.26), (-1.05, 0.9 * s, 0.3), 0.44, (0.3, 0, 1), 0.13, "gd")
    k.blade("ka", (-0.05, 0, 0.6), (-0.6, 0, 1.25), 0.5, (0, 1, 0), 0.2, "am")

    # Pfefferminz-Fächer
    def rand(sd, i, Q, a, b, n, o, e, j):
        r = "g" if i % 2 else "gl"
        tri(d, f"wx{sd}{i}", a, b, vadd(vlerp(a, b, 0.55), vmul(o, 1.15)), 0.2, r, j)
        kugel(d, f"wb{sd}{i}", vadd(vlerp(a, b, 0.55), vmul(o, 1.1)), 0.23, "am", j, mat="Neon")

    def knob(sd, s, W, j):                                          # Pfefferminz-Lutscher am Handgelenk
        n = norm((1, 0.45 * s, 0.1))
        z = norm(cross(n, (0, 1, 0)))
        y = cross(z, n)
        for q, a in enumerate((45,)):
            c_, s_ = math.cos(math.radians(a)), math.sin(math.radians(a))
            y2, z2 = vadd(vmul(y, c_), vmul(z, s_)), vadd(vmul(y, -s_), vmul(z, c_))
            d.box(f"wk{sd}{q}", (0.5, 1.2, 1.2), W, "hw", j, rot=cols(n, y2, z2))
        for q in range(4):
            a = math.pi / 2 * q
            o = vadd(vmul(y, math.cos(a)), vmul(z, math.sin(a)))
            t = vadd(vmul(y, math.cos(a + 0.9)), vmul(z, math.sin(a + 0.9)))
            tri(d, f"wl{sd}{q}", W, vadd(W, vmul(o, 0.66)), vadd(W, vmul(t, 0.66)), 0.58, "hr", j)
    F = [(0.6, 5.6, 13.4), (-1.1, 7.3, 12.7), (-2.6, 8.3, 11.1), (-3.6, 8.2, 9.0), (-3.9, 7.0, 7.1), (-3.6, 5.2, 5.9)]
    fluegel(d, (1.35, 0.9, 6.1), (0.4, 2.3, 7.9), (1.0, 3.7, 9.5), (-1.3, 0.7, 4.9), F, arm=0.46, finger=0.18, bone="gd", haut=("gl", "g"), innen="g",
            th=0.12, knob=knob, rand=rand)
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-0.9, 0.9, 4.2), (-0.7, 1.15, 2.4), (-0.75, 1.25, 0.22), 1.35, dark="gl", nail="hy", claw=0.28, foot=1.1, toes=2)
        d.box(f"sb{sd}", (1.2, 1.12, 0.36), (-0.55, 1.1 * s, 3.3), "gl", f"LegUpper{sd}", rot=pitch(-12))
        H, K, A = (1.75, 0.95 * s, 4.95), (1.35, 1.25 * s, 4.05), (2.35, 1.2 * s, 3.7)
        ju = d.joint(f"ArmUpper{sd}", "Body", H)
        d.beam(f"au{sd}", H, K, 0.55, 0.75, "g", f"ArmUpper{sd}", up=(1, 0, 0), extend=0.2)
        d.beam(f"al{sd}", K, A, 0.42, 0.46, "g", f"ArmUpper{sd}", extend=0.2)
        d.spike(f"ak{sd}", 0.26, 0.6, vadd(A, (0.1, 0, 0)), (1, 0, -0.7), "hy", f"ArmUpper{sd}")
    # Tannenkranz mit Schleife und Glocke
    c, x = vadd(N[1], (0.02, 0, 0.0)), vsub(N[2], N[0])
    kranz(d, "kr", c, x, 0.95, 0.46, "Neck", n=8, beeren=5)
    schleife(d, "sl", vadd(c, (0.95, 0, -0.75)), 0.8, "Neck", vorne=(0.8, 0, -0.5), role="hr", enden=False)
    glocke(d, "gl", vadd(c, (1.05, 0, -0.95)), 0.36, "Neck")
    # Schwanz biegt sich zur Zuckerstange
    T = smooth([(-1.9, 0, 4.1), (-4.0, 0, 2.9), (-6.1, 0, 2.9), (-7.5, 0, 4.6), (-7.7, 0, 7.0), (-6.6, 0, 8.7), (-5.1, 0, 8.4), (-4.75, 0, 7.2)], 14)
    JT = [f"Tail{1 + min(4, i // 3)}" for i in range(14)]
    kette(d, "ta", T, [(1.36 - 0.05 * i, 1.34 - 0.05 * i) for i in range(14)], JT, role=("g", "gl"), schwanz=True, ext=0.12)
    for i in (0, 1, 2):
        p = ruecken(T, i, 1.2 - 0.05 * i, True)
        blade(d, f"tz{i}", p, vadd(p, (-0.45, 0, 1.0 - 0.12 * i)), 0.8, (0, 1, 0), 0.2, "gd", JT[i])
    for i, (xx, z) in enumerate(((0.55, 6.1), (-0.6, 5.1))):
        blade(d, f"rz{i}", (xx, 0, z - 0.2), (xx - 0.8, 0, z + 1.0), 1.0, (0, 1, 0), 0.24, "gd", "Body")
    klein = ("hsh", "hnos", "hbrt", "hju")                                # winzige Kopfdetails weglassen (Teile-Budget)
    d.remove(lambda p: p.name.startswith(klein))
    return finish(d, keep=160, first=("lto", "lcl", "neu", "hlt", "hut", "tb", "wl"), never=("ho", "ta", "ne", "kr", "wx", "hsk"))

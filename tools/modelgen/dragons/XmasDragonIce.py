"""XmasDragonIce – Drachen-Weihnachtsei, Mythic. Eiszapfen-Drache mit Rentier-Geweih und Lichterkette.

Erkennungsmerkmal: riesiges Eis-Geweih mit bunten Lichtern und goldenem Weihnachtsstern in der Mitte, Schwingen aus langen Eiszapfen,
Lichterkette auf den Flügelarmen, Zapfen-Mähne und eine grosse leuchtende Schneeflocke als Schwanzspitze.
"""
from dragons._weihnacht import *

PAL = palette(
    (0.15, 0.40, 0.86),            # g   Gletscherblau
    light=(0.58, 0.88, 1.0),       # gl  Klareis
    dark=(0.10, 0.25, 0.62),       # gd  Tiefeis
    darker=(0.05, 0.11, 0.33),     # gdd Nachtblau
    belly=(0.92, 0.98, 1.0),       # b   Schnee
    belly_dark=(0.36, 0.66, 1.0),  # bd  Eisblau
    eye=(0.52, 1.0, 1.0),          # am  Eislicht
)


def build():
    d = Dino("XmasDragonIce", PAL, "Sauropod", 0.53)
    zubehoer(d, *BUNT)
    d.joint("Body", "Root", (-0.4, 0, 3.7))
    torso(d, [(-2.0, 0, 3.2), (-0.8, 0, 3.4), (0.5, 0, 4.2), (1.2, 0, 5.1)], [(1.5, 1.45), (1.2, 1.15), (2.0, 2.1), (1.15, 1.2)], n=4, belly="b",
          belly2="gl", keel=0.22, shoulder="bd")
    N = smooth([(1.0, 0, 4.9), (1.8, 0, 5.8), (1.95, 0, 7.0), (2.15, 0, 8.2), (3.0, 0, 9.0)], 5)
    kette(d, "ne", N, [(1.1, 1.14), (0.96, 1.0), (0.86, 0.9), (0.8, 0.83), (0.78, 0.8)], ["Neck", "Neck", "Neck2", "Neck2", "Neck3"], belly="b",
          fin=("gl", "b"), fin_h=1.35, fin_w=0.95, fin_th=0.22)
    ax = norm(vsub(N[2], N[0]))
    for i in range(7):                                             # Zapfen-Kragen
        a = 2 * math.pi * (i + 0.5) / 7 - math.pi / 2
        z = norm(vsub((0, 0, 1), vmul(ax, ax[2])))
        y = cross(z, ax)
        o = vadd(vmul(y, math.cos(a)), vmul(z, math.sin(a)))
        p = vadd(vlerp(N[0], N[1], 0.7), vmul(o, 0.5))
        blade(d, f"ma{i}", p, vadd(p, vadd(vmul(o, 1.15), vmul(ax, -1.0))), 0.8, norm(vadd(o, ax)), 0.2, ("b", "gl")[i % 2], "Neck")
    k = dhead(d, (3.2, 0, 8.78), pitch(-6), 1.75, parent="Neck3", jaw_open=15, skull=(0.95, 0.82, 0.63), snout=(1.15, 0.52, 0.33), bridge=0.74,
              taper=0.72, nose="flat", brow=22, eye=1.1, upper=2, lower=1, fang=1.6, top="gl", lip="gd", under="b", cheek=False)
    nr = 0
    for sd, s in SIDES:                                            # Eis-Geweih mit Lichtern
        P = smooth([k.p(q) for q in ((-0.15, 0.3 * s, 0.55), (-0.55, 0.85 * s, 1.15), (-0.8, 1.5 * s, 1.95), (-0.55, 1.75 * s, 3.05))], 5)
        for i in range(5):
            w = 0.42 - 0.055 * i
            d.beam(f"ge{sd}{i}", P[i], P[i + 1], w, w, "gl" if i % 2 else "b", "Head", extend=0.12)
        tips = []
        for i, (v, L) in enumerate((((0.9, 0.1 * s, 0.75), 1.25), ((0.6, -0.3 * s, 0.95), 1.5), ((-0.6, 0.6 * s, 0.75), 1.4))):
            q = P[(1, 3, 3)[i]]
            t = vadd(q, vmul(norm(v), L))
            d.beam(f"gz{sd}{i}", q, t, 0.23, 0.23, "gl", "Head", extend=0.1)
            tips.append(t)
        for i, t in enumerate(tips + [P[5]]):
            kugel(d, f"gl{sd}{i}", t, 0.24, BUNT[(i + (0 if s > 0 else 2)) % 5], "Head", mat="Neon")
        k.blade(f"oh{sd}", (-0.2, 0.42 * s, 0.26), (-1.1, 0.85 * s, 0.35), 0.42, (0.3, 0, 1), 0.12, "gl")
    C = k.p((-0.35, 0, 1.75))                                     # Weihnachtsstern
    d.joint("Star", "Head", C)
    stern(d, "st", C, (1, 0, 0), (0, 0, 1), 1.05, 0.5, 0.34, "c3", "Star")
    for i, (x, L) in enumerate(((1.4, 1.25), (0.8, 1.6))):       # Zapfenbart
        q = k.p((x, 0, -0.2), True)
        d.spike(f"hba{i}", 0.34, L, q, (-0.15, 0, -1), "b", "Jaw")
    for sd, s in SIDES:                                            # Eiszapfen im Gesicht
        for i, (x, y, L) in enumerate(((0.4, 0.36, 1.5), (1.1, 0.3, 1.15))):                 # Bart links/rechts
            d.spike(f"hbz{sd}{i}", 0.34, L, k.p((x, y * s, -0.12), True), (-0.2, 0.12 * s, -1), ("gl", "b")[i], "Jaw")
        for i, (x, z, v, L) in enumerate(((-0.2, 0.05, (-1, 0.85 * s, -0.1), 1.7), (-0.12, -0.22, (-0.85, 0.85 * s, -0.7), 1.35))):   # Backenzapfen
            d.spike(f"hbk{sd}{i}", 0.42, L, k.p((x, 0.42 * s, z)), v, ("b", "gl")[i], "Head")
        for i, (x, L) in enumerate(((0.34, 1.35), (0.02, 1.7))):                              # Brauenzapfen
            d.spike(f"hbu{sd}{i}", 0.3, L, k.p((x, 0.38 * s, 0.5)), (-0.55, 0.35 * s, 1), "b", "Head")
        for i, (x, L) in enumerate(((0.78, 0.95), (1.18, 0.7))):                              # Zapfen an der Oberlippe
            d.spike(f"hbo{sd}{i}", 0.24, L, k.p((x, 0.3 * s, 0.1)), (-0.1, 0.35 * s, -1), ("b", "gl")[i], "Head")
    for i, (x, L) in enumerate(((1.38, 1.5), (0.95, 1.25))):       # Eis-Nasenhorn
        d.spike(f"hnz{i}", 0.38, L, k.p((x, 0, 0.26 + 0.16 * i)), (0.25 - 0.3 * i, 0, 1), ("b", "gl")[i], "Head")
    # Zapfen-Schwingen mit Lichterkette
    S, E, W = (0.4, 0.75, 5.0), (-0.5, 2.7, 7.2), (0.5, 4.9, 9.1)
    F = [(0.5, 7.3, 12.8), (-0.9, 8.9, 11.9), (-2.2, 9.8, 10.2), (-3.1, 9.7, 8.3), (-3.7, 8.5, 6.2), (-3.9, 6.4, 4.7), (-3.5, 4.0, 4.0)]
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        M = lambda p: mirror(p, s)  # noqa: E731, B023
        d.joint(jw, "Body", M(S)), d.joint(jt, jw, M(W))
        d.beam(f"wu{sd}", M(S), M(E), 0.52, 0.52, "gd", jw, extend=0.3)
        d.beam(f"wv{sd}", M(E), M(W), 0.42, 0.42, "gd", jw, extend=0.3)
        gem(d, f"wk{sd}", M(W), (0, 0, 1), (1, 0, 0), 1.05, 0.62, "am", jt)
        n = norm(cross(vsub(F[2], W), vsub(F[5], W)))
        n = n if n[0] > 0 else vmul(n, -1)
        for i, t in enumerate(F):
            a = W if i < 5 else vlerp(W, E, 0.42 * (i - 4))
            v = vsub(t, a)
            nn = norm(vsub(n, vmul(norm(v), dot(n, norm(v)))))
            a = vadd(a, vmul(nn, 0.12 * (i % 2)))
            j = jt if i < 5 else jw
            m = vlerp(a, t, 0.5)
            w = 1.5 if i % 2 == 0 else 1.3
            q = vmul(norm(cross(nn, v)), 0.5 * w)
            A, B = vlerp(a, m, 0.0), m                              # Zapfen: schmal am Ansatz, breit in der Mitte, lange Spitze
            tri(d, f"wa{sd}{i}", M(A), M(vadd(B, q)), M(vsub(B, q)), 0.2, ("bd", "gl")[i % 2], j)
            tri(d, f"wb{sd}{i}", M(vadd(B, q)), M(vsub(B, q)), M(t), 0.2, ("gl", "b")[i % 2], j)
            d.beam(f"wr{sd}{i}", M(vlerp(a, t, 0.06)), M(vlerp(a, t, 0.86)), 0.13, 0.36, ("b", "bd")[i % 2], j, up=M(nn))     # Eisgrat
            for h, g in enumerate((1 - 2 * (i % 2),)):                          # kleine Splitter an der Kante
                p0, p1 = vlerp(vadd(B, vmul(q, g)), t, 0.12), vlerp(vadd(B, vmul(q, g)), t, 0.42)
                tri(d, f"wx{sd}{i}{h}", M(p0), M(p1), M(vadd(vlerp(p0, p1, 0.75), vadd(vmul(norm(q), 0.5 * g), vmul(norm(v), 0.45)))), 0.15, ("b", "gl")[i % 2], j, LOD_DETAIL)
        L = [vadd(vlerp(S, E, 0.45), (0.3, 0, 0.12)), vadd(E, (0.34, 0, 0.1)), vadd(vlerp(E, W, 0.5), (0.34, 0, 0.1)), vadd(W, (0.5, 0, 0.35))]
        for i, (p, g) in enumerate(((vlerp(S, E, 0.3), 0.8), (vlerp(S, E, 0.72), 1.15), (vlerp(E, W, 0.25), 1.0), (vlerp(E, W, 0.75), 0.75))):   # Zapfen am Arm
            d.spike(f"wc{sd}{i}", 0.24, g, M(vadd(p, (0.1, 0, -0.15))), (0, 0, -1), "b", jw)
        lichter(d, f"wl{sd}", [M(p) for p in L], [jw, jw, jw, jt], r=0.27, start=1, draht=None)
    drake_legs4(d, -1.75, 0.6, 0.8, 3.25, w=1.15, wf=1.0, dark="gl", nail="gdd", claw=0.32, toes=2)
    T = smooth([(-1.9, 0, 3.2), (-3.5, 0, 2.4), (-5.3, 0, 1.7), (-7.0, 0, 2.1), (-8.0, 0, 3.7)], 6)
    kette(d, "ta", T, [(1.12, 1.1), (0.95, 0.94), (0.78, 0.78), (0.64, 0.64), (0.5, 0.5), (0.38, 0.38)], ["Tail1", "Tail1", "Tail2", "Tail3", "Tail4", "Tail4"],
          fin=("b", "gl"), fin_h=1.25, fin_w=1.2, fin_th=0.22, fin_every=2, schwanz=True)
    C = vadd(T[6], (-0.15, 0, 1.35))                               # Schneeflocke
    d.joint("Flake", "Tail4", T[6])
    for i in range(6):
        a = math.radians(60 * i + 30)
        o = (math.cos(a), 0, math.sin(a))
        e = vadd(C, vmul(o, 1.75))
        if i < 3:
            plate(d, f"sf{i}", vadd(C, vmul(o, -1.75)), e, 0.26, 0.26 + 0.01 * i, (0, 1, 0), "am", "Flake", mat="Neon")
        for q, g in enumerate((50, -50)):
            v = (math.cos(a + math.radians(g)), 0, math.sin(a + math.radians(g)))
            p = vadd(C, vmul(o, 0.95))
            plate(d, f"sg{i}{q}", p, vadd(p, vmul(v, 0.68)), 0.19, 0.22, (0, 1, 0), "b", "Flake")
    gem(d, "sk", C, (0, 0, 1), (0, 1, 0), 0.85, 0.36, "b", "Flake")
    for i, (x, z) in enumerate(((0.2, 5.05), (-1.1, 4.05))):
        blade(d, f"rz{i}", (x, 0, z - 0.3), (x - 0.8, 0, z + 1.25 - 0.15 * i), 0.9, (0, 1, 0), 0.26, ("b", "gl", "b")[i], "Body")
    klein = ("hsh", "hnos", "hbrt")                                # winzige Kopfdetails weglassen (Teile-Budget)
    d.remove(lambda p: p.name.startswith(klein))
    return finish(d, keep=205, first=("lto", "lcl", "vto", "vcl", "neu", "hlt", "hut", "tb", "sg", "wx"), never=("ge", "wa", "wb", "sf", "st", "ne", "ta", "hsk", "wr", "hbz", "hbk", "hbu", "hbo", "hnz", "hba"))

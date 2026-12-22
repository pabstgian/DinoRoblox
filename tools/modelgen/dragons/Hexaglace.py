"""Hexaglace – Hybrid Basaltor + Glaciling (Feuer + Eis), Epic, Grösse 6. Breiter Säulendrache, der hinten aus Sechseck-Säulen wächst.

Erkennungsmerkmal: Orgelpfeifen-Wand aus fünf Säulen auf dem Rücken, Basalt (glühender Kopf) und Eis im Wechsel. Flügel aus je sieben
Sechseck-Platten, zwei Säulenstümpfe als Hörner, Schwanz endet in gestapelten Sechseck-Platten, Hinterbeine sind Säulenbündel.
Gelenke: Neck, Neck2, Tail1..4, Col (Orgel), Wing/WingTip, Leg*/Front*.
"""
from dragons._bausteine import *

PAL = palette(
    (0.37, 0.43, 0.57),            # g   Anthrazit (bläulich)
    light=(0.70, 0.95, 1.0),       # gl  helles Eis
    dark=(0.24, 0.28, 0.41),       # gd  Basalt
    darker=(0.11, 0.13, 0.20),     # gdd
    belly=(0.90, 0.98, 1.0),       # b   Schnee
    belly_dark=(0.32, 0.62, 0.95), # bd  Gletscherblau
    mouth=(0.95, 0.42, 0.40),
    eye=(1.0, 0.62, 0.14),         # am  Restglut
)
Q3 = 3 ** 0.5


def hexa(d, name, c, n, u, R, th, role, j):
    """Sechseck (Platte oder Säule): Mitte c, Achse n, flache Seite Richtung u, Eckradius R, Dicke th. 3 Quader."""
    n = norm(n)
    u = norm(vsub(u, vmul(n, dot(u, n))))
    v = cross(n, u)
    for i in range(3):
        a = math.radians(60 * i)
        x = vadd(vmul(u, math.cos(a)), vmul(v, math.sin(a)))
        d.add(f"{name}{'abc'[i]}", "box", (R * Q3, R, th), c, cols(x, cross(n, x), n), role, j)


def saeule(d, name, a, b, R, role, j, u=(1, 0, 0), kopf=None):
    """Sechseck-Säule von a nach b, kopf = Farbrolle der Kappe."""
    v = norm(vsub(b, a))
    hexa(d, name, vlerp(a, b, 0.5), v, u, R, vlen(vsub(b, a)), role, j)
    if kopf:
        d.add(f"{name}k", "box", (R * 1.15, R * 1.15, 0.14), vadd(b, vmul(v, 0.03)), rot_to_dir(v), kopf, j)


def build():
    d = Dino("Hexaglace", PAL, "Ceratopsian", 0.75)
    d.joint("Body", "Root", (-0.4, 0, 1.9))
    torso(d, [(-2.6, 0, 1.75), (-1.2, 0, 1.75), (0.5, 0, 2.0), (1.45, 0, 2.55)], [(1.5, 1.1), (1.35, 1.0), (2.15, 1.6), (1.2, 1.1)],
          n=4, belly="b", belly2="gl", shoulder="gl")
    # Orgel: in der Mitte am höchsten, nach aussen und hinten gestaffelt (von vorne UND von der Seite lesbar)
    d.joint("Col", "Body", (-1.9, 0, 2.2))
    for i, (x, y, z0, z1, r) in enumerate(((-1.75, 0, 1.9, 6.3, 0.54), (-1.95, 0.84, 1.8, 5.5, 0.5), (-2.2, 1.58, 1.5, 4.6, 0.46))):
        for sd, s in SIDES if y else (("", 1),):
            eis = i == 1
            a, b = (x, y * s, z0), (x - 0.6, y * s * 1.12, z1)
            saeule(d, f"or{i}{sd}", a, b, r, "gl" if eis else "gd", "Col", kopf="b" if eis else "am")
            if i == 0:                                         # Pfeifenmund
                d.box(f"om{i}{sd}", (0.1, r * 0.9, r * 0.5), vadd(vlerp(a, b, 0.55), (r * 0.87, 0, 0)), "bd" if eis else "gdd", "Col", rot=pitch(9))
    # Hals und Kopf
    N = smooth([(1.25, 0, 2.45), (2.0, 0, 3.1), (2.15, 0, 3.95), (2.75, 0, 4.5)], 3)
    J = ["Neck", "Neck2", "Neck2"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    for i in range(3):
        a, b, w = N[i], N[i + 1], (1.15, 1.0, 0.88)[i]
        f = norm(cross((0, 1, 0), vsub(b, a)))
        d.beam(f"ne{i}", a, b, w, w, "g", J[i], up=f, extend=0.26 * w)
        o = vmul(f, w * 0.5)
        d.beam(f"nb{i}", vadd(a, o), vadd(b, o), w * 0.62, 0.15, "b" if i % 2 else "gl", J[i], up=f)
    k = dhead(d, (2.9, 0, 4.2), pitch(-6), 1.4, parent="Neck2", jaw_open=14, skull=(0.95, 0.96, 0.66), snout=(0.92, 0.64, 0.38), bridge=0.72, taper=0.82,
              nose="bump", brow=18, eye=1.15, eye_z=0.56, upper=1, lower=0, tooth=0.14, fang=0.0, jaw=(1.0, 0.23), cheek=False, top="gd", under="b")
    for sd, s in SIDES:
        saeule(d, f"ho{sd}", k.p((-0.08, s * 0.3, 0.5)), k.p((-0.62, s * 0.62, 1.25)), 0.29, "gl", "Head", u=(0, 1, 0), kopf="b")   # Säulenstümpfe
        horn(d, f"ha{sd}", k.p((k.a["xe"] - 0.2, s * 0.26, 0.0), True), k.dir((0.1, 0.2 * s, 1)), 0.5, 0.15, 1, 0, (0, 1, 0), "w", "w", "Jaw", 0.7)
        k.blade(f"oh{sd}", (-0.15, s * 0.46, 0.3), (-0.8, s * 0.95, 0.2), 0.42, (0.3, 0, 1), 0.12, "bd")
    # Beine: vorne weit gestellt, hinten Säulenbündel
    for sd, s in SIDES:
        drake_leg(d, sd, s, (0.7, 1.0, 2.05), (0.65, 1.8, 1.45), (1.35, 1.95, 0.0), 0.86, names=("FrontUpper", "FrontLower", "FrontFoot"),
                  pre="v", front=True, claw=0.3, dark="gd", toes=2)
        ju, jf = f"LegUpper{sd}", f"Foot{sd}"
        d.joint(ju, "Body", (-2.1, 1.0 * s, 1.9)), d.joint(jf, ju, (-1.4, 1.35 * s, 0.4))
        saeule(d, f"la{sd}", (-2.3, 1.3 * s, -0.12), (-2.2, 1.05 * s, 2.3), 0.64, "gd", ju)
        saeule(d, f"lb{sd}", (-1.35, 1.45 * s, -0.12), (-1.4, 1.35 * s, 1.25), 0.54, "gl", jf, kopf="b")
        for i in range(2):
            d.spike(f"lk{sd}{i}", 0.26, 0.5, (-0.95, (1.25 + 0.4 * i) * s, 0.04), (1, 0.1 * s, -0.15), "w", jf)
    # Flügel: sieben Sechseck-Platten als Wabe, Arm an der Vorderkante
    S = (0.6, 0.85, 2.75)
    u = norm((-0.05, 0.72, 0.69))
    v = (-0.86, 0.12, -0.48)
    v = norm(vsub(v, vmul(u, dot(u, v))))
    n = cross(u, v)
    R = 0.94

    def W(a, b, s, h=0.0):
        return mirror(vadd(S, vadd(vmul(u, a), vadd(vmul(v, b), vmul(n, h)))), s)
    zellen = [(1.75 + Q3 * R * i, 0.85, i) for i in range(4)] + [(1.75 + Q3 * R * (i + 0.5), 0.85 + 1.5 * R, 4 + i) for i in range(3)]
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", W(0, 0, s)), d.joint(jt, jw, W(3.4, 0, s))
        d.beam(f"wu{sd}", W(-0.2, 0, s), W(3.4, -0.1, s), 0.42, 0.42, "g", jw, extend=0.2)
        d.beam(f"wv{sd}", W(3.4, -0.1, s), W(6.5, 0.05, s), 0.3, 0.3, "g", jt, extend=0.2)
        d.spike(f"wk{sd}", 0.34, 0.95, W(3.4, 0, s), mirror(vadd(vmul(v, -1), (0.4, 0, 0.2)), s), "gl", jt)
        tri(d, f"wr{sd}", W(-0.1, 0.0, s), W(1.6, 0.0, s), W(1.75, 2.0, s), 0.1, "bd", jw)
        tri(d, f"wq{sd}", W(-0.1, 0.0, s), W(1.75, 2.0, s), mirror((-1.0, 0.7, 2.0), s), 0.1, "bd", jw)
        for a, b, i in zellen:
            hexa(d, f"wx{sd}{i}", W(a, b, s, 0.05 * (i % 3)), mirror(n, s), mirror(u, s), R, 0.16, "gl" if i % 2 == 0 else "gd",
                 jw if i in (0, 1, 4) else jt)
    # Schwanz: unten durch, dann hoch; Spitze aus gestapelten Sechseck-Platten
    T = smooth([(-2.7, 0, 1.6), (-3.7, 0, 0.95), (-4.9, 0, 0.8), (-5.8, 0, 1.5), (-6.2, 0, 2.5)], 4)
    J = [f"Tail{i}" for i in (1, 2, 3, 4)]
    for i in range(4):
        d.joint(J[i], J[i - 1] if i else "Body", T[i])
    tube(d, "ta", T, [(1.05, 0.95), (0.84, 0.76), (0.64, 0.58), (0.46, 0.44)], "g", J)
    t = norm(vsub(T[4], T[3]))
    for i, (r, ro) in enumerate(((0.62, "gd"), (0.78, "gl"), (0.6, "gd"), (0.4, "gl"))):
        hexa(d, f"ts{i}", vadd(T[4], vmul(t, 0.05 + 0.29 * i)), t, (0, 1, 0), r, 0.32, ro, "Tail4")
    return finish(d, never=("or", "wx", "ts", "la", "lb", "ne", "ta"))

"""Pentacobra – Hybrid Septahydra + Slithik, Mythic. Kurzer kräftiger Leib auf vier Beinen, fünf aufgerichtete Kobra-Hälse.

Erkennungsmerkmal: fünf breite Kobra-Hauben im Halbkreis, jede mit leuchtendem Augenmuster. Stirnjuwelen statt Hörner,
Rassel am Schwanz. Burgunderrot mit Sandgold, ohne Flügel.
Gelenke: Hauptkopf Neck..Neck3, Head, Jaw; Nebenköpfe H1..H4 (von links nach rechts) mit H1Neck, H1Neck2, H1Head, H1Jaw;
Hauben am letzten Halsstück; Leg*/Front*, Tail1..3, Rattle (Rassel).
"""
from dragons._bausteine import *

PAL = palette(
    (0.70, 0.12, 0.25),            # g   Burgunder
    light=(0.88, 0.28, 0.32),      # gl  helles Rot
    dark=(0.48, 0.06, 0.19),       # gd  dunkles Burgunder
    darker=(0.22, 0.03, 0.12),     # gdd
    belly=(1.0, 0.87, 0.58),       # b   Sandgold hell
    belly_dark=(0.96, 0.69, 0.22), # bd  Sandgold
    mouth=(0.98, 0.50, 0.50),
    eye=(0.32, 1.0, 0.82),         # am  Leuchtaugen
)

def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")

#                Halswurzel          Haubenmitte        Blick (Grad)  Grösse
HEADS = (((1.25, 0.85, 2.65), (2.7, 3.35, 5.35), 24, 0.92), ((0.6, 0.6, 3.1), (0.95, 2.5, 7.7), 13, 0.98), ((0.1, 0.0, 3.2), (-0.1, 0.0, 9.2), 0, 1.15),
         ((0.6, -0.6, 3.1), (0.95, -2.5, 7.7), -13, 0.98), ((1.25, -0.85, 2.65), (2.7, -3.35, 5.35), -24, 0.92))


def build():
    d = Dino("Pentacobra", PAL, "Sauropod", 0.8)
    d.joint("Body", "Root", (-0.7, 0, 2.3))
    torso(d, [(-2.3, 0, 2.1), (-1.1, 0, 2.35), (0.3, 0, 2.55), (1.3, 0, 2.85)], [(1.8, 1.65), (1.75, 1.6), (2.7, 2.15), (2.2, 1.7)], n=5, belly="b", belly2="bd", keel=0.2)
    for p in d.parts:
        if p.name == "tb1":
            p.role = "pd"
    f = Frame((1.75, 0, 2.55), pitch(20))                        # Brustschild aus Sandgold
    d.box("bs0", (0.3, 1.5, 1.3), (0, 0, 0), "b", frame=f)
    gem(d, "bs2", f.p((0.22, 0, 0.05)), f.dir((0, 0, 1)), f.dir((1, 0, 0)), 0.6, 0.2, "am")
    for i, (x, z, h) in enumerate(((-0.55, 3.25, 0.7), (-1.4, 3.05, 0.65), (-2.15, 2.8, 0.55))):
        blade(d, f"ba{i}", (x + 0.2, 0, z - 0.15), (x - 0.5, 0, z + h), 0.8, (0, 1, 0), 0.2, "bd")
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.95, 0.95, 2.35), (-1.95, 1.3, 1.3), (-2.0, 1.4, 0.2), 1.25, dark="gd", nail="b", toes=2, claw=0.29, scale="bd")
        drake_leg(d, sd, s, (0.75, 1.2, 2.35), (0.75, 1.5, 1.3), (1.0, 1.6, 0.19), 1.15, ("FrontUpper", "FrontLower", "FrontFoot"), dark="gd", nail="b", toes=2, claw=0.29, pre="v", front=True, scale="bd")
    for p in d.parts:                                            # Goldschuppen klar aussen auf dem Schenkel
        if p.name[1:3] == "sc" and p.name[0] in "lv":
            p.size = (p.size[0] * 0.8, 0.3, p.size[2] * 0.8)
            p.pos = vadd(p.pos, (0, 0.05 if p.pos[1] > 0 else -0.05, 0.06))
    # Schwanz mit Rassel, Spitze steil nach oben
    T = smooth([(-2.6, 0, 2.05), (-3.9, 0, 1.35), (-5.2, 0, 1.0), (-6.2, 0, 1.5), (-6.5, 0, 2.6)], 6)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail3"]
    for i, t in enumerate((0, 2, 4)):
        d.joint(f"Tail{i + 1}", "Body" if i == 0 else f"Tail{i}", T[t])
    tube(d, "ta", T, [(1.4, 1.35), (1.14, 1.1), (0.92, 0.88), (0.74, 0.72), (0.58, 0.56), (0.44, 0.44)], "g", J, extend=0.16, role2="gd")
    j = d.joint("Rattle", "Tail3", T[6])
    v = norm((-0.12, 0, 1))
    for i, w in enumerate((0.7, 0.82, 0.72, 0.56, 0.38)):
        d.add(f"ra{i}", "box", (w, w, 0.36), vadd(T[6], vmul(v, 0.12 + 0.36 * i)), mmul(rot_to_dir(v), yaw(45 * (i % 2))), "b" if i % 2 else "bd", j)

    for n, (B, C, ang, sc) in enumerate(HEADS):
        mid = n == 2
        i = n if n < 2 else n - 1
        jn = ["Neck", "Neck2", "Neck2", "Neck3"] if mid else [f"H{i + 1}Neck", f"H{i + 1}Neck", f"H{i + 1}Neck2", f"H{i + 1}Neck2"]
        jh, jj = ("Head", "Jaw") if mid else (f"H{i + 1}Head", f"H{i + 1}Jaw")
        fw = (math.cos(math.radians(ang)), math.sin(math.radians(ang)), 0)      # Blickrichtung
        sidev = (-fw[1], fw[0], 0)
        up = norm(vadd((0, 0, 1), vmul(fw, -0.12)))
        front = norm(vadd(fw, (0, 0, 0.12)))
        lo, hi = vadd(C, vmul(up, -1.25 * sc)), vadd(C, vmul(up, 0.85 * sc))
        P = bez(B, vadd(B, (1.1, C[1] * 0.22, (C[2] - B[2]) * 0.16)), vadd(lo, vadd(vmul(up, -0.9), vmul(fw, 0.35))), lo, 3) + [hi]
        d.joint(jn[0], "Body", P[0]), d.joint(jn[2], jn[0], P[1 if mid else 2])
        if mid:
            d.joint(jn[3], jn[2], P[3])
        for t, w in enumerate((1.02, 0.9, 0.78, 0.62)):
            w *= sc
            v = norm(vsub(P[t + 1], P[t]))
            fr = norm(vsub(fw, vmul(v, dot(fw, v))))
            d.beam(f"n{n}a{t}", P[t], P[t + 1], w, w, "g", jn[t], up=fr, extend=0.24 * w)
            o = vmul(fr, w * 0.5)
            if t > 1:
                d.beam(f"n{n}b{t}", vadd(P[t], o), vadd(P[t + 1], o), w * 0.62, 0.16, "b", jn[t], up=fr)
        # Haube: je Seite zwei Flächen, Goldrand oben, leuchtendes Auge
        j = jn[3]
        at = lambda y, z, x=0.0: vadd(C, vadd(vmul(sidev, y * sc), vadd(vmul(up, z * sc), vmul(front, x * sc))))  # noqa: E731
        for e, s in enumerate((1, -1)):
            a, b, c, g = at(0.0, 1.45, -0.2), at(1.3 * s, 0.95, 0.06), at(1.5 * s, -0.1, 0.12), at(0.1 * s, -1.75, -0.05)
            tri(d, f"n{n}h{e}", a, b, c, 0.17, "gl", j)
            tri(d, f"n{n}i{e}", a, c, g, 0.17, "gd", j)
            d.beam(f"n{n}r{e}", b, c, 0.16, 0.24, "bd", j, up=front, extend=0.12)
            m, v2 = at(0.86 * s, 0.12, 0.09), up
            gem(d, f"n{n}o{e}", m, v2, front, 1.12 * sc, 0.32, "b", j)
            gem(d, f"n{n}q{e}", m, v2, front, 0.66 * sc, 0.42, "am", j)
        k = dhead(d, vadd(hi, vmul(fw, 0.12)), rot(yaw(ang), pitch(-9)), 1.12 * sc, j=jh, jj=jj, parent=j, pre=f"h{n}", jaw_open=20 if n % 2 else 13, lite=True,
                  skull=(0.86, 0.86, 0.56), snout=(0.86, 0.6, 0.3), bridge=0.75, nose=None, brow=16, upper=1, lower=0, fang=1.5, tooth=0.2, top="gd", jaw=(0.93, 0.17))
        eyes(d, k, 0.86, 1.05, 0.31, pre=f"h{n}")
        d.remove(lambda p: p.name.startswith((f"h{n}au", f"h{n}roof")) and not mid)
        for p in d.parts:
            if p.name == f"h{n}ji":
                p.role = "p"
        gem(d, f"h{n}j", k.p((0.18, 0, 0.58)), k.dir((1, 0, 0)), k.dir((0, 0, 1)), 0.62 * sc, 0.24, "am", jh)
    return finish(d, never=("n", "ra", "ta", "tr", "tk", "bs", *(f"h{i}{q}" for i in range(5) for q in ("sk", "sn")), "lsh", "ltk", "lth", "lfe", "vsh", "vth", "vtk"))

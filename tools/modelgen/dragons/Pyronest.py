"""Pyronest – Hybrid Phoenash + Emberchick (Feuer), Legendary, Grösse 7. Glutvogel-Drache thront auf seinem brennenden Nest.

Erkennungsmerkmal: rundes Reisignest mit Flammen, vorne drei glühende Eier. Darüber breitet er zwei runde Federflügel wie ein
Schutzdach tief aus, der breite Schwanzfächer liegt auf dem Nestrand, auf dem Kopf ein Schopf aus drei Kringelfedern.
Gelenke: Neck, Neck2, Crest1..3, Wing/WingTip, LegUpper/LegLower/Foot, Tail1, TailFan, Egg1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.74, 0.10),             # g   Safrangelb
    light=(1.0, 0.50, 0.08),       # gl  Orange
    dark=(0.88, 0.22, 0.10),       # gd  Glutrot
    darker=(0.40, 0.15, 0.11),     # gdd dunkles Reisig
    belly=(1.0, 0.94, 0.72),       # b   Daunen hell
    belly_dark=(0.62, 0.27, 0.15), # bd  Reisig braunrot
    mouth=(0.95, 0.40, 0.34),
    eye=(1.0, 0.90, 0.36),         # am  Glut
)


def leib(d, Q, n, hip, chest, bevel=1.0, **kw):
    """Körper aus Stützpunkten (x, y, z, Breite, Höhe) Schwanzspitze -> Kopf; hip/chest = Index von Hüfte und Halsansatz."""
    pts = [q[:3] for q in Q]
    acc = [0.0]
    for a, b in zip(pts, pts[1:]):
        acc.append(acc[-1] + vlen(vsub(b, a)))
    U = [a / acc[-1] for a in acc]

    def size(u):
        for i in range(len(Q) - 1):
            if u <= U[i + 1] or i == len(Q) - 2:
                f = min(1.0, max(0.0, (u - U[i]) / (U[i + 1] - U[i])))
                return tuple(Q[i][k] + (Q[i + 1][k] - Q[i][k]) * f for k in (3, 4))
    S = serpent(d, smooth(pts, n), size, body=(U[hip], U[chest]), **kw)
    for i, q in enumerate(S):
        if q["w"] > bevel:
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), "g", q["j"])
    return S


def eyes(d, k, W, e=1.2, z=0.36):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.065 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def ferse(d):
    """Ferse minimal schmaler als der Lauf: kein Flackern."""
    for p in d.parts:
        if p.name[1:3] == "fe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)


def build():
    d = Dino("Pyronest", PAL, "Avian", 0.8)
    Q = [(-1.9, 0, 2.7, 0.9, 0.8), (-0.9, 0, 3.0, 1.5, 1.5), (0.2, 0, 3.7, 1.75, 1.8), (0.95, 0, 4.9, 1.25, 1.3), (1.0, 0, 6.2, 0.86, 0.92), (0.85, 0, 7.3, 0.72, 0.78),
         (1.5, 0, 8.15, 0.68, 0.72)]
    S = leib(d, Q, 10, 1, 3, bevel=1.15, tails=1, necks=2, ring=None, fin="gd", fin_h=0.5, fin_every=2, belly="b", up=(-0.5, 0, 1))
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.18)), pitch(-7), 1.5, parent=S[-1]["j"], jaw_open=18, skull=(0.92, 0.86, 0.64), snout=(0.95, 0.52, 0.36), bridge=0.8,
              taper=0.7, nose="flat", brow=18, eye=1.2, upper=2, lower=1, fang=1.0, cheek=False, top="gd", lip="gdd", under="b", hook=0.26)
    d.remove(lambda p: p.name in ("hbrt", "hroof", "hju", "su0", "su1") or p.name[:3] in ("sf0", "sf2"))
    eyes(d, k, 0.86, 1.2, 0.36)
    # Schopf: drei Kringelfedern, die sich nach vorne einrollen
    for i, (y, r, L) in enumerate(((0.0, 0.52, 1.25), (0.34, 0.42, 0.9), (-0.34, 0.42, 0.9))):
        j = f"Crest{i + 1}"
        a = (-0.2, y * 0.8, 0.5)
        d.joint(j, "Head", k.p(a))
        P = [a, (-0.5, y * 1.5, 0.6 + L * 0.7)]
        c = (-0.5 + r * 0.8, y * 2.0, 0.6 + L)
        P += [(c[0] + r * math.cos(math.radians(g)), c[1], c[2] + r * math.sin(math.radians(g))) for g in (150, 70, -10, -95)]
        for q in range(5):
            w = 0.42 - 0.03 * q
            d.beam(f"cr{i}{q}", k.p(P[q]), k.p(P[q + 1]), w, w, "gd" if q < 2 else "gl" if q < 4 else "am", j, extend=0.12)
    # Flügel: runder Fächer, tief wie ein Dach über das Nest gehalten
    nr = norm((0.68, 0.62, 0.3))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    A, E, W = (0.5, 0.8, 4.9), (-0.25, 2.1, 5.75), (-0.75, 3.5, 5.6)
    u, w = fit((-0.6, 0.7, 0.35)), fit((0.1, 0.1, -1))
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        n = mirror(nr, s)
        d.joint(jw, "Body", mirror(A, s)), d.joint(jt, jw, mirror(W, s))
        d.beam(f"wa{sd}", mirror(A, s), mirror(E, s), 0.62, 0.62, "g", jw, extend=0.3)
        d.beam(f"wb{sd}", mirror(E, s), mirror(W, s), 0.52, 0.52, "g", jw, extend=0.35)
        gem(d, f"wj{sd}", vadd(mirror(W, s), vmul(n, 0.1)), (0, 0, 1), n, 0.95, 0.6, "gd", jt)
        G = ((-14, W, 3.5), (8, W, 3.7), (30, W, 3.75), (52, W, 3.7), (74, W, 3.6), (86, vlerp(W, E, 0.5), 3.5), (92, vlerp(W, E, 1.0), 3.3), (98, vlerp(E, A, 0.5), 2.9))
        for i, (g, p, L) in enumerate(G):
            g = math.radians(g)
            v = vadd(vmul(u, math.cos(g)), vmul(w, math.sin(g)))
            h = lambda x, o=0.0: mirror(vadd(vadd(p, vmul(v, x)), vmul(nr, 0.04 * i - 0.1 + o)), s)  # noqa: E731,B023
            j = jt if i < 5 else jw
            plate(d, f"wf{sd}{i}", h(0.0), h(L * 0.5), 0.98, 0.12, n, "g", j)
            plate(d, f"wg{sd}{i}", h(L * 0.42), h(L * 0.85), 1.3, 0.17, n, "gl", j)
            plate(d, f"wh{sd}{i}", h(L * 0.78), h(L), 0.92, 0.22, n, "gd", j)
    # Beine: Krallen fassen den Nestrand
    for sd, s in SIDES:
        drake_leg(d, sd, s, (0.3, 0.85, 3.3), (0.7, 1.5, 2.45), (1.25, 2.05, 1.72), 0.92, dark="gl", nail="gdd", claw=0.36, bend=0.6, scale="gl")
    ferse(d)
    # Schwanzfächer über dem Nestrand
    d.joint("TailFan", "Tail1", (-1.9, 0, 2.7))
    for i in range(7):
        a = math.radians(-66 + 22 * i)
        v = norm((-0.86 * math.cos(a), math.sin(a) * 1.0, 0.75 * math.cos(a) + 0.1))
        n = norm(cross(v, cross((0.7, 0, 0.8), v)))
        L = 3.3 - 0.12 * abs(i - 3)
        p = vadd((-1.7, 0, 2.75), vmul(n, 0.04 * (i % 2)))
        h = lambda x: vadd(p, vmul(v, x))  # noqa: E731,B023
        plate(d, f"ta{i}", h(0), h(L * 0.55), 0.8, 0.13, n, "g", "TailFan")
        plate(d, f"tb{i}", h(L * 0.5), h(L * 0.86), 1.2, 0.19, n, "gl", "TailFan")
        plate(d, f"tc{i}", h(L * 0.8), h(L), 0.86, 0.24, n, "gd", "TailFan")
    # Nest: zwei Lagen dicker Äste, dunkler Boden
    for i in range(4):
        g = math.radians(45 * i)
        o = (math.cos(g) * 2.35, math.sin(g) * 2.35, 0.75)
        d.beam(f"nb{i}", vmul(o, -1)[:2] + (0.75,), o, 1.95, 1.3 + 0.02 * i, "gdd", "Body")
    for lage, (r, z, n, w, off) in enumerate(((2.55, 0.42, 8, 0.8, 0), (2.8, 1.02, 8, 0.72, 22.5), (2.6, 1.52, 8, 0.56, 0))):
        t = r * math.tan(math.pi / n) * (1.3 + 0.18 * lage)
        for i in range(n):
            g = math.radians(360 / n * i + off)
            c, q = (r * math.cos(g), r * math.sin(g)), (-math.sin(g), math.cos(g))
            dz = (0.1 + 0.06 * lage) * (1 if i % 2 else -1)
            d.beam(f"ne{lage}{i}", (c[0] - q[0] * t, c[1] - q[1] * t, z - dz), (c[0] + q[0] * t, c[1] + q[1] * t, z + dz), w, w, "bd" if (i + lage) % 3 else "gdd", "Body")
    # Flammen am Nestrand
    for i, g in enumerate((62, 98, 134, 180, 226, 262, 298)):
        g = math.radians(g)
        o = (math.cos(g), math.sin(g), 0)
        a = vadd(vmul(o, 2.75), (0, 0, 1.1))
        L = 2.1 if i % 2 == 0 else 1.6
        blade(d, f"fl{i}", a, vadd(a, vadd(vmul(o, 0.45), (0, 0, L))), 0.95, o, 0.2, "am" if i % 2 == 0 else "gl", "Body", mat="Neon")
    # drei glühende Eier vorne
    for i, (x, y, r) in enumerate(((2.45, 0.0, 0.76), (2.05, 1.28, 0.68), (2.05, -1.28, 0.68))):
        j = f"Egg{i + 1}"
        z = 2.3
        d.joint(j, "Body", (x, y, z))
        R0 = yaw((0, 28, -28)[i])                              # gestufte Schale, glühendes Band, Glutfleck
        for q, (w, h, dz, c) in enumerate(((1.2, 2.3, 0.0, "b"), (1.56, 1.6, 0.0, "b"), (1.64, 0.3, 0.05, "am"), (0.75, 2.7, 0.05, "b"))):
            d.box(f"e{'ghij'[q]}{i}", (r * w, r * w, r * h), (x, y, z + r * dz), c, j, rot=R0)
        d.add(f"ek{i}", "box", (r * 0.36, r * 0.36, 0.1), vadd((x, y, z + r * 0.5), mvec(R0, (r * 0.77, r * 0.3, 0))), mmul(R0, pitch(90)), "gl", j)
        d.add(f"el{i}", "box", (r * 0.3, r * 0.3, 0.1), vadd((x, y, z - r * 0.35), mvec(R0, (r * 0.77, -r * 0.35, 0))), mmul(R0, pitch(90)), "gl", j)
    return finish(d, first=("lcl", "vcl", "lto", "vto"), never=("hsk", "hsn", "hbr", "hbw", "hjw", "hau", "wf", "wg", "wh", "ta", "tb", "tc", "ne", "nb", "eg", "eh", "ei", "ej", "wa", "wb", "wj", "sb", "lt", "ls", "cr"))

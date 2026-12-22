"""Bastilion – Hybrid Blackgate + Verdrakon, Legendary. Burg-Drache auf vier Beinen, Leib kantig wie eine Mauer mit Taille.

Erkennungsmerkmal: vier runde Türmchen mit roten Kegeldächern auf dem Rücken. Flügel wie Zugbrücken aus Holzbohlen, an Ketten
aufgehängt; vier Zinnen als Krone; am Schwanz ein runder Turm mit roter Fahne. Cremeweisser Kalkstein.
Gelenke: Neck, Neck2, Wing/WingTip, Leg*/Front*, Tail1..4, Flag (Fahne).
"""
from dragons._bausteine import *

PAL = palette(
    (0.98, 0.94, 0.84),            # g   Kalkstein
    light=(0.93, 0.20, 0.17),      # gl  Dachrot
    dark=(0.80, 0.70, 0.54),       # gd  Sandstein Schatten
    darker=(0.27, 0.26, 0.32),     # gdd Eisen
    belly=(0.86, 0.58, 0.30),      # b   Holz hell
    belly_dark=(0.66, 0.40, 0.20), # bd  Holz dunkel
    mouth=(0.88, 0.26, 0.22),
    eye=(1.0, 0.74, 0.18),         # am  Fensterlicht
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
    for i, q in enumerate(S):                                    # Flanken runden
        if q["w"] > bevel:
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), "g", q["j"])
    return S


def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")


def polar(nr):
    """Flügelebene der linken Seite mit Normale nr: f(o, Winkel, r), Winkel 0 = oben, 90 = nach aussen/hinten, 180 = unten."""
    nr = norm(nr)
    e1 = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
    e2 = cross(e1, nr)

    def f(o, a, r, up=0.0):
        a = math.radians(a)
        return vadd(vadd(o, vmul(nr, up)), vadd(vmul(e1, r * math.cos(a)), vmul(e2, r * math.sin(a))))
    return f, nr


def kegel(d, name, c, w, h, role, j, up=(0, 0, 1), spin=0.0):
    """Spitzdach: 4 Eck-Pyramiden um eine Achse = echte Pyramide mit Seitenlänge w. c = Mitte der Grundfläche."""
    R0 = rot_to_dir(up)
    p = vadd(c, vmul(norm(up), h / 2))
    for i in range(4):
        d.add(f"{name}{i}", "pyramid", (w / 2, w / 2, h), p, mmul(R0, yaw(spin + 90 * i)), role, j)


def okta(d, name, c, w, h, role, j, up=(0, 0, 1), th=0.0, spin=0.0):
    """Achteck-Trommel aus 2 gekreuzten Quadern; th = Höhenunterschied (gegen Flackern)."""
    R0 = rot_to_dir(up)
    for i in range(2):
        d.add(f"{name}{i}", "box", (w * 0.924, w * 0.924, h - th * i), c, mmul(R0, yaw(spin + 45 * i)), role, j)

def turm(d, name, c, w, h, roof, j, win=1):
    """Rundes Türmchen: Schaft, Kranz, Kegeldach, Fenster. c = Mitte des Fusses."""
    okta(d, name + "s", vadd(c, (0, 0, h / 2)), w, h, "g", j, th=0.03, spin=22.5)
    okta(d, name + "k", vadd(c, (0, 0, h)), w * 1.24, 0.24, "gd", j, th=0.03, spin=22.5)
    kegel(d, name + "d", vadd(c, (0, 0, h + 0.1)), w * 1.34, roof, "gl", j, spin=45)


def build():
    d = Dino("Bastilion", PAL, "Armored", 0.86)
    Q = [(-6.5, 0, 3.5, 0.62, 0.62), (-6.1, 0, 2.3, 0.72, 0.72), (-4.8, 0, 1.95, 0.9, 0.9), (-3.2, 0, 2.6, 1.3, 1.3), (-1.9, 0, 3.3, 1.9, 1.95), (-0.4, 0, 3.4, 1.4, 1.45),
         (1.1, 0, 3.65, 2.15, 2.35), (2.25, 0, 4.8, 1.3, 1.4), (2.6, 0, 6.0, 1.06, 1.12), (3.25, 0, 6.9, 1.0, 1.02)]
    S = leib(d, Q, 14, 4, 7, 9, tails=4, necks=2, ring=None, fin=None, belly="gd")
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su3"))
    for i, q in enumerate(S):                                    # Mauerbänder und Steine
        R0 = cols(q["x"], q["y"], q["z"])
        if q["j"] == "Body":
            d.add(f"mb{i}", "box", (q["L"] * 1.02, q["w"] * 1.1, 0.25), q["at"](0, 0, q["h"] * 0.5 - 0.06), R0, "gd", "Body")
        elif i % 2 == 0:
            d.add(f"mb{i}", "box", (0.3, q["w"] * 1.14, q["h"] * 1.12), q["c"], R0, "gd", q["j"])
    k = dhead(d, (3.25, 0, 6.62), pitch(-5), 1.72, parent=S[-1]["j"], jaw_open=17, skull=(0.95, 0.96, 0.68), snout=(1.02, 0.66, 0.38), bridge=0.62, taper=0.88,
              nose="bump", brow=20, eye=1.2, upper=3, lower=2, fang=1.4, cheek=False, top="gd", lip="gd", under="gd", jaw=(0.95, 0.22))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "hsktop"))
    eyes(d, k, 0.96, 1.2, 0.36)
    k.box("kr", (0.92, 1.04, 0.2), (0.0, 0, 0.74), "gd")              # Krone: Mauerkranz mit vier Zinnen
    for i, (x, y) in enumerate(((0.3, 0.36), (0.3, -0.36), (-0.3, 0.36), (-0.3, -0.36))):
        k.box(f"kz{i}", (0.34, 0.34, 0.52), (x, y, 1.04), "g")
    for sd, s in SIDES:                                          # rote Schuppen-Schindeln hinter den Wangen
        for i, (z, L) in enumerate(((0.44, 1.0), (0.12, 0.8))):
            k.blade(f"sw{sd}{i}", (-0.12, s * 0.44, z), (-0.12 - L, s * 0.86, z + 0.12), 0.4, (0.3, 0, 1), 0.13, "gl")
    # vier Türmchen auf dem Rücken
    for i, (x, z, h) in enumerate(((0.05, 4.05, 2.7), (-2.0, 4.0, 2.3))):
        for sd, s in SIDES:
            turm(d, f"t{i}{sd}", (x, 0.66 * s, z - 0.35), 0.98, h, 1.6, "Body")
            d.box(f"tf{i}{sd}", (0.24, 0.12, 0.4), (x, (0.66 + 0.47) * s, z + h * 0.68 - 0.3), "am")
    for i, (x, z) in enumerate(((-0.65, 4.2), (-1.25, 4.2))):    # Wehrgang dazwischen
        d.box(f"zi{i}", (0.34, 0.9, 0.5), (x, 0, z + 0.05), "g")
    # Zugbrücken-Flügel
    f, nr = polar((0.66, 0.62, 0.2))
    O, A, B = (1.2, 1.05, 4.5), 74, 158                         # Holm und Bohlenrichtung
    for sd, s in SIDES:
        n = mirror(nr, s)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        H = [f(O, A, r) for r in (0, 2.6, 6.1)]
        d.joint(jw, "Body", mirror(O, s)), d.joint(jt, jw, mirror(H[1], s))
        for i in range(2):                                       # steinerner Holm
            w = 0.62 - 0.12 * i
            d.beam(f"wh{sd}{i}", mirror(H[i], s), mirror(H[i + 1], s), w, w, "g", (jw, jt)[i], up=n, extend=0.2)
        for i, L in enumerate((2.1, 2.5, 2.8, 3.0, 3.0, 2.8)):        # Bohlen
            r = 0.95 + 0.86 * i
            a = f(O, A, r)
            b = vadd(a, vsub(f(O, B, L), O))
            plate(d, f"wp{sd}{i}", mirror(a, s), mirror(b, s), 0.84, 0.15 + 0.02 * (i % 2), n, "b" if i % 2 == 0 else "bd", jw if i < 2 else jt)
        for i, q in enumerate((0.8, 1.75)):                       # Eisenbänder
            o = vsub(f(O, B, q), O)
            d.beam(f"we{sd}{i}", mirror(vadd(f(O, A, 0.6), o), s), mirror(vadd(f(O, A, 2.28), o), s), 0.26, 0.26, "gdd", jw, up=n)
            d.beam(f"wx{sd}{i}", mirror(vadd(f(O, A, 2.28), o), s), mirror(vadd(f(O, A, 5.65), o), s), 0.26, 0.26, "gdd", jt, up=n)
        # Torpfosten mit Kette zur Brückenspitze
        p0, p1, t = O, f(O, 6, 2.2), f(O, A, 5.7)
        d.beam(f"wo{sd}", mirror(p0, s), mirror(p1, s), 0.36, 0.36, "gd", jw, up=n)
        d.box(f"wz{sd}", (0.52, 0.52, 0.28), mirror(p1, s), "gl", jw)
        for i in range(8):                                       # Kettenglieder, abwechselnd gedreht
            u0, u1 = i / 8, (i + 1.12) / 8
            sag = lambda u: vadd(vlerp(p1, t, u), (0, 0, -0.55 * 4 * u * (1 - u)))  # noqa: E731
            d.beam(f"wc{sd}{i}", mirror(sag(u0), s), mirror(sag(u1), s), 0.3 if i % 2 else 0.12, 0.12 if i % 2 else 0.3, "gdd", jw if i < 4 else jt, up=n)
        drake_leg(d, sd, s, (-1.85, 0.95, 3.1), (-1.85, 1.15, 1.75), (-1.95, 1.2, 0.2), 1.25, dark="gd", nail="gdd", claw=0.27, foot=1.05)
        drake_leg(d, sd, s, (1.05, 1.08, 3.3), (1.05, 1.25, 1.8), (1.2, 1.28, 0.19), 1.16, ("FrontUpper", "FrontLower", "FrontFoot"), dark="gd", nail="gdd", claw=0.27, pre="v", front=True)
        for i, (x, z) in enumerate(((0.0, 0.3), (0.34, -0.1), (-0.34, -0.1))):   # Mauersteine
            if i < 2:
                d.box(f"st{sd}{i}", (0.52, 0.14, 0.26), (1.05 + x, 1.68 * s, 3.1 + z), "gd", f"FrontUpper{sd}")
            d.box(f"su{sd}x{i}", (0.52, 0.14, 0.26), (-1.7 + x, 1.62 * s, 2.95 + z), "gd", f"LegUpper{sd}")
    # Schwanzturm mit Fahne
    e = vadd(Q[0][:3], (0, 0, -0.2))
    J = S[0]["j"]
    okta(d, "zs", vadd(e, (0, 0, 0.75)), 1.15, 1.5, "g", J, th=0.03, spin=22.5)
    okta(d, "zk", vadd(e, (0, 0, 1.5)), 1.42, 0.3, "gd", J, th=0.03, spin=22.5)
    for i in range(4):
        a = math.radians(45 + 90 * i)
        d.box(f"zz{i}", (0.34, 0.34, 0.42), vadd(e, (0.5 * math.cos(a), 0.5 * math.sin(a), 1.82)), "g", J, rot=yaw(45))
    for sd, s in SIDES:
        d.box(f"zf{sd}", (0.24, 0.1, 0.46), vadd(e, (0, 0.57 * s, 0.85)), "am", J)
    j = d.joint("Flag", J, vadd(e, (0, 0, 1.6)))
    d.beam("fm", vadd(e, (0, 0, 1.5)), vadd(e, (0, 0, 3.75)), 0.14, 0.14, "gdd", j)
    tri(d, "ff", vadd(e, (0, 0, 3.7)), vadd(e, (0, 0, 2.6)), vadd(e, (-1.75, 0, 3.15)), 0.12, "gl", j)
    return finish(d, never=("wh", "wp", "wo", "wc", "t0", "t1", "hkr", "hkz", "hau", "hsk", "z", "f", "sb", "lth", "ltk", "lsh", "lfe", "vth", "vtk", "vsh", "hk"))

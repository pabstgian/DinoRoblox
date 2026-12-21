"""Phoenash – Feuer-Insel, Legendary, Grösse 7. Feuervogel mit sehr langen Schweiffedern.

Erkennungsmerkmal: im Auffliegen, Flügel steil nach oben, hinter ihm fünf lange geschwungene Schweifbänder mit
Flammenspitzen (länger als der ganze Körper). Drachenkopf mit Hakenschnauze und Flammenkamm.
Gelenke: Tail1 trägt die Schweifbänder Str1..5 (Ansatz) und StrTip1..5 (Ende).
"""
from dragons._bausteine import *

PAL = palette(
    (0.86, 0.20, 0.09),            # g   Glutrot
    light=(1.0, 0.52, 0.10),       # gl  Orange
    dark=(0.56, 0.08, 0.09),       # gd  Dunkelrot
    darker=(0.21, 0.15, 0.16),     # gdd Asche/Kohle
    belly=(1.0, 0.80, 0.32),       # b   Goldgelb
    belly_dark=(0.90, 0.58, 0.16),
    eye=(1.0, 0.90, 0.30),         # am  Neon-Gelb
)


def build():
    d = Dino("Phoenash", PAL, "Avian", 1.05)
    pts = [(-1.75, 2.0), (-1.05, 2.3), (-0.3, 2.75), (0.5, 3.35), (0.95, 4.0), (1.2, 4.6)]
    wh = [(0.62, 0.55), (0.95, 0.95), (1.05, 1.1), (0.7, 0.74), (0.5, 0.54)]
    spine(d, pts, wh, 1, 2, 2, tail_joints=1, belly_from=1, stripes_on=(), scales_on=(), muscles_on=(), hip_u=0.35,
          shoulder_u=0.85, profile=("keel", "round"), profile_on=("body",), keel_h=0.16, belly_drop=0.22)
    d.remove(lambda p: "bp" in p.name)
    k = dhead(d, vadd(d.anchors["neck_end"], (0.1, 0, -0.1)), pitch(-6), 0.82, parent=d.spine.last_neck_joint,
              jaw_open=20, skull=(0.85, 0.74, 0.62), snout=(0.85, 0.44, 0.36), bridge=0.85, taper=0.72, nose="flat",
              brow=24, eye=1.1, upper=2, lower=2, tooth=0.13, fang=0.8, jaw=(0.9, 0.18), hook=0.3)
    for i, (y, a, L) in enumerate(((0, 0, 1.25), (0.2, 16, 1.0), (-0.2, -16, 1.0), (0, 0, 0.8))):
        # Flammenkamm: nach hinten wehende Zungen
        p0 = (-0.05 - 0.12 * (i == 4) + 0.3 * (i == 3), y, 0.58)
        v = norm((-1.0 if i != 3 else -0.75, math.sin(math.radians(a)) * 1.6, 0.75 if i < 4 else 0.1))
        k.blade(f"fl{i}", p0, vadd(p0, vmul(v, L)), 0.4, (0, 1, -0.6 * math.sin(math.radians(a))), 0.11,
                ("am", "gl", "gl", "gl", "b")[i])
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.1, s * 0.34, 0.5), (-0.75, s * 0.4, 0.55), 0.85, 0.17, 2, -20, (0, -1, 0), "gdd", "b")
        k.blade(f"wa{sd}", (0.0, s * 0.38, 0.15), (-0.7, s * 0.72, -0.05), 0.36, (0, 1, 0.3), 0.06, "gl")
    # Brustgefieder: Flammenschuppen
    for i, (kind, u, w) in enumerate((("neck", 0.55, 0.5), ("neck", 0.15, 0.62), ("body", 0.82, 0.72))):
        q = along(d, kind, u)
        f = q["frame"]
        for n, y in enumerate((-0.5, 0.0, 0.5)):
            if i == 0 and n != 1:
                continue
            a = f.p((0.12, y * w * 0.8, -q["h"] / 2 - 0.03))
            blade(d, f"br{i}{n}", a, vadd(a, f.dir((-0.62, y * 0.12, -0.16))), w * 0.6, f.dir((0, 0, 1)), 0.08,
                  "gl" if (i + n) % 2 else "am", q["joint"])

    # Beine: angezogen, Krallen gespreizt
    for sd, s in SIDES:
        stump_leg(d, sd, s, (-0.55, 0.4, 2.1), (-0.15, 0.5, 1.6), (-0.5, 0.52, 1.02), 0.42, claw=0.4, main="g",
                  dark="gdd", foot=1.2, nail="w")

    # Flügel: steil nach oben, Schwungfedern als Flammen
    for sd, s in SIDES:
        S, E, W = ((0.35, 0.42, 3.35), (0.1, 1.25, 3.75), (0.55, 1.95, 4.6))
        S, E, W = mirror(S, s), mirror(E, s), mirror(W, s)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", S), d.joint(jt, jw, W)
        d.beam(f"wu{sd}", S, E, 0.34, 0.4, "g", jw, extend=0.15)
        d.beam(f"wo{sd}", E, W, 0.28, 0.36, "g", jw, extend=0.15)
        d.box(f"wk{sd}", (0.34, 0.3, 0.34), W, "gdd", jt)
        d.spike(f"wn{sd}", 0.16, 0.45, W, (0.9, 0.2 * s, 0.4), "w", jt)
        nrm = norm(cross(vsub(W, E), (-0.8, 0.1 * s, -0.4)))
        # Handschwingen: gefächert von steil oben bis hinten-aussen
        for i in range(6):
            t = i / 5
            v = norm((0.02 - 0.75 * t, (0.5 + 0.42 * math.sin(t * 2.2)) * s, 1.0 - 1.15 * t))
            L = (2.35, 2.75, 2.75, 2.45, 2.1, 1.75)[i]
            a = vadd(W, vmul(v, 0.05))
            c1, c2 = ("g", "gl") if i % 2 == 0 else ("gl", "am")
            feather(d, f"wp{sd}{i}", vadd(a, vmul(nrm, 0.03 * (i % 2))), v, nrm, L, 0.6, 0.07, c1, c2, jt, body=0.6)
        # Armschwingen
        for i in range(3):
            t = i / 2.4
            a = vlerp(W, S, 0.12 + 0.85 * t)
            v = norm((-0.95, (0.42 - 0.2 * t) * s, -0.3 - 0.2 * t))
            c1, c2 = ("gl", "am") if i % 2 == 0 else ("g", "gl")
            feather(d, f"ws{sd}{i}", vadd(a, vmul(nrm, 0.03 * (i % 2))), v, nrm, 1.75 - 0.12 * i, 0.68, 0.07, c1, c2, jw,
                    body=0.6)
        for i, t in enumerate((0.2, 0.75)):          # Deckfedern
            a = vlerp(W, E, t)
            blade(d, f"wd{sd}{i}", a, vadd(a, (-0.85, 0.12 * s, -0.2)), 0.7, nrm, 0.16, "gd", jw)

    # Schweif: 5 lange Bänder
    base = d.anchors["tail_tip"]
    for i, (yy, z1, z2, L) in enumerate(((0, 0.9, 1.7, 7.0), (0.75, 0.45, 0.95, 6.0), (-0.75, 0.45, 0.95, 6.0),
                                         (1.5, 0.2, 0.35, 4.7), (-1.5, 0.2, 0.35, 4.7))):
        y0 = yy * 0.22
        P = bez(vadd(base, (0.15, y0, 0.0)), vadd(base, (-L * 0.32, y0 + yy * 0.3, -0.9)),
                (base[0] - L * 0.62, yy * 1.1, z1 - 0.75), (base[0] - L * 0.9, yy * 1.35, z2), 5)
        js, jt = f"Str{i + 1}", f"StrTip{i + 1}"
        d.joint(js, "Tail1", P[0]), d.joint(jt, js, P[3])
        for t in range(5):
            v = norm(vsub(P[t + 1], P[t]))
            side = (0, 1, 0)
            nr = norm(cross(v, side))
            jn = js if t < 3 else jt
            w = 0.3 + 0.05 * t
            plate(d, f"st{i}{t}", vadd(P[t], vmul(v, -0.04)), vadd(P[t + 1], vmul(v, 0.04)), w, 0.09, nr,
                  "gdd" if t == 0 else "g" if t < 3 else "gl", jn)
            if t == 3 and i < 3:                      # Flammenzungen am Rand
                for e, sg in (("p", 1), ("m", -1)):
                    a = vadd(P[t], (0, sg * w * 0.3, 0))
                    tri(d, f"sb{i}{t}{e}", a, vadd(a, vmul(v, 0.55)), vadd(a, vadd(vmul(v, 0.9), (0, sg * 0.42, 0))),
                        0.07, "gl", jn)
        v = norm(vsub(P[5], P[4]))
        nr = norm(cross(v, (0, 1, 0)))
        e = P[5]
        for q, (ln, w, role) in enumerate(((1.5, 0.95, "gl"), (1.0, 0.55, "am"))):   # Flammenblatt
            o = e
            m = vadd(o, vmul(v, ln * 0.35))
            blade(d, f"se{i}{q}v", m, vadd(o, vmul(v, -0.1)), w, nr, 0.09 + 0.09 * q, role, jt)
            blade(d, f"se{i}{q}h", m, vadd(o, vmul(v, ln)), w, nr, 0.09 + 0.09 * q, role, jt)
    for p in d.parts:   # DinoArt malt auf Rumpfteile namens s<Zahl> Streifen; Drachen tragen ihr eigenes Muster
        if p.joint == "Body" and p.name[:1] == "s" and p.name[1:].isdigit():
            p.name = "rumpf" + p.name[1:]
    return finish(d, never=("hfl", "hho", "hhk"))

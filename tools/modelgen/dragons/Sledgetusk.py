"""Sledgetusk – Hybrid Moltusk + Slidewyrm, Rare. Walross-Haltung: Brust hoch auf zwei Flossenarmen, Hinterleib schleift.

Erkennungsmerkmal: zwei riesige Elfenbein-Stosszähne, die im Bogen zum Boden laufen und dort Schlittenkufen mit Eisenbeschlag bilden.
Kurze kräftige Flossenflügel mit Eisenkante, zwei Stummelhörner, breite Schaufelflosse am Schwanz. Petrol mit Karamellbauch.
Gelenke: Neck, Neck2, FlipperFront*/FlipperTip*, Wing/WingTip, Tail1..2, Fluke (Schaufel). Die Kufen hängen am Kopf.
"""
from dragons._bausteine import *

PAL = palette(
    (0.10, 0.56, 0.64),            # g   Petrol
    light=(0.42, 0.86, 0.88),      # gl  helles Petrol (Flossenhaut)
    dark=(0.05, 0.38, 0.48),       # gd  dunkles Petrol
    darker=(0.04, 0.20, 0.30),     # gdd Tiefpetrol
    belly=(0.96, 0.66, 0.34),      # b   Karamell
    belly_dark=(0.60, 0.67, 0.80), # bd  Eisen
    mouth=(0.95, 0.42, 0.42),
    teeth=(1.0, 0.97, 0.88),       # w   Elfenbein
    eye=(1.0, 0.80, 0.22),         # am  Bernstein
)


def leib(d, Q, n, hip, chest, bevel=1.0, body=None, **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), kw.get("role", "g"), q["j"])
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


def build():
    d = Dino("Sledgetusk", PAL, "MarineReptile", 0.5)
    Q = [(-6.4, 0, 0.9, 0.7, 0.5), (-5.2, 0, 0.55, 1.0, 0.8), (-3.6, 0, 0.95, 1.65, 1.5), (-1.9, 0, 1.65, 2.25, 2.1), (-0.3, 0, 2.8, 2.35, 2.35), (0.8, 0, 4.2, 1.95, 2.0),
         (1.2, 0, 5.4, 1.4, 1.45), (1.8, 0, 6.3, 1.2, 1.2)]
    S = leib(d, Q, 10, 2, 5, bevel=1.4, tails=2, necks=2, ring=None, fin=None, up=(-0.5, 0, 1))
    for i, q in enumerate(S):                                    # breite Karamellbrust
        for p in d.parts:
            if p.name == f"su{i}":
                p.size = (p.size[0] * 1.06, q["w"] * 0.8, 0.3)
    k = dhead(d, (1.85, 0, 6.1), pitch(-4), 1.72, parent=S[-1]["j"], jaw_open=15, skull=(0.95, 0.98, 0.72), snout=(0.86, 0.74, 0.42), bridge=0.75, taper=0.86,
              nose="bump", brow=16, eye=1.2, upper=0, lower=1, fang=0, cheek=False, top="gd", lip="b", under="b", jaw=(0.86, 0.22))
    d.remove(lambda p: p.name in ("hbrt", "hroof", "hju", "hsktop"))
    eyes(d, k, 0.98, 1.3, 0.38)
    xe = k.a["xe"]
    k.box("mz", (0.5, 0.8, 0.3), (xe - 0.2, 0, 0.2), "b")   # Karamell-Schnauze
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.32, 0.62), (-0.5, s * 0.45, 0.85), 0.85, 0.32, 2, 14, (0, -1, 0), "bd", "w", 0.7)
        k.blade(f"oh{sd}", (-0.2, s * 0.44, 0.36), (-0.95, s * 0.95, 0.3), 0.46, (0.3, 0, 1), 0.13, "gl")
        # Stosszahn -> Kufe
        T = smooth([k.p((xe - 0.42, 0.36 * s, 0.1)), (4.25, 1.15 * s, 4.7), (4.75, 1.5 * s, 3.0), (4.45, 1.62 * s, 1.3), (3.2, 1.66 * s, 0.38), (1.4, 1.66 * s, 0.3), (-0.5, 1.66 * s, 0.34)], 8)
        for i in range(8):
            w = (0.58, 0.66, 0.68, 0.68, 0.62, 0.54, 0.44, 0.3)[i]
            d.beam(f"st{sd}{i}", T[i], T[i + 1], w, w, "w", "Head", up=(1, 0, 0.4) if i < 4 else (0, 0, 1), extend=0.18)
        for i in range(4, 8):                                    # Eisenbeschlag aussen/unten am Bogen
            a, b = T[i], T[i + 1]
            t = norm(vsub(b, a))
            o = norm(cross((0, 1, 0), t))
            o = o if o[2] < 0 else vmul(o, -1)
            w = (0.62, 0.54, 0.44, 0.3)[i - 4]
            d.beam(f"si{sd}{i}", vadd(a, vmul(o, w * 0.5)), vadd(b, vmul(o, w * 0.5)), w * 0.62, 0.2, "bd", "Head", up=o, extend=0.05)
        # Flossenarm
        A, B, C = (0.75, 1.05 * s, 3.9), (0.5, 2.3 * s, 2.5), (0.9, 2.75 * s, 0.55)
        j1, j2 = f"FlipperFront{sd}", f"FlipperTip{sd}"
        d.joint(j1, "Body", A), d.joint(j2, j1, C)
        d.beam(f"fa{sd}", vadd(A, (0, -0.2 * s, 0.25)), B, 1.05, 1.15, "g", j1, up=(1, 0, 0), extend=0.15)
        d.beam(f"fb{sd}", B, C, 0.72, 0.9, "g", j1, up=(1, 0, 0), extend=0.3)
        gem(d, f"fg{sd}", vadd(vlerp(A, B, 0.45), (0, 0.42 * s, 0.42)), (0, 0.6 * s, -0.7), (0, 0.7 * s, 0.6), 0.8, 0.22, "b", j1)
        d.box(f"fc{sd}", (0.95, 0.9, 0.44), vadd(C, (0.15, 0.05 * s, -0.3)), "gd", j2)
        for i, (vx, vy, L) in enumerate(((1.0, 0.1, 1.9), (0.75, 0.75, 1.9), (0.1, 1.0, 1.6))):
            v = norm((vx, vy * s, -0.04))
            a = vadd(C, (0.15, 0.05 * s, -0.34 + 0.03 * i))
            blade(d, f"fd{sd}{i}", a, vadd(a, vmul(v, L)), 0.85, (0, 0, 1), 0.28 + 0.02 * i, "gl" if i % 2 else "gd", j2)
    # Flossenflügel mit Eisenkante
    f, nr = polar((0.74, 0.62, 0.16))
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        O = (-0.15, 1.0, 4.75)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        R = [f(O, a, r) for a, r in ((2, 2.3), (22, 4.3), (42, 5.5), (62, 5.6), (84, 4.3), (112, 2.5))]
        d.joint(jw, "Body", M(O)), d.joint(jt, jw, M(f(O, 40, 2.4)))
        for i in range(5):
            tri(d, f"wm{sd}{i}", M(O), M(R[i]), M(R[i + 1]), 0.16 + 0.03 * (i % 2), "gl" if i % 2 == 0 else "g", jw if i in (0, 4) else jt)
        d.beam(f"wa{sd}", M(vadd(O, (0.05, -0.3, -0.2))), M(R[0]), 0.56, 0.5, "gd", jw, up=M(nr), extend=0.1)
        for i in range(4):                                       # Eisenkante
            d.beam(f"we{sd}{i}", M(R[i]), M(R[i + 1]), 0.42 - 0.03 * i, 0.4 - 0.03 * i, "bd", jw if i == 0 else jt, up=M(nr), extend=0.14)
        for i in (2,):
            d.beam(f"wr{sd}{i}", M(vlerp(O, R[i], 0.12)), M(vlerp(O, R[i], 0.95)), 0.22, 0.3, "gd", jt, up=M(nr))
    # Schaufelflosse
    e = Q[0][:3]
    d.joint("Fluke", S[0]["j"], e)
    for sd, s in SIDES:
        a, b, c, m = (-6.1, 0.0, 0.85), (-6.9, 1.85 * s, 1.9), (-8.4, 1.75 * s, 3.5), (-8.35, 0, 2.6)
        tri(d, f"za{sd}", a, b, c, 0.24, "gl", "Fluke"), tri(d, f"zb{sd}", a, c, m, 0.28, "g", "Fluke")
        d.beam(f"zc{sd}", b, c, 0.34, 0.34, "bd", "Fluke", extend=0.1), d.beam(f"zd{sd}", vadd(m, (0, 0.02 * s, 0)), c, 0.34, 0.36, "bd", "Fluke", extend=0.1)
    d.beam("zk", (-6.0, 0, 0.85), (-8.3, 0, 2.6), 0.4, 0.4, "gd", "Fluke", up=(0, 1, 0))
    return finish(d, never=("st", "si", "w", "z", "fa", "fb", "fc", "fd", "sb", "hau", "hsk", "hsn", "hbw", "hbr"))

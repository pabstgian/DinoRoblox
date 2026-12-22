"""Veilhydra – Hybrid Septahydra + Veilwing, Mythic. Schwanenleib, der schwebt, mit drei sehr langen dünnen Hälsen.

Erkennungsmerkmal: die beiden äusseren Schwanenhälse bilden ein Herz, der mittlere dreht davor eine Schlaufe. Von den Flügelarmen
fliessen lange Schleier nach unten, die Schleppe liegt wie ein Brautkleid. Jeder Kopf trägt ein feines Diadem.
Gelenke: Neck..Neck3, H1Neck..H1Neck3/H1Head/H1Jaw (links), H2... (rechts), Wing/WingTip, Train (Schleppe), Leg*/Foot*.
"""
from dragons._bausteine import *

PAL = palette(
    (0.93, 0.52, 0.66),            # g   Altrosa
    light=(1.0, 0.76, 0.84),       # gl  helles Rosa
    dark=(0.78, 0.33, 0.52),       # gd  dunkles Rosa
    darker=(0.42, 0.14, 0.30),     # gdd Beere
    belly=(1.0, 0.98, 0.94),       # b   Elfenbein
    belly_dark=(1.0, 0.80, 0.40),  # bd  Gold (Diademe)
    mouth=(0.90, 0.30, 0.46),
    eye=(0.45, 0.98, 1.0),         # am  Eislicht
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


def eyes(d, k, W, e=1.2, z=0.36, pre="h"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:len(pre) + 2] in tuple(pre + q for q in ("so", "ey", "pu", "sh")))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.065 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def quad(d, name, a, b, c, e, th, role, j, mat=None):
    """Viereck a-b-c-e als zwei Dreiecke."""
    tri(d, name + "p", a, b, c, th, role, j, mat=mat), tri(d, name + "q", a, c, e, th, role, j, mat=mat)


def diadem(k):
    """Feines Diadem: Goldreif, drei Zacken, Eisstein."""
    k.box("kr", (0.14, 0.86, 0.14), (0.12, 0, 0.66), "bd", r=pitch(-15))
    for i, (y, L) in enumerate(((0.0, 0.62), (0.3, 0.4), (-0.3, 0.4))):
        k.blade(f"kz{i}", (0.1, y, 0.7), (0.0, y * 1.35, 0.7 + L), 0.24, (1, 0, 0.2), 0.1, "bd")
    k.box("ks", (0.12, 0.17, 0.17), (0.2, 0, 0.72), "am", r=roll(45))


def build():
    d = Dino("Veilhydra", PAL, "Pterosaur", 0.5)
    Q = [(-3.6, 0, 4.75, 0.6, 0.5), (-2.6, 0, 4.4, 1.25, 1.1), (-1.2, 0, 4.2, 1.95, 1.75), (0.2, 0, 4.3, 2.05, 2.0), (1.2, 0, 4.75, 1.4, 1.5), (2.2, 0.12, 5.1, 0.62, 0.66),
         (3.2, 0.3, 5.7, 0.5, 0.52), (3.35, 0.32, 6.8, 0.48, 0.5), (2.4, 0.18, 7.2, 0.46, 0.48), (1.9, -0.12, 6.3, 0.46, 0.48), (2.7, -0.32, 5.45, 0.46, 0.48),
         (3.9, -0.25, 5.6, 0.46, 0.48), (4.55, -0.08, 6.6, 0.44, 0.46), (4.6, 0, 7.6, 0.44, 0.46), (5.05, 0, 8.2, 0.44, 0.46)]
    S = leib(d, Q, 22, 1, 4, tails=1, necks=3, ring=None, fin=None, belly=None, loop=True)
    k = dhead(d, vadd(Q[-1][:3], (0.02, 0, -0.15)), pitch(-10), 1.12, parent=S[-1]["j"], jaw_open=14, skull=(0.9, 0.78, 0.6), snout=(1.05, 0.44, 0.3),
              bridge=0.8, taper=0.68, nose="flat", brow=10, eye=1.2, upper=2, lower=1, cheek=False, top="gd", lip="gd", under="b")
    d.remove(lambda p: p.name in ("hroof", "hbrt", "hju"))
    eyes(d, k, 0.78, 1.2, 0.34)
    diadem(k)
    for sd, s in SIDES:
        k.blade(f"oh{sd}", (-0.2, s * 0.34, 0.4), (-1.3, s * 0.75, 0.55), 0.36, (0.3, 0, 1), 0.08, "b")
    # äussere Hälse: Herz
    for m, (sd, s) in enumerate(SIDES):
        h = f"H{m + 1}"
        P = smooth([mirror(p, s) for p in ((0.75, 0.35, 5.0), (0.75, 1.5, 5.9), (0.7, 2.6, 7.2), (0.7, 3.05, 8.6), (0.75, 2.5, 9.8), (0.9, 1.6, 10.1), (1.15, 1.02, 9.6))], 11)
        jn = [f"{h}Neck"] * 4 + [f"{h}Neck2"] * 4 + [f"{h}Neck3"] * 3
        d.joint(jn[0], "Body", P[0]), d.joint(jn[4], jn[0], P[4]), d.joint(jn[8], jn[4], P[8])
        for i in range(11):
            w = 0.66 - 0.022 * i
            d.beam(f"n{m}a{i}", P[i], P[i + 1], w, w, "g" if i % 2 == 0 else "gl", jn[i], up=(1, 0, 0), extend=0.24 * w)
        q = dhead(d, vadd(P[-1], (0.0, 0, -0.35)), mmul(yaw(-32 * s), pitch(6)), 1.02, j=f"{h}Head", jj=f"{h}Jaw", parent=jn[-1], pre=f"h{m + 1}", jaw_open=12,
                  skull=(0.9, 0.78, 0.6), snout=(0.95, 0.44, 0.3), bridge=0.8, taper=0.7, nose=None, brow=10, eye=1.2, upper=0, lower=0, cheek=False, lite=True,
                  top="gd", lip="gd", under="b")
        eyes(d, q, 0.78, 1.2, 0.34, f"h{m + 1}")
        diadem(q)
    # Schwanenbrust und Bauch aus Elfenbein
    for i, (a, b, w) in enumerate((((-2.2, 0, 3.75), (-0.9, 0, 3.32), 1.2), ((-0.9, 0, 3.32), (0.5, 0, 3.42), 1.45), ((0.5, 0, 3.42), (1.45, 0, 4.0), 1.35), ((1.35, 0, 3.92), (2.15, 0, 4.72), 0.95))):
        o = vmul(norm(cross(vsub(b, a), (0, -1, 0))), 0.14)
        d.beam(f"bb{i}", vadd(a, o), vadd(b, o), w, 0.42, "b", extend=0.2)
    # Schleierflügel
    A0 = [(0.35, 0.85, 5.0), (0.0, 2.2, 6.4), (-0.7, 3.7, 7.3), (-1.7, 5.2, 7.4), (-2.8, 6.4, 6.8), (-3.8, 7.2, 5.9)]
    D0 = [(-1.3, 0.0, -0.6), (-1.5, 0.05, -1.5), (-1.4, 0.15, -2.7), (-1.2, 0.35, -3.6), (-1.0, 0.55, -3.8), (-0.9, 0.6, -3.3)]
    for sd, s in SIDES:
        A, D = [mirror(p, s) for p in A0], [mirror(p, s) for p in D0]
        j1, j2 = f"Wing{sd}", f"WingTip{sd}"
        d.joint(j1, "Body", A[0]), d.joint(j2, j1, A[2])
        for i in range(5):
            w, jn = 0.44 - 0.055 * i, j1 if i < 2 else j2
            d.beam(f"wa{sd}{i}", A[i], A[i + 1], w, w, "g" if i < 2 else "gd", jn, extend=0.12)
            a, b, a2, b2 = A[i], A[i + 1], vadd(A[i], D[i]), vadd(A[i + 1], D[i + 1])
            quad(d, f"va{sd}{i}", a, b, b2, a2, 0.08, "b" if i % 2 == 0 else "gl", jn)
            m = vlerp(a2, b2, 0.5)
            e = vadd(m, vmul(vlerp(D[i], D[i + 1], 0.5), (0.8, 0.75, 0.62, 0.6, 0.62)[i]))
            tri(d, f"vc{sd}{i}", a2, b2, e, 0.08, "gl" if i % 2 == 0 else "g", jn)
        d.spike(f"wk{sd}", 0.26, 0.8, A[2], (0.6, 0.1 * s, 0.8), "bd", j2)
        # angelegte Beine
        H, K, F = (mirror(p, s) for p in ((-1.3, 0.7, 3.7), (-0.9, 0.9, 2.85), (-1.8, 0.95, 2.35)))
        d.joint(f"LegUpper{sd}", "Body", H), d.joint(f"Foot{sd}", f"LegUpper{sd}", F)
        d.beam(f"lt{sd}", H, K, 0.6, 0.8, "g", f"LegUpper{sd}", extend=0.2)
        d.beam(f"ls{sd}", K, F, 0.36, 0.4, "gd", f"LegUpper{sd}", extend=0.15)
        for i in range(2):
            d.spike(f"lc{sd}{i}", 0.24, 0.65, F, (-0.7, (i - 0.5) * 0.6, -0.6), "bd", f"Foot{sd}")
    # Schleppe
    d.joint("Train", "Tail1", (-3.4, 0, 4.7))
    R = ((-3.0, 0.42, 4.75), (-5.0, 1.15, 3.0), (-7.3, 2.1, 0.75))      # Station: x, halbe Breite, Höhe der Mitte
    L = [[(x, y * f, z - (0.35 * abs(f) if x < -4 else 0.12 * abs(f))) for x, y, z in R] for f in (1.6, 0.52, -0.52, -1.6)]
    for i in range(3):
        a, b = L[i], L[i + 1]
        for q in range(2):
            quad(d, f"tr{i}{q}", a[q], a[q + 1], b[q + 1], b[q], 0.1, "b" if (i + q) % 2 else "gl", "Train")
        m = vlerp(a[2], b[2], 0.5)
        tri(d, f"ts{i}", a[2], b[2], (m[0] - (2.4 if i == 1 else 1.7), m[1] * 1.25, 0.15), 0.1, "gd" if i == 1 else "g", "Train")
    return finish(d, never=("va", "vc", "wa", "tr", "ts", "n0", "n1", "sb", "hjw", "h1jw", "h2jw", "hau", "h1au", "h2au"))

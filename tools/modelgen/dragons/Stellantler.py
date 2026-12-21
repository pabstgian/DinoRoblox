"""Stellantler – Limited, Secret, Grösse 9. Weisser Himmelsdrache mit riesigem goldenem Sternbild-Geweih.

Erkennungsmerkmal: das Geweih ist ein ganzes Sternbild, leuchtende Goldlinien von Stern zu Stern, breiter als der Rumpf lang.
Schneeweisser Körper, goldene Lichtlinien auf Flanken und Schwingen, sehr weite spitz gezackte Flügel, schreitender Gang mit erhobener Vorderpranke.
Gelenke zusätzlich: Antlers (Geweih am Kopf), Wing/WingTip, Neck..Neck3, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.97, 0.97, 1.0),             # g   Schneeweiss
    light=(0.50, 0.77, 1.0),       # gl  Himmelblau
    dark=(0.98, 0.76, 0.26),       # gd  Gold
    darker=(0.30, 0.28, 0.52),     # gdd Nachtblau
    belly=(0.90, 0.88, 0.80),      # b   Mondlicht (leuchtet: Flughaut, Bauchlinie)
    belly_dark=(1.0, 0.70, 0.20),  # bd  Altgold
    mouth=(0.95, 0.50, 0.56),
    eye=(1.0, 0.76, 0.16),         # am  Sternengold (leuchtet)
)


def leib(d, Q, n, hip, chest, bevel=0.8, **kw):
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


def build():
    d = Dino("Stellantler", PAL, "Sauropod", 0.37)
    Q = [(-8.0, 0, 3.2, 0.24, 0.24), (-6.8, 0, 2.2, 0.4, 0.4), (-5.2, 0, 1.9, 0.56, 0.56), (-3.4, 0, 2.6, 0.8, 0.84), (-2.0, 0, 3.5, 1.15, 1.25),
         (-0.5, 0, 3.7, 1.0, 1.02), (0.9, 0, 4.1, 1.4, 1.6), (1.9, 0, 5.0, 0.95, 1.05), (2.2, 0, 6.2, 0.68, 0.76), (2.3, 0, 7.4, 0.6, 0.66), (3.0, 0, 8.2, 0.58, 0.62)]
    S = leib(d, Q, 12, 4, 7, tails=4, necks=3, ring=None, fin="gd", fin_h=0.5, fin_every=2)

    def stern(name, p, n, r, j):
        gem(d, name, p, (0, 0, 1), n, r, r * 0.6, "am", j)
    for sd, s in SIDES:                                          # Lichtlinien auf den Flanken
        N = [q["at"](0, s * (q["w"] * (0.58 if q["w"] > 0.8 else 0.5) + 0.03), q["h"] * (0.2 if i % 2 else -0.2)) for i, q in enumerate(S)]
        for i in range(3, len(N) - 1):
            d.beam(f"li{sd}{i}", N[i], N[i + 1], 0.12, 0.12, "am", S[i]["j"])
            if i % 2 == 0:
                stern(f"sn{sd}{i}", N[i], (0, 1, 0), 0.3 + 0.2 * min(1, S[i]["h"]), S[i]["j"])
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.2)), pitch(-4), 1.35, parent=S[-1]["j"], jaw_open=12, skull=(0.94, 0.78, 0.62), snout=(1.2, 0.48, 0.31),
              bridge=0.7, taper=0.68, nose="flat", brow=14, eye=1.15, upper=2, lower=1, fang=1.0, top="gd", lip="gd", under="b", cheek=False)
    # Sternbild-Geweih
    d.joint("Antlers", "Head", k.p((-0.1, 0, 0.6)))
    G = [(-0.1, 0.24, 0.55), (-0.5, 0.8, 1.2), (-0.95, 1.6, 1.8), (-1.3, 2.5, 2.7), (-1.2, 2.8, 4.1), (0.5, 1.15, 2.1), (-0.3, 1.75, 3.0), (-0.3, 1.5, 4.3), (-2.0, 3.5, 2.2)]
    E = ((0, 1, 0.46), (1, 2, 0.4), (2, 3, 0.33), (3, 4, 0.24), (1, 5, 0.28), (2, 6, 0.28), (6, 7, 0.22), (3, 8, 0.24))
    for sd, s in SIDES:
        P = [k.p((x, y * s, z)) for x, y, z in G]
        for i, (a, b, w) in enumerate(E):
            d.beam(f"ge{sd}{i}", P[a], P[b], w, w, "gd", "Antlers", extend=0.08)
        for i, (a, b) in enumerate(((4, 7), (7, 5), (4, 8))):     # Lichtlinien von Stern zu Stern
            d.beam(f"gl{sd}{i}", P[a], P[b], 0.1, 0.1, "am", "Antlers")
        for i, (p, r) in enumerate(((4, 0.95), (5, 0.8), (7, 0.9), (8, 0.85), (2, 0.85))):
            d.box(f"gs{sd}{i}", (r * 0.62,) * 3, P[p], "am", "Antlers", rot=rot(roll(45), pitch(35)))
        k.blade(f"oh{sd}", (-0.2, s * 0.36, 0.3), (-1.05, s * 0.9, 0.35), 0.4, (0.4, 0, 1), 0.1, "gl")
    # Schwingen: sehr weit, spitz gezackt
    W = (0.9, 3.1, 7.0)
    tips = [(0.1, 8.8, 11.0), (-1.6, 10.2, 7.6), (-3.2, 8.6, 4.6), (-4.2, 5.4, 3.1)]
    bat_wing(d, (1.0, 0.65, 4.8), (0.2, 1.7, 6.2), W, tips, (-1.3, 0.45, 3.9), bone=0.28, sag=0.34, inner_sag=0.3, th=0.08, membrane="b", membrane2="gl",
             bone_role="g", finger_role="am", claw="gd")
    for sd, s in SIDES:
        for i, t in enumerate([W] + tips):
            stern(f"ws{sd}{i}", mirror(t, s), mirror((0.9, 0.3, 0), s), 0.75 if i == 0 else 0.55, f"WingTip{sd}")
    # schreitende lange Beine, linke Vorderpranke erhoben
    kw = dict(dark="gd", nail="gdd", claw=0.34, toes=2, bend=1.1, scale="bd")
    fr = ("FrontUpper", "FrontLower", "FrontFoot")
    drake_leg(d, "L", 1, (-1.9, 0.62, 3.2), (-1.9, 0.8, 1.8), (-2.5, 0.8, 0.16), 1.0, **kw)
    drake_leg(d, "R", -1, (-1.9, 0.62, 3.2), (-1.6, 0.8, 1.8), (-1.2, 0.8, 0.16), 1.0, **kw)
    drake_leg(d, "R", -1, (1.0, 0.68, 3.5), (1.1, 0.8, 1.9), (1.0, 0.82, 0.16), 0.86, fr, pre="v", front=True, **kw)
    drake_leg(d, "L", 1, (1.0, 0.68, 3.5), (2.0, 0.85, 2.6), (2.75, 0.85, 1.5), 0.86, fr, pre="v", front=True, **kw)
    # Sternschweif
    e = Q[0][:3]
    v = norm(vsub(e, Q[1][:3]))
    for i, (sg, L) in enumerate(((0, 2.0), (1.1, 1.5), (-1.1, 1.5), (2.4, 0.9), (-2.4, 0.9))):
        o = norm(vadd(v, vmul(cross((0, 1, 0), v), sg)))
        blade(d, f"ts{i}", vadd(e, vmul(v, -0.1)), vadd(e, vmul(o, L)), 0.55, (0, 1, 0), 0.22, "gd" if i else "am", S[0]["j"])
    return finish(d, neon=("am", "b"), first=("li", "sn", "lcl", "vcl", "lto", "vto"), never=("hsk", "hso", "hbw", "ge", "gs", "wf", "wm", "sb", "hsn", "ws", "lth", "ltk", "lsh", "lfe", "lfo", "vth", "vtk", "vsh", "vfo"))

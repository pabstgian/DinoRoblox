"""Constellar – Kristall-Insel, Legendary, Grösse 7. Himmelsdrache im Absprung mit Sternbildern auf der Haut.

Erkennungsmerkmal: auf nachtviolettem Körper laufen Lichtlinien von Stern zu Stern, auch die Flügelfinger sind Sternbilder.
Er stösst sich mit starken Hinterbeinen ab, die Vorderpranken sind angezogen, die Schwingen weit offen. Kleines Sterngeweih.
Gelenke: Wing/WingTip, FrontUpper/FrontLower/FrontFoot, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.33, 0.25, 0.64),            # g   Nachtviolett
    light=(0.44, 0.36, 0.82),      # gl
    dark=(0.21, 0.17, 0.48),       # gd
    darker=(0.10, 0.08, 0.26),     # gdd
    belly=(1.0, 0.90, 0.62),       # b   Sternpunkte warm (leuchtet)
    belly_dark=(0.60, 0.50, 0.92), # bd
    mouth=(0.86, 0.40, 0.66),
    eye=(0.45, 0.95, 1.0),         # am  Lichtlinien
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


def bein(d, sd, s, H, K, A, T, w, names, pre, main="g", dark="gd", nail="w", claw=0.5):
    """Angezogenes Bein im Flug: Hüfte, Knie, Ferse, Zehenansatz (linke Seite)."""
    H, K, A, T = (mirror(p, s) for p in (H, K, A, T))
    a, b, c = (f"{n}{sd}" for n in names)
    d.joint(a, "Body", H), d.joint(b, a, K), d.joint(c, b, A)
    d.beam(f"{pre}th{sd}", H, vlerp(H, K, 0.7), w, w * 1.45, main, a, extend=w * 0.3)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.4), K, w * 0.8, w, main, a, extend=w * 0.25)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.62, w * 0.66, main, b, extend=w * 0.3)
    d.beam(f"{pre}fo{sd}", A, T, w * 0.78, w * 0.42, dark, c, extend=w * 0.3)
    v = norm(vsub(T, A))
    for i in range(3):
        o = (0, (i - 1) * 0.27 * w, 0)
        d.spike(f"{pre}cl{sd}{i}", w * 0.3, w * claw * 1.5, vadd(vadd(T, vmul(v, w * 0.1)), o), vadd(v, (0, (i - 1) * 0.25, -0.35)), nail, c)


def ebene(o, u, v):
    """Flügel-Ebene: p(a, b) = o + a*u + b*v (u, v rechtwinklig gemacht), n = Normale."""
    u = norm(u)
    v = norm(vsub(v, vmul(u, dot(u, v))))
    return (lambda a, b: vadd(o, vadd(vmul(u, a), vmul(v, b)))), norm(cross(u, v))


def build():
    d = Dino("Constellar", PAL, "Sauropod", 0.72)
    Q = [(-6.7, 0, 3.4, 0.2, 0.2), (-5.7, 0, 2.05, 0.34, 0.34), (-4.3, 0, 1.6, 0.5, 0.5), (-2.8, 0, 2.1, 0.74, 0.76), (-1.6, 0, 2.95, 1.1, 1.15),
         (-0.3, 0, 3.55, 0.98, 0.96), (1.05, 0, 4.35, 1.42, 1.6), (1.95, 0, 5.3, 0.94, 1.05), (2.1, 0, 6.4, 0.66, 0.74), (2.45, 0, 7.3, 0.58, 0.62), (3.2, 0, 7.65, 0.56, 0.58)]
    S = leib(d, Q, 13, 4, 7, tails=3, necks=3, ring=None, belly="bd", fin="gl", fin_h=0.42)

    d.remove(lambda q: q.name in ("su0", "su1", "su2", "su3", "su4", "sf12a", "sf12b", "sf11a", "sf11b"))

    def linie(name, a, b, j, w=0.1):
        d.beam(name, a, b, w, w, "am", j)

    def stern(name, p, n, r, j):
        gem(d, name, p, (0, 0, 1) if abs(n[2]) < 0.9 else (1, 0, 0), n, r, r * 0.55, "b", j)
    for sd, s in SIDES:                                          # Sternbild auf den Flanken
        N = [q["at"](0, s * (q["w"] * (0.58 if q["w"] > 0.8 else 0.5) + 0.03), q["h"] * (0.2 if i % 2 else -0.2)) for i, q in enumerate(S)]
        for i in range(1, len(N) - 1):
            linie(f"li{sd}{i}", N[i], N[i + 1], S[i]["j"])
        for i, p in enumerate(N):
            if i % 2 == 0 and i:
                stern(f"sn{sd}{i}", p, (0, 1, 0), 0.2 + 0.2 * min(1, S[i]["h"]), S[i]["j"])
    # Schwanzspitze: grosser Stern
    e = Q[0][:3]
    v = norm(vsub(e, Q[1][:3]))
    for i, (sg, L) in enumerate(((0, 1.5), (1.4, 1.05), (-1.4, 1.05))):
        o = norm(vadd(v, vmul(cross((0, 1, 0), v), sg)))
        blade(d, f"ts{i}", vadd(e, vmul(v, -0.1)), vadd(e, vmul(o, L)), 0.46, (0, 1, 0), 0.18, "b" if i == 0 else "am", S[0]["j"])
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.16)), pitch(-2), 1.25, parent=S[-1]["j"], jaw_open=15, skull=(0.95, 0.9, 0.64), snout=(1.05, 0.58, 0.34),
              bridge=0.6, taper=0.76, nose="bump", brow=16, eye=1.2, upper=2, lower=2, fang=1.2, top="gl", lip="bd", under="bd", cheek=False)
    d.remove(lambda q: q.name in ("hroof", "hbrt"))
    for sd, s in SIDES:
        k.blade(f"oh{sd}", (-0.2, s * 0.4, 0.4), (-0.95, s * 0.95, 0.4), 0.36, (0.3, 0, 1), 0.1, "bd")
        # kleines Geweih als Sternbild, nach hinten geschwungen
        G = [k.p(q) for q in ((-0.1, 0.28 * s, 0.58), (-0.6, 0.5 * s, 1.05), (-1.2, 0.75 * s, 1.45), (-1.75, 0.9 * s, 2.0), (-0.45, 0.8 * s, 1.6), (-1.95, 0.8 * s, 1.35))]
        for i, (a, b) in enumerate(((0, 1), (1, 2), (2, 3), (1, 4), (2, 5))):
            w = (0.23, 0.19, 0.14, 0.14, 0.13)[i]
            d.beam(f"ge{sd}{i}", G[a], G[b], w, w, "am", "Head", extend=0.05)
        for i, q in enumerate(G[3:]):
            stern(f"gs{sd}{i}", q, (0.3, 1, 0), 0.34, "Head")
    # Schwingen: Finger als Lichtlinien, Sterne an Gelenk und Spitzen
    W = (0.0, 2.9, 7.1)
    p, n = ebene(W, (-0.46, 0.89, 0), (-0.02, 0, 1))
    tips = [p(5.0, 4.0), p(5.4, 1.0), p(4.2, -1.6), p(2.0, -3.1)]
    bat_wing(d, (0.75, 0.6, 4.8), (0.2, 1.65, 5.6), W, tips, (-1.2, 0.45, 3.3), bone=0.24, sag=0.24, inner_sag=0.28, th=0.07, membrane="gd",
             membrane2="gl", bone_role="g", finger_role="am", claw="b")
    for sd, s in SIDES:
        for i, q in enumerate([W] + tips):
            stern(f"ws{sd}{i}", mirror(q, s), mirror(n, s), 0.6 if i == 0 else 0.46, f"WingTip{sd}")
        for i in range(2):                                       # Sternbild quer über die Haut
            a, b = vlerp(W, tips[i], (0.6, 0.45, 0.62)[i]), vlerp(W, tips[i + 1], (0.45, 0.62, 0.5)[i])
            linie(f"wl{sd}{i}", mirror(a, s), mirror(b, s), f"WingTip{sd}", 0.11)
            stern(f"wt{sd}{i}", mirror(a, s), mirror(n, s), 0.34, f"WingTip{sd}")
        drake_leg(d, sd, s, (-1.5, 0.6, 2.8), (-1.45, 0.78, 1.6), (-1.75 - 0.25 * s, 0.8, 0.14), 0.92, dark="gl", nail="b", claw=0.36, foot=1.15, bend=1.15)
        z = 0.2 * s
        bein(d, sd, s, (1.15, 0.62, 3.9), (1.85, 0.85, 3.2 + z), (2.35, 0.82, 2.55 + z), (2.75, 0.82, 2.25 + z), 0.64, ("FrontUpper", "FrontLower", "FrontFoot"), "v",
             dark="gl", nail="b")
    return finish(d, neon=("am", "b"), never=("hsn", "sb", "wm", "ge", "gs", "wf", "ws"))

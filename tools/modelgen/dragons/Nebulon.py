"""Nebulon – Kristall-Insel, Mythic, Grösse 9. Weltraumdrache im Schwebeflug mit einer Galaxie in jeder Schwinge.

Erkennungsmerkmal: riesige weit gespannte Flügel mit dunkler Sternenhaut, in jeder dreht sich eine leuchtende Spiralgalaxie.
Der Körper steigt schräg auf, die Beine sind angezogen, der lange Schlangenschwanz läuft in eine Nebelfahne aus.
Gelenke zusätzlich: Wing/WingTip, Galaxy (L/R, zum Drehen), ArmUpper/ArmLower/Hand, LegUpper/LegLower/Foot, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.43, 0.29, 0.94),            # g   Nebelviolett
    light=(1.0, 0.50, 0.82),       # gl  Nebelpink
    dark=(0.27, 0.42, 1.0),        # gd  Nebelblau
    darker=(0.17, 0.10, 0.44),     # gdd Weltall
    belly=(0.80, 0.70, 1.0),       # b   Flieder
    belly_dark=(0.36, 0.92, 1.0),  # bd  Cyan
    mouth=(1.0, 0.44, 0.60),
    eye=(1.0, 0.88, 0.42),         # am  Sternlicht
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


def galaxie(d, name, p, n, c, s, j):
    """Spiralgalaxie auf der Flügel-Ebene: zwei geschwungene Leuchtarme und ein Kern. c = Mitte (a, b)."""
    def q(r, deg):
        a = math.radians(deg)
        return mirror(p(c[0] + r * math.cos(a), c[1] + r * math.sin(a)), s)
    nn = mirror(n, s)
    for k, role in enumerate(("bd", "gl")):
        for i in range(6):
            w = (0.44, 0.46, 0.42, 0.34, 0.25, 0.14)[i]
            a, b = q(0.32 + 0.24 * i, 180 * k - 46 * i), q(0.32 + 0.24 * (i + 1.12), 180 * k - 46 * (i + 1.12))
            plate(d, f"{name}{k}{i}", a, b, w, 0.17 + 0.01 * k, nn, role, j)
    m = q(0, 0)
    gem(d, name + "c", m, vsub(q(1, 0), m), nn, 1.0, 0.3, "am", j)
    gem(d, name + "d", m, vsub(q(1, 45), m), nn, 1.0, 0.28, "am", j)


def build():
    d = Dino("Nebulon", PAL, "Pterosaur", 0.74)
    Q = [(-6.6, 0, 3.0, 0.14, 0.14), (-5.7, 0, 1.3, 0.3, 0.3), (-4.2, 0, 0.55, 0.5, 0.48), (-2.6, 0, 1.05, 0.72, 0.7), (-1.5, 0, 2.4, 1.02, 1.05),
         (-0.5, 0, 3.6, 0.98, 0.95), (0.6, 0, 4.6, 1.42, 1.6), (1.35, 0, 5.6, 0.95, 1.05), (1.3, 0, 6.8, 0.68, 0.74), (1.65, 0, 7.75, 0.6, 0.64), (2.5, 0, 8.15, 0.58, 0.6)]
    S = leib(d, Q, 15, 4, 7, tails=4, necks=3, ring=None, fin="gl", fin_h=0.42)
    for q, r in ((0, "bd"), (1, "gd"), (2, "gd")):                # Schwanz verläuft zu Blau und Cyan
        for x in d.parts:
            if x.name == f"sb{q}":
                x.role = r
    k = dhead(d, vadd(Q[-1][:3], (0.0, 0, -0.18)), pitch(-6), 1.3, parent=S[-1]["j"], jaw_open=17, skull=(0.95, 0.84, 0.62), snout=(1.15, 0.5, 0.32),
              bridge=0.6, taper=0.7, nose="bump", brow=20, eye=1.15, upper=3, lower=2, fang=1.3, top="gd", lip="gd", under="b", cheek=False)
    for sd, s in SIDES:                                          # zwei Hornpaare nach hinten
        k.horn(f"ho{sd}", (-0.12, s * 0.26, 0.58), (-0.9, s * 0.35, 0.5), 1.7, 0.25, 3, 13, (0, 1, 0), "b", "bd")
        k.horn(f"hu{sd}", (-0.25, s * 0.38, 0.25), (-1, s * 0.45, 0.05), 0.85, 0.17, 2, 12, (0, 1, 0), "b", "bd")
    # Schwingen: Sternenhaut mit Galaxie
    W = (-0.1, 3.5, 7.0)
    p, n = ebene(W, (-0.42, 0.9, 0), (0.2, 0, 1))
    tips = [p(3.9, 3.5), p(6.0, 1.5), p(5.9, -0.9), p(4.2, -2.8), p(1.7, -3.6)]
    bat_wing(d, (0.35, 0.62, 5.1), (0.0, 1.8, 5.95), W, tips, (-1.0, 0.42, 3.1), bone=0.26, sag=0.16, inner_sag=0.25, th=0.07, membrane="gdd",
             bone_role="g", finger_role="gd", claw="bd")
    for q in d.parts:                                            # Verlauf: aussen Weltall, innen Nebelblau
        if q.name[:3] in ("wmc", "wmd", "wme", "wmf"):
            q.role = "gd"
    for sd, s in SIDES:
        d.joint(f"Galaxy{sd}", f"WingTip{sd}", mirror(p(3.1, -0.1), s))
        galaxie(d, f"gx{sd}", p, n, (3.1, -0.1), s, f"Galaxy{sd}")
        for i, (a, b, z) in enumerate(((3.3, 2.5, 0.42), (5.1, 0.75, 0.34), (1.3, -2.4, 0.42))):
            gem(d, f"st{sd}{i}", mirror(p(a, b), s), (0, 0, 1), mirror(n, s), z, 0.2, "am", f"WingTip{sd}")
        # kleine Arme, angezogene Beine
        bein(d, sd, s, (0.75, 0.6, 4.35), (0.85, 0.95, 3.4), (1.6, 0.9, 3.0), (2.0, 0.88, 2.95), 0.46, ("ArmUpper", "ArmLower", "Hand"), "a", nail="bd")
        bein(d, sd, s, (-1.25, 0.5, 2.6), (-0.3, 0.85, 2.2), (-0.75, 0.9, 1.15), (-0.35, 0.92, 0.8), 0.7, ("LegUpper", "LegLower", "Foot"), "l", nail="bd")
    # Nebelfahne am Schwanz
    v = norm(vsub(S[0]["c"], S[2]["c"]))
    for i, (a, L, r) in enumerate(((0, 2.1, "gl"), (0.7, 1.5, "gd"), (-0.7, 1.5, "bd"))):
        e = Q[0][:3]
        o = norm(vadd(v, vmul(cross((0, 1, 0), v), a)))
        blade(d, f"nf{i}", vadd(e, vmul(v, -0.1)), vadd(e, vmul(o, L)), 0.62, (0, 1, 0), 0.16, r, S[0]["j"])
    return finish(d, neon_names=("gx",), never=("wfi", "wm", "gx", "nf", "sb", "st", "hho"))

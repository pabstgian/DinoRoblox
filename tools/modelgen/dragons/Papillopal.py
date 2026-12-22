"""Papillopal – Hybrid Opalgor + Spectrill, Legendary. Kräftiger Vierbeiner im Schritt, Kopf gesenkt, Rücken gerade.

Erkennungsmerkmal: vier riesige Falterflügel wie bei einem Monarchfalter, hoch aufgestellt und grösser als das ganze Tier: orange
Felder oben, blaue unten, schwarze Adern, weisse Randpunkte und je ein leuchtendes Opal-Auge. Keulenfühler, zwei Schwanzbänder.
Gelenke: Neck, Neck2, Wing/WingTip (vorne), Wing2L/R (hinten), Leg*/Front*, Tail1..2, TailL1/TailR1 (Bänder).
"""
from dragons._bausteine import *

PAL = palette(
    (0.68, 0.31, 0.17),            # g   Kastanie
    light=(0.22, 0.56, 1.0),       # gl  Opalblau
    dark=(0.45, 0.18, 0.12),       # gd  dunkle Kastanie
    darker=(0.15, 0.08, 0.12),     # gdd Adern
    belly=(1.0, 0.95, 0.88),       # b   Perlweiss
    belly_dark=(1.0, 0.54, 0.10),  # bd  Monarchorange
    mouth=(0.95, 0.48, 0.48),
    eye=(0.42, 1.0, 0.88),         # am  Opalglanz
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

def falter(d, pre, sd, s, hub, rim, f, nr, lift, joints, role):
    """Falterflügel: dunkle Felder als Adern und Rand, darauf dickere Farbfelder (von beiden Seiten sichtbar), Randpunkte."""
    n = mirror(nr, s)
    H = f(hub, 0, 0, lift)
    P = [f(hub, a, r, lift) for a, r in rim]
    for i in range(len(P) - 1):
        a, b, j = P[i], P[i + 1], joints[i]
        tri(d, f"{pre}d{sd}{i}", *(mirror(p, s) for p in (H, a, b)), 0.1, "gdd", j)
        m = vlerp(a, b, 0.5)
        h = vlerp(H, m, 0.16)
        p, q = (vlerp(vlerp(H, e, 0.84), m, 0.13) for e in (a, b))
        tri(d, f"{pre}c{sd}{i}", *(mirror(e, s) for e in (h, p, q)), 0.19, role[i % len(role)], j)
        gem(d, f"{pre}w{sd}{i}", mirror(vlerp(H, m, 0.93), s), mirror(vsub(b, a), s), n, 0.3, 0.2, "b", j)
    return H, P


def opal(d, name, c, n, r, j, mid):
    """Opal-Auge: Sechseck aus drei Quadern, darauf ein leuchtender Kern."""
    up = norm(vsub((0, 0, 1), vmul(n, n[2])))
    si = cross(up, n)
    R0 = cols(up, cross(n, up), n)
    for e in range(3):
        d.add(f"{name}s{e}", "box", (r * 2, r * 1.155, 0.34 - 0.02 * e), c, mmul(R0, yaw(60 * e)), mid, j)
    d.add(f"{name}k", "box", (r * 0.95, r * 0.95, 0.44), c, mmul(R0, yaw(45)), "am", j)


def build():
    d = Dino("Papillopal", PAL, "Sprawler", 0.72)
    Q = [(-4.6, 0, 3.0, 0.5, 0.5), (-3.6, 0, 3.15, 0.8, 0.8), (-2.0, 0, 3.4, 1.6, 1.65), (-0.5, 0, 3.4, 1.4, 1.4), (1.1, 0, 3.45, 1.95, 2.1), (2.4, 0, 3.35, 1.25, 1.3), (3.4, 0, 2.95, 0.98, 1.02),
         (4.1, 0, 2.6, 0.9, 0.92)]
    S = leib(d, Q, 11, 2, 5, tails=2, necks=2, ring=None, fin="gd", fin_h=0.4)
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "sf3a", "sf3b", "sf5a", "sf5b", "sf1a", "sf1b"))
    k = dhead(d, (4.15, 0, 2.4), pitch(-13), 1.6, parent=S[-1]["j"], jaw_open=13, skull=(0.95, 0.9, 0.66), snout=(1.0, 0.58, 0.36), bridge=0.7, taper=0.8,
              nose="bump", brow=16, eye=1.2, upper=2, lower=1, fang=1.4, cheek=False, top="gd", lip="b", under="b")
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, 0.9, 1.25, 0.36)
    for sd, s in SIDES:                                          # Keulenfühler nach vorne oben
        P = smooth([k.p(p) for p in ((0.2, 0.2 * s, 0.6), (0.2, 0.42 * s, 1.35), (0.6, 0.72 * s, 2.0), (1.2, 0.95 * s, 2.3))], 3)
        for i in range(3):
            d.beam(f"fu{sd}{i}", P[i], P[i + 1], 0.2, 0.2, "gdd", "Head", extend=0.08)
        d.beam(f"fk{sd}", P[3], vadd(P[3], vmul(norm(vsub(P[3], P[2])), 0.75)), 0.42, 0.42, "bd", "Head", extend=0.1)
        k.blade(f"oh{sd}", (-0.15, s * 0.42, 0.36), (-0.95, s * 0.85, 0.5), 0.42, (0.3, 0, 1), 0.13, "bd")
    f, nr = polar((0.6, 0.74, 0.2))
    for sd, s in SIDES:
        n = mirror(nr, s)
        jw, jt, j2 = f"Wing{sd}", f"WingTip{sd}", f"Wing2{sd}"
        U, L = (0.75, 0.62, 4.2), (-0.55, 0.58, 4.0)
        d.joint(jw, "Body", mirror(U, s)), d.joint(jt, jw, mirror(f(U, 25, 0.8), s)), d.joint(j2, "Body", mirror(L, s))
        H, P = falter(d, "wo", sd, s, U, ((3, 3.9), (15, 6.3), (30, 7.2), (46, 6.9), (62, 5.9), (80, 5.1)), f, nr, 0.0, (jt, jt, jt, jw, jw), ("bd",))
        d.beam(f"wv{sd}", mirror(H, s), mirror(P[0], s), 0.34, 0.34, "gd", jt, up=n)
        d.beam(f"wx{sd}", mirror(P[0], s), mirror(P[1], s), 0.26, 0.26, "gd", jt, up=n, extend=0.1)
        opal(d, f"wa{sd}", mirror(f(U, 38, 4.3, 0), s), n, 0.72, jt, "gl")
        H, P = falter(d, "wu", sd, s, L, ((71, 4.6), (89, 5.3), (108, 5.1), (128, 4.2)), f, nr, -0.24, (j2,) * 3, ("gl",))
        opal(d, f"wb{sd}", mirror(f(L, 98.5, 3.2, -0.24), s), n, 0.6, j2, "bd")
        # Schritt: rechts vorne und links hinten vorne
        x, u = -1.95 + 0.4 * s, 1.35 - 0.5 * s
        drake_leg(d, sd, s, (-1.95, 0.85, 3.15), (x + 0.1, 1.0, 1.7), (x, 1.05, 0.18), 1.16, dark="gd", nail="b", toes=2, claw=0.3, foot=1.1, scale="bd")
        drake_leg(d, sd, s, (1.05, 0.92, 3.1), (0.5 * (u + 1.05), 1.08, 1.7), (u, 1.12, 0.18), 1.08, ("FrontUpper", "FrontLower", "FrontFoot"), dark="gd", nail="b", toes=2, claw=0.3, pre="v", front=True, foot=1.1, scale="gl")
        for p in d.parts:                                        # Schuppenraute klar aussen auf dem Schenkel
            if p.name in (f"lsc{sd}", f"vsc{sd}"):
                p.size = (p.size[0] * 0.8, 0.3, p.size[2] * 0.8)
                p.pos = vadd(p.pos, (0, 0.05 * s, 0.06))
        # Schwalbenschwanz-Band
        j = d.joint(f"Tail{sd}1", S[0]["j"], Q[0][:3])
        B = smooth([mirror(p, s) for p in ((-4.45, 0.1, 3.05), (-5.3, 0.6, 3.75), (-6.4, 1.1, 3.55), (-7.4, 1.5, 4.4))], 4)
        for i in range(4):
            plate(d, f"bs{sd}{i}", B[i], vlerp(B[i], B[i + 1], 1.06), 0.62 + 0.06 * i, 0.16 + 0.02 * (i % 2), (0, 0.8 * s, 0.6), "bd" if i % 2 == 0 else "gl", j)
        blade(d, f"bt{sd}", B[4], vadd(B[4], vmul(norm(vsub(B[4], B[3])), 1.0)), 0.95, (0, 0.8 * s, 0.6), 0.2, "gdd", j)
    return finish(d, never=("wod", "woc", "wud", "wuc", "wv", "wx", "wa", "wb", "bs", "bt", "hau", "hsk", "fu", "fk", "sb", "lth", "ltk", "lsh", "lfe", "vth", "vtk", "vsh"))

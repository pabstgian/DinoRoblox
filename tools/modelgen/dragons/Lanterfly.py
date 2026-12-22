"""Lanterfly – Hybrid Lanternis + Spectrill, Rare. Laternen-Falterdrache, flattert aufrecht, der Hinterleib hängt nach unten.

Erkennungsmerkmal: vier runde Papierflügel mit dunklen Rippen und leuchtenden Laternen-Fenstern, Goldrand rundum. Lange
geschwungene Fühler mit Goldkugeln, geringelter Hinterleib, unten eine rote Festquaste.
Gelenke: Neck, Neck2, Wing/WingTip (oben), Wing2L/R (unten), ArmUpper, LegUpper, Tail1..3, Tassel.
"""
from dragons._bausteine import *

PAL = palette(
    (0.95, 0.20, 0.60),            # g   Magenta
    light=(1.0, 0.52, 0.22),       # gl  Laternenpapier Orange
    dark=(0.70, 0.08, 0.46),       # gd  dunkles Magenta
    darker=(0.27, 0.05, 0.22),     # gdd Rippen
    belly=(1.0, 0.93, 0.76),       # b   Creme
    belly_dark=(1.0, 0.76, 0.20),  # bd  Gold
    mouth=(0.93, 0.12, 0.14),      # p   Quastenrot
    eye=(1.0, 0.86, 0.38),         # am  Laternenlicht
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

def laterne(d, pre, hub, rim, f, nr, s, sd, joints, lift):
    """Papierflügel: je Feld Papier, leuchtendes Fenster, dunkle Rippe, goldener Rand. rim = [(Winkel, Länge)]."""
    n = mirror(nr, s)
    P = [mirror(f(hub, a, r, lift), s) for a, r in rim]
    H = mirror(f(hub, 0, 0, lift), s)
    for i in range(len(P) - 1):
        a, b, j = P[i], P[i + 1], joints[i]
        tri(d, f"{pre}p{sd}{i}", H, a, b, 0.07 + 0.025 * (i % 2), "gl" if i % 2 == 0 else "g", j)
        m = vlerp(a, b, 0.5)
        W = vlen(vsub(a, b))
        plate(d, f"{pre}f{sd}{i}", vlerp(H, m, 0.42), vlerp(H, m, 0.86), W * 0.42, 0.13, n, "am", j)
        d.beam(f"{pre}g{sd}{i}", a, b, 0.17, 0.17, "bd", j, up=n, extend=0.12)
    for i, a in enumerate(P):
        d.beam(f"{pre}r{sd}{i}", H, a, 0.3 if i == 0 and pre == "wo" else 0.13, 0.22 if i == 0 and pre == "wo" else 0.17, "gdd", joints[min(i, len(joints) - 1)], up=n)


def build():
    d = Dino("Lanterfly", PAL, "Pterosaur", 0.7)
    Q = [(0.75, 0, 0.75, 0.34, 0.34), (0.2, 0, 1.25, 0.66, 0.66), (-0.2, 0, 2.15, 0.9, 0.9), (-0.12, 0, 3.0, 0.62, 0.6), (0.15, 0, 3.85, 1.05, 1.05),
         (0.3, 0, 4.65, 0.6, 0.62), (0.4, 0, 5.3, 0.5, 0.52), (0.9, 0, 5.8, 0.48, 0.5)]
    S = leib(d, Q, 11, 3, 5, up=(-1, 0, 0.35), tails=3, necks=2, ring="bd", fin=None)
    d.remove(lambda p: p.name in [f"sr{i}" for i in range(5, 11)] + ["sr1", "su4", "su0", "su1", "su3", "su8", "su9", "su10"])
    k = dhead(d, (0.95, 0, 5.62), pitch(-6), 1.28, parent=S[-1]["j"], jaw_open=14, skull=(0.88, 0.84, 0.66), snout=(0.92, 0.48, 0.3), bridge=0.75, taper=0.72,
              nose="bump", brow=12, eye=1.3, upper=2, lower=0, fang=1.3, cheek=False, top="gd", lip="bd", under="b")
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, 0.84, 1.35, 0.38)
    for sd, s in SIDES:                                          # Fühler: weiter Bogen nach vorne oben, Goldkugel
        A = [k.p(p) for p in ((0.15, 0.2 * s, 0.62), (-0.1, 0.45 * s, 1.35), (0.25, 0.85 * s, 2.0), (1.0, 1.15 * s, 2.2))]
        P = smooth(A, 4)
        for i in range(4):
            q = 0.17 - 0.02 * i
            d.beam(f"fa{sd}{i}", P[i], P[i + 1], q, q, "gd", "Head", extend=0.08)
        d.box(f"fb{sd}", (0.42,) * 3, P[-1], "bd", "Head", rot=rot(roll(45), pitch(35)))
        k.blade(f"oh{sd}", (-0.12, s * 0.38, 0.34), (-0.8, s * 0.85, 0.5), 0.4, (0.3, 0, 1), 0.1, "bd")
    f, nr = polar((0.8, 0.56, 0.14))
    for sd, s in SIDES:
        U, L = (-0.1, 0.36, 4.3), (-0.2, 0.34, 3.75)
        jw, jt, j2 = f"Wing{sd}", f"WingTip{sd}", f"Wing2{sd}"
        d.joint(jw, "Body", mirror(U, s)), d.joint(jt, jw, mirror(f(U, 40, 0.5), s)), d.joint(j2, "Body", mirror(L, s))
        laterne(d, "wo", U, ((20, 4.0), (39, 4.7), (58, 4.6), (77, 4.0), (95, 3.2)), f, nr, s, sd, (jt, jt, jw, jw), 0.0)
        laterne(d, "wu", L, ((99, 2.9), (120, 3.2), (141, 3.1), (160, 2.5)), f, nr, s, sd, (j2,) * 3, -0.16)
        # Ärmchen und Beinchen, angewinkelt
        for nm, pre, H, K, F, w in (("ArmUpper", "ar", (0.4, 0.42, 3.95), (0.85, 0.66, 3.45), (1.35, 0.5, 3.7), 0.27), ("LegUpper", "lg", (0.05, 0.32, 3.0), (0.6, 0.5, 2.7), (0.55, 0.48, 2.1), 0.3)):
            H, K, F = (mirror(p, s) for p in (H, K, F))
            j = d.joint(f"{nm}{sd}", "Body", H)
            d.beam(f"{pre}a{sd}", H, K, w, w * 1.1, "g", j, extend=0.14)
            d.beam(f"{pre}b{sd}", K, F, w * 0.76, w * 0.76, "gd", j, extend=0.1)
            v = norm(vsub(F, K))
            d.spike(f"{pre}c{sd}", 0.22, 0.38, F, v, "w", j)
    # Festquaste: Goldknoten und fünf rote Fransen
    e = Q[0][:3]
    v = norm((0.5, 0, -0.75))
    j = d.joint("Tassel", S[0]["j"], e)
    d.box("qk", (0.5,) * 3, vadd(e, vmul(v, 0.12)), "bd", j, rot=rot(roll(45), pitch(35)))
    for i, (y, L) in enumerate(((0, 1.25), (0.55, 1.05), (-0.55, 1.05))):
        w = norm(vadd(v, (0, y, 0)))
        blade(d, f"qf{i}", vadd(e, vmul(w, 1.25 * L)), vadd(e, vmul(w, 0.1)), 0.52, (0.8, 0, 0.5), 0.2 + 0.03 * i, "p", j)
    return finish(d, never=("w", "q", "fa", "fb", "sb"))

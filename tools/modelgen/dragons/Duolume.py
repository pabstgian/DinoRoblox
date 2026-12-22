"""Duolume – Hybrid Dualflare + Auroret, Epic. Eleganter Wyvern, steht hoch auf zwei Beinen, Brust vorne.

Erkennungsmerkmal: zwei leuchtende Schwänze winden sich umeinander wie eine gedrehte Lichtschnur und enden in zwei Lichtfächern.
Linker Flügel mint, rechter violett; die beiden Hörner treffen sich zu einem Herzbogen.
Gelenke: Neck, Neck2, Wing/WingTip, LegUpper/LegLower/Foot, Tail1 (Ansatz), TailL1..3, TailR1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.40, 0.22, 0.70),            # g   Tiefviolett
    light=(0.42, 1.0, 0.78),       # gl  Mint (leuchtet)
    dark=(0.27, 0.13, 0.50),       # gd  dunkles Violett
    darker=(0.14, 0.07, 0.30),     # gdd Nacht
    belly=(0.80, 1.0, 0.92),       # b   helles Mint
    belly_dark=(0.86, 0.42, 1.0),  # bd  helles Violett (leuchtet)
    mouth=(0.95, 0.40, 0.62),
    eye=(0.60, 1.0, 0.86),         # am  Mintlicht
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


def ferse(d):
    """Ferse minimal schmaler: kein Flackern gegen den Lauf."""
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)


def build():
    d = Dino("Duolume", PAL, "Avian", 0.47)
    Q = [(-2.1, 0, 3.1, 0.8, 0.8), (-1.1, 0, 3.75, 1.15, 1.2), (-0.35, 0, 4.4, 0.95, 0.95), (0.55, 0, 5.4, 1.5, 1.6), (1.2, 0, 6.5, 0.95, 1.05), (1.1, 0, 7.7, 0.72, 0.78),
         (1.15, 0, 8.7, 0.64, 0.68), (1.8, 0, 9.4, 0.6, 0.64)]
    S = leib(d, Q, 10, 1, 4, tails=1, necks=2, ring=None, fin="bd", fin_h=0.5, fin_every=2, belly="b")
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.18)), pitch(-8), 1.38, parent=S[-1]["j"], jaw_open=15, skull=(0.92, 0.8, 0.6), snout=(1.1, 0.46, 0.3),
              bridge=0.8, taper=0.68, nose="flat", brow=16, eye=1.15, upper=2, lower=1, fang=1.2, top="gd", lip="bd", under="b", cheek=False)
    d.remove(lambda p: p.name in ("hroof", "hbrt", "hju"))
    eyes(d, k, 0.8, 1.2, 0.34)
    # Herzbogen
    for sd, s in SIDES:
        r = "gl" if s > 0 else "bd"
        P = smooth([k.p((x, y * s, z)) for x, y, z in ((-0.1, 0.22, 0.5), (-0.24, 0.72, 0.98), (-0.36, 0.98, 1.5), (-0.46, 0.8, 1.98), (-0.48, 0.38, 2.06), (-0.42, 0.03, 1.68))], 6)
        for i in range(6):
            w = 0.36 - 0.025 * i
            d.beam(f"hz{sd}{i}", P[i], P[i + 1], w, w, "gdd" if i == 0 else r, "Head", up=k.dir((1, 0, 0.2)), extend=0.14)
        k.blade(f"oh{sd}", (-0.2, s * 0.36, 0.3), (-1.05, s * 0.8, 0.15), 0.38, (0.3, 0, 1), 0.1, r)
    # spitze Hautflügel
    Sh, E, W = (0.45, 0.72, 6.0), (-0.45, 1.75, 7.0), (-0.1, 2.9, 8.2)
    T = [(-2.6, 5.7, 11.6), (-4.0, 4.9, 7.9), (-3.6, 3.3, 5.5)]
    bat_wing(d, Sh, E, W, T, (-1.1, 0.5, 4.3), bone=0.24, th=0.09, sag=0.24, inner_sag=0.28, membrane="gl", bone_role="g", finger_role="gd", claw="b", two=True)
    for p in d.parts:
        if p.name[:3] in ("wma", "wmb", "wmc", "wmd", "wme", "wmf") and p.joint.endswith("R"):
            p.role = "bd"
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-0.9, 0.55, 3.7), (-0.75, 0.72, 2.2), (-0.9 + 0.35 * s, 0.82, 0.15), 0.92, dark="gd", nail="b", claw=0.34)
        gem(d, f"fr{sd}", (0.45, 0.9 * s, 5.3), (0.5, 0, 1), (0, s, 0), 0.6, 0.12, "gl" if s > 0 else "bd")
    ferse(d)
    # gedrehte Lichtschnur
    n = 11
    C = smooth([(-1.9, 0, 3.2), (-3.2, 0, 2.2), (-4.9, 0, 1.6), (-6.6, 0, 1.9), (-7.9, 0, 3.0), (-8.5, 0, 4.3)], n)
    F = []
    for i in range(n + 1):
        t = norm(vsub(C[min(n, i + 1)], C[max(0, i - 1)]))
        F.append((t, norm(cross((0, 1, 0), t))))
    ends = {}
    for m, (sd, s) in enumerate(SIDES):
        P = []
        for i in range(n + 1):
            a = math.radians(180 * m + 72 * i)
            r = 0.16 + 0.36 * min(1, i / 3)
            e = max(0, i - n + 2) * 0.5 * s                     # die Enden laufen auseinander
            P.append(vadd(vadd(C[i], (0, e, 0)), vadd(vmul((0, 1, 0), r * math.cos(a)), vmul(F[i][1], r * math.sin(a)))))
        par = "Tail1"
        for i in range(n):
            if i in (0, 4, 8):
                q = f"Tail{sd}{(0, 4, 8).index(i) + 1}"
                d.joint(q, par, P[i])
                par = q
            w = 0.56 - 0.022 * i
            d.beam(f"ls{sd}{i}", P[i], P[i + 1], w, w, "gl" if m == 0 else "bd", par, extend=0.22, up=F[i][1])
        ends[sd] = (P[-1], par)
    for sd, s in SIDES:                                          # zwei Lichtfächer
        p, j = ends[sd]
        t = norm(vadd(F[-1][0], (-0.1, 0.55 * s, 0)))
        nr = norm(cross(t, norm(cross(t, (0.75, 0.3 * s, 0.1)))))
        for i, a in enumerate((-46, 0, 46)):
            v = rotate_about(t, nr, a)
            blade(d, f"lf{sd}{i}", vadd(p, vmul(v, 2.3 if i == 1 else 1.8)), vadd(p, vmul(v, -0.1)), 1.15, nr, 0.14 + 0.03 * (i % 2),
                  ("gl" if s > 0 else "bd") if i % 2 == 0 else "b", j)
    return finish(d, neon_names=("lsL", "lsR", "lfL", "lfR", "hz"), never=("ls", "lf", "hz", "w", "sb", "lt"))

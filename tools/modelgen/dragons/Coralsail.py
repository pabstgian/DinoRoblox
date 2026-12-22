"""Coralsail – Hybrid Scorchsail + Coralwyrm (Feuer + Eis), Epic, Grösse 6. Seedrache mit langem Rumpf und vier Paddelbeinen.

Erkennungsmerkmal: riesiges Rückensegel (Scorchsail), dessen Strahlen Korallenäste sind (Coralwyrm). Türkiser Leib, hoher Hals, zwei
kleine Fächerflossen als Flügel, Korallenäste seitlich am Kopf, grosse gegabelte Schwanzflosse.
Gelenke: FlipperFront, FlipperBack, Wing, Sail, Neck, Neck2, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.14, 0.76, 0.80),            # g   Türkis
    light=(0.62, 0.97, 0.94),      # gl  helles Türkis
    dark=(1.0, 0.36, 0.24),        # gd  Korallenrot
    darker=(0.04, 0.34, 0.45),     # gdd Petrol
    belly=(1.0, 0.92, 0.78),       # b   Sand
    belly_dark=(1.0, 0.63, 0.38),  # bd  Korallenorange (Segel)
    mouth=(0.96, 0.44, 0.50),
    eye=(1.0, 0.90, 0.30),
)


def leib(d, Q, n, hip, chest, bevel=1.0, round_role="g", **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), round_role, q["j"])
    return S


def eyes(d, k, W, e=1.2, z=0.36, pup=0.12):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh") or p.name in ("hroof", "hbrt", "hju"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pup * e, 0.09 * e, 0.19 * e), (x + 0.065 - pup * e / 2, s * (y + 0.07 - 0.045 * e), z), "k")


def koralle(d, name, P, w, j, twigs=(), role="gd"):
    """Korallenast entlang P mit Zweigen (Stück, Anteil, Richtung, Länge) und hellen Knubbeln."""
    n = len(P) - 1
    for i in range(n):
        q = w * (1 - 0.3 * i / n)
        d.beam(f"{name}{i}", P[i], P[i + 1], q, q, role, j, extend=q * 0.45)
    d.box(f"{name}k", (w,) * 3, P[-1], "b", j, rot=rot(yaw(45), pitch(35)))
    for i, (m, t, v, L) in enumerate(twigs):
        a = vlerp(P[m], P[m + 1], t)
        e = vadd(a, vmul(norm(v), L))
        d.beam(f"{name}z{i}", a, e, w * 0.62, w * 0.62, role, j)
        d.box(f"{name}y{i}", (w * 0.8,) * 3, e, "b", j, rot=rot(yaw(45), pitch(35)))


def paddel(d, pre, sd, s, j, a, m, e, t, w):
    """Paddelbein: kräftiger Arm, breites Blatt mit korallenroter Vorderkante."""
    a, m, e, t = (mirror(p, s) for p in (a, m, e, t))
    d.joint(j + sd, "Body", a)
    d.beam(f"{pre}a{sd}", a, m, w, w * 0.6, "g", j + sd, extend=0.3)
    d.beam(f"{pre}s{sd}", m, e, 0.32, 0.3, "gd", j + sd, extend=0.2)
    tri(d, f"{pre}h{sd}", m, e, t, 0.2, "gl", j + sd)
    tri(d, f"{pre}i{sd}", vlerp(a, m, 0.35), m, t, 0.2, "gl", j + sd)


def build():
    d = Dino("Coralsail", PAL, "MarineReptile", 0.7)
    Q = [(-7.5, 0, 2.55, 0.34, 0.42), (-6.3, 0, 1.95, 0.55, 0.6), (-4.6, 0, 1.55, 1.0, 1.0), (-2.6, 0, 1.7, 1.65, 1.45), (-0.6, 0, 1.85, 1.95, 1.65), (1.2, 0, 2.3, 1.7, 1.65),
         (2.2, 0, 3.5, 1.05, 1.1), (2.3, 0, 4.9, 0.82, 0.86), (2.5, 0, 6.2, 0.74, 0.76), (3.3, 0, 6.9, 0.7, 0.72)]
    S = leib(d, Q, 14, 3, 6, tails=3, necks=2, up=(-0.45, 0, 1), ring=None, fin=None, belly="b")
    d.remove(lambda p: p.name in ("su0", "su1", "su2"))
    for i, q in enumerate(S[9:13:2]):
        blade(d, f"nz{i}", q["at"](0.1, 0, q["h"] * 0.4), q["at"](-0.45, 0, q["h"] * 0.5 + 0.55), 0.62, q["y"], 0.14, "gd", q["j"])
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.2)), pitch(-8), 1.45, parent=S[-1]["j"], jaw_open=17, skull=(0.95, 0.84, 0.62), snout=(1.0, 0.54, 0.33), bridge=0.68, taper=0.76,
              nose="bump", brow=14, eye=1.2, upper=2, lower=1, tooth=0.15, fang=1.1, top="gdd", lip="gd", under="b", cheek=False)
    eyes(d, k, 0.84, 1.25, 0.36)
    for sd, s in SIDES:                                          # Korallenäste zur Seite
        P = [k.p(p) for p in ((-0.12, 0.34 * s, 0.5), (-0.35, 0.95 * s, 0.8), (-0.6, 1.45 * s, 1.35))]
        koralle(d, f"ho{sd}", P, 0.32, "Head", ((0, 0.75, (0.25, 0.3 * s, 1), 0.85), (1, 0.4, (-0.3, 1.0 * s, 0.1), 0.75)))
    # Segel: Strahlen sind Korallenäste
    B = [(0.75, 2.85), (-0.55, 2.7), (-1.85, 2.5), (-3.15, 2.3), (-4.4, 2.05)]
    G = [(0.35, 5.0), (-1.3, 7.2), (-3.0, 7.5), (-4.7, 6.3), (-5.9, 4.2)]
    d.joint("Sail", "Body", (-1.8, 0, 2.5))
    for i in range(5):
        b, h = (B[i][0], 0, B[i][1] - 0.3), (G[i][0], 0, G[i][1])
        m = vadd(vlerp(b, h, 0.5), (0.15, 0, 0))
        o = 1 if i % 2 else -1
        koralle(d, f"sg{i}", [b, m, h], 0.34, "Sail", ((1, 0.62, (0.5, 0.85 * o, 0.75), 0.95), (1, 0.8, (-0.55, -0.85 * o, 0.7), 0.8))[:2 if 0 < i < 4 else 1])
    for i in range(4):
        b0, b1 = (B[i][0], 0, B[i][1] - 0.2), (B[i + 1][0], 0, B[i + 1][1] - 0.2)
        h0, h1 = (vlerp((B[q][0], 0, B[q][1]), (G[q][0], 0, G[q][1]), 0.86) for q in (i, i + 1))
        m = vlerp(vlerp(h0, h1, 0.5), vlerp(b0, b1, 0.5), 0.14)
        tri(d, f"sm{i}", b0, h0, m, 0.14, "bd", "Sail"), tri(d, f"sn{i}", b1, m, h1, 0.14, "bd", "Sail"), tri(d, f"so{i}", b0, b1, m, 0.14, "bd", "Sail")
    # Fächerflossen-Flügel
    for sd, s in SIDES:
        a = mirror((1.05, 0.8, 3.0), s)
        w = mirror((0.75, 1.75, 3.9), s)
        T = [mirror(p, s) for p in ((0.5, 3.0, 6.2), (-0.8, 4.1, 5.2), (-1.2, 3.4, 3.5))]
        jw = d.joint(f"Wing{sd}", "Body", a)
        d.beam(f"wa{sd}", a, w, 0.46, 0.46, "g", jw, extend=0.25)
        for i, t in enumerate(T):
            d.beam(f"wf{sd}{i}", w, t, 0.2, 0.2, "gdd", jw, extend=0.08)
        for i in range(2):
            tri(d, f"wm{sd}{i}", w, T[i], T[i + 1], 0.12, "gl" if i % 2 == 0 else "g", jw)
        tri(d, f"wn{sd}", w, T[2], a, 0.12, "gl", jw)
        paddel(d, "pv", sd, s, "FlipperFront", (0.9, 0.8, 1.6), (1.1, 1.75, 0.95), (0.35, 3.6, 0.15), (-0.95, 2.5, 1.0), 0.75)
        paddel(d, "ph", sd, s, "FlipperBack", (-2.5, 0.75, 1.3), (-2.5, 1.6, 0.8), (-3.3, 3.2, 0.15), (-4.4, 2.1, 0.9), 0.7)
        for i, (x, z, g) in enumerate(((0.3, 2.3, 0.66), (-1.1, 2.1, 0.54))):
            gem(d, f"fl{sd}{i}", (x, 1.06 * s, z), (1, 0, 0), (0, s, 0), g, 0.2, "gdd")
    # gegabelte Schwanzflosse
    e, v = Q[0][:3], norm(vsub(Q[0][:3], Q[1][:3]))
    j = S[0]["j"]
    u = norm(cross((0, 1, 0), v))
    u = u if u[2] > 0 else vmul(u, -1)
    for i, (o, L) in enumerate(((1, 2.9), (-1, 2.6))):
        tip = vadd(e, vadd(vmul(u, o * L * 0.72), vmul(v, L * 0.8)))
        r0, m = vadd(e, vmul(v, -0.9)), vadd(e, vmul(v, 1.05))
        tri(d, f"tf{i}", r0, m, tip, 0.2, "bd", j)
        d.beam(f"tg{i}", r0, tip, 0.26, 0.26, "gd", j, extend=0.05)
        d.spike(f"ty{i}", 0.28, 0.8, vadd(tip, vmul(norm(vsub(tip, r0)), -0.05)), vsub(tip, r0), "gd", j)
    return finish(d, never=("hsk", "hau", "s", "w", "p", "tf", "tg", "ho", "hho"))

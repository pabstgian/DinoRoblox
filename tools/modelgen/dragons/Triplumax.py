"""Triplumax – Hybrid Trihydron + Plumazol, Legendary. Stolzer Laufvogel-Drache auf zwei Beinen mit drei langen Hälsen.

Erkennungsmerkmal: drei Hälse als Fächer in drei Papageienfarben (rot, gelb, blau), jeder Kopf mit eigener Federkrone.
Grosse Papageienflügel in Rot, Gelb und Blau, dahinter ein Fächer aus sieben bunten Federn. Leib dunkelgrün.
Gelenke: Mitte = Neck, Neck2, Head, Jaw; links H1Neck, H1Neck2, H1Head, H1Jaw; rechts H2...; Wing/WingTip, Leg*, Tail1, Tail2.
"""
from dragons._bausteine import *

PAL = palette(
    (0.10, 0.52, 0.30),            # g   Dunkelgrün
    light=(0.44, 0.86, 0.26),      # gl  Papageiengrün
    dark=(0.08, 0.36, 0.24),       # gd  tiefes Grün
    darker=(0.12, 0.14, 0.26),     # gdd Krallen, Augenring
    belly=(1.0, 0.80, 0.10),       # b   Papageiengelb
    belly_dark=(0.12, 0.42, 1.0),  # bd  Papageienblau
    mouth=(0.96, 0.14, 0.16),      # p   Papageienrot
    mouth_dark=(0.62, 0.06, 0.14),
    teeth=(1.0, 0.97, 0.90),
    eye=(1.0, 0.95, 0.55),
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

def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13, shine=False):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")
        if shine:
            k.box(f"ax{sd}", (0.07 * e, 0.06 * e, 0.07 * e), (x + 0.08 - pw / 2 * e, s * (y + 0.085 - 0.03 * e), z + 0.05 * e), "w", lod=LOD_DETAIL)

def polar(nr):
    """Flügelebene der linken Seite mit Normale nr: f(o, Winkel, r), Winkel 0 = oben, 90 = nach aussen/hinten, 180 = unten."""
    nr = norm(nr)
    e1 = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
    e2 = cross(e1, nr)

    def f(o, a, r, up=0.0):
        a = math.radians(a)
        return vadd(vadd(o, vmul(nr, up)), vadd(vmul(e1, r * math.cos(a)), vmul(e2, r * math.sin(a))))
    return f, nr

def ferse(d):
    """Ferse minimal schmaler: kein Flackern gegen den Lauf."""
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)


def build():
    d = Dino("Triplumax", PAL, "Avian", 0.6)
    Q = [(-3.6, 0, 5.0, 0.7, 0.7), (-2.7, 0, 4.7, 1.05, 1.0), (-1.4, 0, 4.7, 1.75, 1.8), (0.0, 0, 5.1, 2.05, 2.1), (1.2, 0, 5.8, 1.75, 1.75), (1.8, 0, 6.35, 1.3, 1.3)]
    S = leib(d, Q, 7, 2, 5, tails=2, necks=0, ring=None, fin=None, belly="gl")
    for p in d.parts:
        if p.name[:2] == "su":
            p.size = (p.size[0] * 1.06, p.size[1], p.size[2] + 0.18)
    # drei Hälse: Mitte rot und hoch, links gelb und tief nach vorne, rechts blau
    N = (("", "p", "pd", [(1.35, 0, 6.1), (1.95, 0, 7.3), (1.7, 0, 8.9), (1.65, 0, 10.3), (2.1, 0, 11.2)], 0, 1.5),
         ("H1", "b", "gl", [(1.45, 0.45, 6.0), (2.7, 1.35, 6.5), (3.2, 2.2, 7.4), (3.3, 2.7, 8.3), (3.75, 2.95, 8.95)], 20, 1.4),
         ("H2", "bd", "gl", [(1.45, -0.45, 6.0), (2.5, -1.3, 6.7), (2.7, -2.25, 7.7), (2.6, -2.8, 8.8), (2.95, -3.05, 9.6)], -20, 1.4))
    for h, (pre, col, zack, pts, yw, sc) in enumerate(N):
        P = smooth(pts, 6)
        jn = [pre + "Neck"] * 3 + [pre + "Neck2"] * 3
        d.joint(jn[0], "Body", P[0]), d.joint(jn[3], jn[0], P[3])
        for i in range(6):
            w = 1.02 - 0.075 * i
            d.beam(f"n{h}{i}", P[i], P[i + 1], w, w * 1.06, "g" if i == 0 else col, jn[i], up=(-1, 0, 0.3), extend=0.3 * w)
            if i in (2, 4):                                      # Nackenfedern
                m = vlerp(P[i], P[i + 1], 0.5)
                blade(d, f"z{h}{i}", vadd(m, (-w * 0.4, 0, 0)), vadd(m, (-w * 0.5 - 0.62, 0, 0.3)), 0.6, (0, 1, 0), 0.18, zack, jn[i])
        q = f"q{h}"
        k = dhead(d, vadd(P[-1], (0.02, 0, -0.22)), mmul(yaw(yw), pitch(2)), sc, j=pre + "Head", jj=pre + "Jaw", parent=jn[5], pre=q, jaw_open=(22, 12, 17)[h], skull=(0.9, 0.82, 0.68),
                  snout=(0.92, 0.52, 0.36), bridge=0.85, taper=0.8, nose=None, brow=(16, 6, 12)[h], eye=1.15, upper=1, lower=0, fang=0, hook=0.42, cheek=False,
                  main=col, top=("pd", "bd", "gdd")[h], lip="gdd", under=col)
        d.remove(lambda p: p.name[:2] == q and (p.name[2:] in ("brt", "ju", "roof", "sktop", "to", "jb") or p.name[2:4] == "ut"))
        eyes(d, k, 0.82, 1.25, 0.38, pre=q)
        for p in d.parts:                                        # Schnabelspitze dunkel
            if p.name == q + "snb":
                p.role = "gdd"
        if h == 0:                                               # Krone 1: stehender Fächer
            for i, (a, L, r) in enumerate(((-38, 1.0, "b"), (0, 1.35, "p"), (38, 1.0, "b"))):
                t = math.radians(a)
                k.blade(f"kr{i}", (0.0, 0.18 * math.sin(t) * 2, 0.62), (-0.35, L * math.sin(t), 0.62 + L * math.cos(t)), 0.46, (1, 0, 0.3), 0.16 + 0.03 * (i % 2), r)
        elif h == 1:                                             # Krone 2: Kakadu-Haube, nach hinten geschwungen
            for i, (a, L) in enumerate(((62, 1.0), (100, 1.35), (138, 1.35))):
                t = math.radians(a)
                x = 0.15 - 0.2 * i
                k.blade(f"kr{i}", (x, 0, 0.62), (x + L * math.cos(t), 0, 0.6 + L * math.sin(t)), 0.5, (0, 1, 0), 0.2 + 0.03 * i, ("p", "b", "p")[i])
        else:                                                    # Krone 3: zwei breite Ohrfedern und ein Kamm
            k.blade("kr0", (0.0, 0, 0.6), (-0.75, 0, 1.6), 0.6, (0, 1, 0), 0.22, "gl")
            for sd, s in SIDES:
                k.blade(f"kr{sd}", (-0.15, s * 0.36, 0.5), (-0.85, s * 1.05, 0.95), 0.5, (0.5, -0.3 * s, 1), 0.16, "b")
    # Papageienflügel: rot, gelb, blau in drei Zonen
    f, nr = polar((0.66, 0.6, 0.2))
    Sh = (0.3, 0.95, 5.9)
    E = f(Sh, 48, 1.7)                                           # Arm liegt ganz in der Flügelebene
    W = f(E, 34, 2.3)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        n = M(nr)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(vadd(Sh, (0.1, -0.2, -0.15))), M(E), 0.6, 0.6, "p", jw, extend=0.3)
        d.beam(f"wb{sd}", M(E), M(W), 0.5, 0.5, "p", jw, extend=0.25)
        for i in range(8):
            t = i / 7
            p = W if i < 3 else vlerp(W, E, (i - 2) * 0.33) if i < 6 else vlerp(E, Sh, (i - 5) * 0.36)
            a = (12, 34, 56, 74, 90, 105, 119, 132)[i]
            L = (4.6, 5.3, 5.6, 5.5, 5.3, 4.9, 4.4, 3.8)[i]
            j = jt if i < 4 else jw
            u = 0.05 * i
            A = [f(p, a, L * q, u) for q in (0, 0.36, 0.7, 1)]
            plate(d, f"wf{sd}{i}", M(A[0]), M(A[1]), 1.12, 0.15, n, "p", j)
            plate(d, f"wg{sd}{i}", M(vlerp(A[1], A[2], -0.02)), M(A[2]), 1.24, 0.13, n, "b" if i % 2 == 0 else "gl", j)
            blade(d, f"wh{sd}{i}", M(vlerp(A[2], A[3], 0.005)), M(A[3]), 1.24, n, 0.16, "bd", j)
        # lange Laufbeine
        drake_leg(d, sd, s, (-0.55, 0.85, 4.4), (0.0, 1.1, 2.55), (-0.35, 1.2, 0.17), 1.15, dark="b", nail="w", scale="gd", claw=0.36, foot=1.2)
    ferse(d)
    # Schwanzfächer aus sieben Federn
    e = (-3.5, 0, 5.05)
    b, n = norm((-0.80, 0, 0.60)), norm((0.6, -0.42, 0.75))
    n = norm(vsub(n, vmul(b, dot(n, b))))
    c = cross(b, n)
    for i, r in enumerate(("bd", "p", "b", "gl", "b", "p", "bd")):
        a = math.radians(-66 + 22 * i)
        v = vadd(vmul(b, math.cos(a)), vmul(c, math.sin(a)))
        o = vadd(e, vmul(n, 0.05 * abs(i - 3)))
        L = 3.6 - 0.22 * abs(i - 3)
        m = vadd(o, vmul(v, L * 0.7))
        plate(d, f"tf{i}", o, m, 0.86, 0.14, n, r, "Tail2")
        blade(d, f"tg{i}", vadd(m, vmul(v, 0.01)), vadd(o, vmul(v, L)), 0.86, n, 0.14, "gdd" if r != "gl" else "b", "Tail2")
    return finish(d, keep=152, never=("w", "n", "sb", "lth", "ltk", "lsh", "lfe", "q0sk", "q1sk", "q2sk", "q0a", "q1a", "q2a", "hau", "q0sn", "q1sn", "q2sn", "q0bw", "q1bw", "q2bw"))

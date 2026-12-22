"""Pyremourne – Hybrid Infernarch + Grimsoot, Secret. Hagerer Totenkaiser auf vier langen Beinen, Hals gesenkt, Rippen offen.

Erkennungsmerkmal: im offenen Brustkorb brennt violettes Feuer. Hohe Knochenkrone mit violetter Flamme, Knochenflügel mit einer Haut aus
violettem Feuer, der Schwanz endet als riesige Sense. Knochenweiss und Schwarz.
Gelenke: Neck..Neck3, Crown (Flamme), Core (Feuer in den Rippen), Wing/WingTip, Leg*/Front*, Tail1..4, Scythe (Schwanzsense).
"""
from dragons._bausteine import *

PAL = palette(
    (0.24, 0.21, 0.31),            # g   Schwarz
    light=(0.55, 0.16, 0.95),      # gl  tiefes Violettfeuer
    dark=(0.36, 0.31, 0.46),       # gd  Schwarz heller
    darker=(0.10, 0.08, 0.15),     # gdd Tiefschwarz
    belly=(1.0, 0.96, 0.86),       # b   Knochen
    belly_dark=(0.82, 0.75, 0.72), # bd  Knochen Schatten
    mouth=(0.62, 0.20, 0.86),
    eye=(0.76, 0.42, 1.0),         # am  helles Violettfeuer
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

def ferse(d):
    """Ferse minimal schmaler: kein Flackern gegen den Lauf."""
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)

def sichel(d, name, P, W, inn, th, j, role="w", edge=None):
    """Sense: P = Aussenkante (n+1 Punkte), W = Breite je innerem Stück (n-2), inn = Richtung nach innen (Funktion von Punkt und
    Tangente). Mitte aus Platten, beide Enden je ein Dreieck. edge = Farbrolle der leuchtenden Schneide innen."""
    n = len(P) - 1
    for i in range(1, n - 1):
        a, b, w = P[i], P[i + 1], W[i - 1]
        o = inn(vlerp(a, b, 0.5), vsub(b, a))
        nrm = norm(cross(vsub(b, a), o))
        a, b = vlerp(a, b, -0.04), vlerp(a, b, 1.04)
        plate(d, f"{name}s{i}", vadd(a, vmul(o, w / 2)), vadd(b, vmul(o, w / 2)), w, th + 0.02 * (i % 2), nrm, role, j)
        if edge:
            a, b = vlerp(a, b, 0.1), vlerp(a, b, 0.9)
            plate(d, f"{name}k{i}", vadd(a, vmul(o, w)), vadd(b, vmul(o, w)), w * 0.24, th * 1.5 + 0.02 * (i % 2), nrm, edge, j)
    for e, (p, q, w) in enumerate(((P[1], P[0], W[0]), (P[n - 1], P[n], W[-1]))):
        o = inn(p, vsub(p, q) if e else vsub(q, p))
        tri(d, f"{name}t{e}", p, vadd(p, vmul(o, w * 0.94)), q, th, role, j)


def build():
    d = Dino("Pyremourne", PAL, "Sauropod", 0.45)
    Q = [(-8.6, 0, 7.0, 0.42, 0.42), (-7.9, 0, 5.5, 0.5, 0.5), (-6.4, 0, 4.6, 0.62, 0.62), (-4.5, 0, 4.9, 0.8, 0.82), (-2.7, 0, 5.8, 1.35, 1.3), (-0.8, 0, 6.35, 0.72, 0.66), (1.1, 0, 6.7, 1.3, 1.15),
         (2.6, 0, 7.05, 0.98, 1.05), (3.9, 0, 6.85, 0.84, 0.9), (4.8, 0, 6.05, 0.8, 0.84)]
    S = leib(d, Q, 15, 4, 6, bevel=9, tails=4, necks=3, ring=None, fin="b", fin_h=1.0, fin_every=2, belly=None)
    d.remove(lambda p: p.name in ("sf0a", "sf0b", "sf14a", "sf14b"))
    for i in range(11, 14):                                      # Knochenplatten vorne am Hals
        q = S[i]
        d.add(f"nb{i}", "box", (q["L"] * 0.7, q["w"] * 0.8, 0.22), q["at"](0, 0, -q["h"] * 0.5), cols(q["x"], q["y"], q["z"]), "b", q["j"])
    k = dhead(d, (4.85, 0, 5.75), pitch(-10), 1.95, parent=S[-1]["j"], jaw_open=16, skull=(0.92, 0.84, 0.64), snout=(1.05, 0.52, 0.34), bridge=0.72, taper=0.76,
              nose="flat", brow=24, eye=1.2, upper=3, lower=2, tooth=0.14, fang=1.4, cheek=False, main="b", top="bd", lip="gdd", under="bd")
    d.remove(lambda p: p.name in ("hroof", "hju", "hsktop"))
    for p in d.parts:
        if p.name in ("hjw", "hjb"):
            p.role = "gd"
    eyes(d, k, 0.84, 1.35, 0.35)
    # Knochenkrone mit Flamme
    k.box("kr", (0.78, 0.98, 0.2), (-0.02, 0, 0.7), "gdd")
    for i, (x, y, L) in enumerate(((0.32, 0, 1.15), (0.22, 0.36, 1.5), (0.22, -0.36, 1.5), (-0.1, 0.46, 1.9), (-0.1, -0.46, 1.9), (-0.38, 0.28, 2.2), (-0.38, -0.28, 2.2))):
        a = (x, y, 0.72)
        k.blade(f"kz{i}", a, (x * 1.2 - 0.25, y * 1.5, 0.72 + L), 0.34, (1, y * 2.2, 0.1), 0.17, "b")
    d.joint("Crown", "Head", k.p((0, 0, 0.75)))
    n0 = len(d.parts)
    k.blade("kf0", (-0.05, 0, 0.75), (-0.3, 0, 2.35), 0.62, (0, 1, 0), 0.4, "gl")
    k.blade("kf1", (-0.05, 0, 0.75), (-0.2, 0, 2.0), 0.6, (1, 0, 0), 0.3, "am")
    for p in d.parts[n0:]:
        p.joint = "Crown"
    # Brustkorb: Feuerkern hinter Rippen
    C = (-0.3, 0, 4.75)
    d.joint("Core", "Body", C)
    ball(d, "co", C, 1.0, "am", "Core", stretch=(1.6, 1.0, 1.2), simple=True)
    for i, (x, h) in enumerate(((-1.3, 1.5), (-0.1, 1.9))):      # Flammen schlagen durch das Rückgrat
        blade(d, f"cf{i}", (x, 0, 5.9), (x - 0.7, 0, 6.5 + h), 1.1, (0, 1, 0), 0.34 + 0.04 * i, "am" if i else "gl", "Core")
    for i, (x, w, z0) in enumerate(((-1.65, 1.1, 3.75), (-0.8, 1.32, 3.4), (0.05, 1.4, 3.35), (0.9, 1.25, 3.6))):
        top = 6.15 + 0.17 * x
        for sd, s in SIDES:
            R = [(x, 0.25 * s, top), (x + 0.1, w * s, top - 0.45), (x + 0.22, (w + 0.08) * s, (top + z0) / 2 - 0.1), (x + 0.4, 0.42 * s, z0)]
            for q in range(3):
                d.beam(f"ri{sd}{i}{q}", R[q], R[q + 1], 0.3, 0.26, "b", up=(1, 0, 0), extend=0.1)
    d.beam("rs", (-1.4, 0, 3.55), (1.35, 0, 3.55), 0.7, 0.26, "b", extend=0.1)
    for i, z in enumerate((5.4, 4.75, 4.1)):                    # Rippenbögen vorne, dazwischen leuchtet das Feuer
        d.box(f"rv{i}", (0.28, 2.5 - 0.4 * i, 0.28), (1.24 - 0.02 * i, 0, z), "b")
    # Beine: lang und dünn, Knochenknie
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-2.6, 0.78, 5.5), (-2.4, 1.05, 3.1), (-2.7, 1.15, 0.2), 0.92, dark="b", nail="gdd", claw=0.42, toes=2, foot=1.1)
        drake_leg(d, sd, s, (1.3, 1.1, 6.0), (1.3, 1.5, 3.2), (1.6, 1.6, 0.19), 0.88, ("FrontUpper", "FrontLower", "FrontFoot"), dark="b", nail="gdd", claw=0.42, pre="v", front=True, toes=2, foot=1.1)
        d.box(f"kn{sd}", (0.36, 0.74, 0.8), (-1.68, 1.12 * s, 3.2), "b", f"LegLower{sd}", rot=pitch(18))
        d.box(f"kp{sd}", (0.24, 0.62, 1.5), (1.5, 1.57 * s, 1.95), "b", f"FrontLower{sd}", rot=pitch(12))
        d.box(f"sp{sd}", (1.3, 0.3, 1.05), (1.2, 1.2 * s, 6.6), "b", rot=mmul(roll(-24 * s), pitch(12)))
    ferse(d)
    # Knochenflügel mit Feuerhaut
    Sh, E, W = (1.0, 0.95, 7.2), (-0.2, 2.7, 9.0), (0.9, 4.7, 11.0)
    F = [(-1.6, 8.6, 13.2), (-4.0, 9.2, 10.4), (-5.2, 7.6, 7.6), (-4.8, 4.9, 5.9)]
    Ro = (-1.9, 0.75, 6.1)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(vadd(Sh, (0.1, -0.35, -0.3))), M(E), 0.52, 0.52, "b", jw, extend=0.2)
        d.beam(f"wb{sd}", M(E), M(W), 0.42, 0.42, "b", jw, extend=0.25)
        d.box(f"wk{sd}", (0.66,) * 3, M(W), "bd", jt, rot=rot(roll(45), pitch(35)))
        d.spike(f"wc{sd}", 0.36, 1.2, M(W), M((0.75, 0.2, 0.9)), "gdd", jt)
        for i, t in enumerate(F):
            d.beam(f"wf{sd}{i}", M(W), M(t), 0.26, 0.28, "b", jt, extend=0.1)
        for i in range(3):
            a, b = vlerp(W, F[i], 0.8), vlerp(W, F[i + 1], 0.8)
            m = vlerp(a, b, 0.5)
            tri(d, f"wm{sd}{i}", M(W), M(a), M(b), 0.1, "gl", jt)
            o = vsub(m, W)
            tri(d, f"wn{sd}{i}", M(vlerp(W, vlerp(a, b, 0.14), 0.42)), M(vlerp(W, vlerp(a, b, 0.86), 0.42)), M(vadd(W, vmul(o, 1.12))), 0.17, "am", jt)
            for q, (t0, t1, tt) in enumerate(((0.02, 0.52, 0.16), (0.48, 0.98, 0.66))):       # Flammenzungen am Rand
                p0, p1 = vlerp(a, b, t0), vlerp(a, b, t1)
                tri(d, f"wt{sd}{i}{q}", M(p0), M(p1), M(vadd(W, vmul(vsub(vlerp(a, b, tt), W), 1.34 - 0.08 * q))), 0.1, "gl", jt)
        tri(d, f"wq{sd}", M(W), M(vlerp(W, F[3], 0.86)), M(E), 0.1, "gl", jw)
        tri(d, f"wr{sd}", M(E), M(vlerp(W, F[3], 0.86)), M(Ro), 0.1, "gl", jw)
        tri(d, f"ws{sd}", M(E), M(Ro), M(Sh), 0.1, "gl", jw)
    # Schwanzsense
    e = Q[0][:3]
    d.joint("Scythe", S[0]["j"], e)
    d.beam("zg", vadd(e, (0.1, 0, -0.3)), vadd(e, (-0.35, 0, 1.3)), 0.56, 0.56, "gdd", "Scythe", extend=0.1)
    d.box("zk", (0.66,) * 3, vadd(e, (-0.35, 0, 1.2)), "am", "Scythe", rot=rot(roll(45), pitch(35)))
    c = vadd(e, (-2.9, 0, -1.75))
    P = [vadd(c, (r * math.cos(math.radians(a)), 0, r * math.sin(math.radians(a)))) for a, r in ((38, 3.3), (58, 3.8), (77, 4.05), (96, 4.15), (115, 4.2), (134, 4.3), (152, 4.4), (170, 4.65), (190, 5.0))]
    sichel(d, "zs", P, [1.1, 1.4, 1.55, 1.5, 1.3, 1.0], lambda p, v: norm(vsub(vadd(c, (0, 0, -0.4)), p)), 0.26, "Scythe", "b", "am")
    return finish(d, neon=("am", "gl"), first=("lto", "lcl", "vto", "vcl", "hlt", "hut"), never=("wa", "wb", "wm", "wq", "wr", "ws", "wf", "wk", "ri", "rs", "co", "cf", "z", "kz", "hk", "sb", "hau", "hsk", "hsn", "hbw", "hjw", "hjb", "lfo", "vfo", "lth", "ltk", "lsh", "lfe", "vth", "vtk", "vsh"), keep=158)

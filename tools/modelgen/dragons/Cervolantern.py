"""Cervolantern – Hybrid Pyrocerion + Lanternis, Legendary. Stolzer Drache, steht ruhig, Hals steil, Kopf erhoben.

Erkennungsmerkmal: weit ausladendes goldenes Geweih mit sechs hängenden Laternen, eine siebte am gebogenen Schwanz. Zwei gefaltete
Papierfächer als halb geschlossene Flügel, Goldschuppen an Brust, Schulter und Hüfte. Aubergine mit warmem Gold.
Gelenke: Neck..Neck3, Lan1..Lan3 L/R (Laternen), Wing/WingTip, Leg*/Front*, Tail1..4, LanTail.
"""
from dragons._bausteine import *

PAL = palette(
    (0.50, 0.20, 0.50),            # g   Aubergine
    light=(1.0, 0.54, 0.20),       # gl  warmes Orange (Papier)
    dark=(0.34, 0.11, 0.36),       # gd  dunkle Aubergine
    darker=(0.19, 0.06, 0.22),     # gdd Nacht
    belly=(1.0, 0.88, 0.58),       # b   Goldpapier hell
    belly_dark=(0.98, 0.70, 0.20), # bd  Gold
    mouth=(0.95, 0.40, 0.42),
    eye=(1.0, 0.86, 0.36),         # am  Kerzenlicht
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


def laterne(d, name, a, L, w, j, parent):
    """Hängende Papierlaterne: Schnur (Länge L) ab a, Deckel, leuchtender Bauch aus zwei Quadern, Boden, Quaste."""
    d.joint(j, parent, a)
    t = vadd(a, (0, 0, -L))
    d.beam(name + "s", vadd(a, (0, 0, 0.1)), vadd(t, (0, 0, -0.2)), 0.1, 0.1, "gdd", j, up=(1, 0, 0))
    d.box(name + "d", (w * 0.8, w * 0.8, w * 0.22), t, "gd", j, lod=LOD_DETAIL)
    for i in range(2):
        d.box(f"{name}b{i}", (w * (1.0 - 0.02 * i), w * (1.0 - 0.02 * i), w * (0.86 + 0.1 * i)), vadd(t, (0, 0, -w * 0.56)), "am", j, rot=yaw(45 * i))
    for i in range(2):
        d.box(f"{name}r{i}", (w * 1.08, w * 1.08, w * (0.16 - 0.02 * i)), vadd(t, (0, 0, -w * 0.56)), "gl", j, rot=yaw(45 * i))
    d.box(name + "u", (w * 0.74, w * 0.74, w * 0.2), vadd(t, (0, 0, -w * 1.1)), "gd", j, lod=LOD_DETAIL)


def build():
    d = Dino("Cervolantern", PAL, "Sauropod", 0.55)
    Q = [(-6.9, 0, 4.9, 0.36, 0.36), (-6.7, 0, 3.5, 0.46, 0.46), (-5.6, 0, 2.6, 0.62, 0.62), (-3.7, 0, 2.9, 0.95, 0.95), (-2.0, 0, 3.7, 1.5, 1.55), (-0.4, 0, 3.95, 1.2, 1.2), (1.2, 0, 4.45, 1.85, 2.05),
         (2.1, 0, 5.7, 1.2, 1.3), (2.2, 0, 7.2, 0.92, 0.98), (2.15, 0, 8.6, 0.84, 0.88), (2.65, 0, 9.5, 0.82, 0.84)]
    S = leib(d, Q, 15, 4, 7, bevel=1.3, tails=4, necks=3, ring=None, fin=None, belly="bd")
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su3"))
    for i, q in enumerate(S):                                    # Halsband-Schuppen
        if q["j"][:4] == "Neck" and i % 2 == 0:
            d.add(f"kr{i}", "box", (0.26, q["w"] * 1.16, q["h"] * 1.12), q["c"], cols(q["x"], q["y"], q["z"]), "bd", q["j"])
    k = dhead(d, (2.7, 0, 9.25), pitch(-6), 1.6, parent=S[-1]["j"], jaw_open=13, skull=(0.95, 0.88, 0.66), snout=(1.05, 0.52, 0.34), bridge=0.7, taper=0.76,
              nose="bump", brow=16, eye=1.2, upper=2, lower=1, fang=1.3, cheek=False, top="gd", lip="bd", under="bd")
    d.remove(lambda p: p.name in ("hroof", "hbrt", "hju"))
    eyes(d, k, 0.88, 1.25, 0.36)
    k.box("st", (0.24, 0.24, 0.12), (0.3, 0, 0.72), "am", r=yaw(45))
    # Geweih mit Laternen
    for sd, s in SIDES:
        G = [k.p((x, y * s, z)) for x, y, z in ((-0.12, 0.28, 0.58), (-0.35, 0.75, 1.4), (-0.3, 1.55, 1.88), (0.0, 2.45, 2.2), (0.2, 3.1, 2.9))]
        for i in range(4):
            w = 0.46 - 0.06 * i
            d.beam(f"ge{sd}{i}", G[i], G[i + 1], w, w, "bd", "Head", up=(1, 0, 0), extend=0.14)
        for i, (a, b, w) in enumerate((((-0.35, 0.75, 1.4), (-0.4, 0.75, 2.4), 0.3), ((-0.3, 1.55, 1.88), (-0.2, 1.75, 2.95), 0.3),
                                       ((-0.33, 1.1, 1.62), (-1.25, 1.36, 1.95), 0.28), ((0.0, 2.45, 2.2), (0.78, 2.9, 2.38), 0.26))):
            a, b = (k.p(mirror(p, s)) for p in (a, b))
            d.beam(f"gz{sd}{i}", a, b, w, w, "bd", "Head", up=(1, 0, 0), extend=0.1)
        for i, (p, L, w) in enumerate((((-1.2, 1.34, 1.93), 0.5, 1.05), ((-0.12, 2.12, 2.08), 0.7, 1.05), ((0.72, 2.88, 2.38), 0.5, 1.05))):
            laterne(d, f"la{sd}{i}", k.p(mirror(p, s)), L, w, f"Lan{i + 1}{sd}", "Head")
        d.spike(f"gs{sd}", 0.28, 0.7, G[4], vsub(G[4], G[3]), "b", "Head")
        k.blade(f"oh{sd}", (-0.2, s * 0.42, 0.34), (-1.0, s * 0.95, 0.22), 0.42, (0.3, 0, 1), 0.13, "gl")
    # Papierfächer: halb geschlossen
    f, nr = polar((0.6, 0.74, 0.16))
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        O = (0.55, 1.0, 5.2)
        W = f(O, 34, 2.7)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(O)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(vadd(O, (0.05, -0.3, -0.35))), M(W), 0.5, 0.5, "g", jw, up=M(nr), extend=0.15)
        A = [58 + 19 * i for i in range(7)]
        R = [f(W, a, 5.3 - 0.16 * i, 0.16 if i % 2 else -0.16) for i, a in enumerate(A)]
        for i in range(6):
            tri(d, f"wm{sd}{i}", M(W), M(R[i]), M(R[i + 1]), 0.12, "gl" if i % 2 == 0 else "b", jt)
            a, b = (vlerp(W, R[q], 0.86) for q in (i, i + 1))
            d.beam(f"wb{sd}{i}", M(a), M(b), 0.5, 0.22 + 0.02 * (i % 2), "g", jt, up=M(nr))          # Zierband
        for i in range(7):
            d.beam(f"wr{sd}{i}", M(W), M(vlerp(W, R[i], 1.05)), 0.2, 0.26, "bd", jt, up=M(nr))
        d.box(f"wk{sd}", (0.7, 0.7, 0.6), M(W), "gd", jt, rot=yaw(45 + 45 * s))
        drake_leg(d, sd, s, (-1.9, 0.74, 3.45), (-1.9, 0.95, 1.95), (-2.0, 1.0, 0.18), 1.08, dark="gd", nail="bd", claw=0.32, toes=2)
        drake_leg(d, sd, s, (1.15, 0.85, 3.9), (1.15, 1.0, 2.1), (1.25, 1.0, 0.17), 1.0, ("FrontUpper", "FrontLower", "FrontFoot"), dark="gd", nail="bd", claw=0.32, pre="v", front=True, toes=2)
        gem(d, f"hs{sd}", (-1.95, 1.34 * s, 3.4), (0, 0, 1), (0, 1, 0), 0.95, 0.2, "bd", f"LegUpper{sd}")
        gem(d, f"hv{sd}", (1.15, 1.42 * s, 4.3), (0, 0, 1), (0, 1, 0), 1.05, 0.2, "bd", f"FrontUpper{sd}")
        d.box(f"vb{sd}", (0.78, 0.78, 0.3), (1.08, 1.0 * s, 1.0), "bd", f"FrontLower{sd}")
    ferse(d)
    # Schwanzlaterne
    e = Q[0][:3]
    T = smooth([e, (-7.2, 0, 5.8), (-8.0, 0, 6.0), (-8.6, 0, 5.6)], 3)
    for i in range(3):
        d.beam(f"tz{i}", T[i], T[i + 1], 0.34, 0.34, "bd", S[0]["j"], up=(0, 1, 0), extend=0.12)
    laterne(d, "lt", T[3], 0.45, 1.5, "LanTail", S[0]["j"])
    return finish(d, never=("ge", "gz", "la", "lt", "w", "tz", "sb", "hau", "hsk", "hsn", "hbw", "lth", "ltk", "lsh", "lfe", "lfo", "vfo", "vth", "vtk", "vsh"), keep=158)

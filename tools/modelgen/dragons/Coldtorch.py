"""Coldtorch – Hybrid Torchback + Frostmite (Feuer + Eis), Rare, Grösse 4. Gepanzerter Vierbeiner mit rundem Rückenschild, Kopf wachsam.

Erkennungsmerkmal: fünf Fackeln mit blauem kaltem Feuer stehen in einer Reihe im nachtblauen Schild. Zwei Käferdeckel sind geöffnet,
darunter kommen Hautflügel hervor; zwei kurze Fackelhörner, der Schwanz endet als brennender Docht.
Gelenke: Neck, Neck2, ShellL/R (Deckel), Wing/WingTip, Leg*/Front*, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.50, 0.82, 1.0),             # g   Eisblau
    light=(0.66, 0.94, 1.0),       # gl  heller Reif (Flughaut)
    dark=(0.14, 0.22, 0.56),       # gd  Nachtblau (Panzer)
    darker=(0.07, 0.10, 0.30),     # gdd
    belly=(0.97, 0.99, 1.0),       # b   Weiss
    belly_dark=(0.05, 0.55, 1.0),  # bd  blaues Feuer
    mouth=(0.95, 0.46, 0.54),
    eye=(0.35, 1.0, 1.0),          # am  Flammenkern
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


def ferse(d):
    """Ferse minimal schmaler: kein Flackern gegen den Lauf."""
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)


def fackel(d, name, p, v, h, w, j, becher=True):
    """Fackel: dunkler Becher mit Reifrand, blaue Flamme mit hellem Kern."""
    v = norm(v)
    if becher:
        d.beam(name + "s", p, vadd(p, vmul(v, h * 0.4)), w * 0.62, w * 0.62, "gdd", j, up=(1, 0, 0))
    q = vadd(p, vmul(v, h * 0.38))
    d.beam(name + "r", q, vadd(q, vmul(v, h * 0.12)), w * 0.9, w * 0.9, "b", j, up=(1, 0, 0))
    q = vadd(q, vmul(v, h * 0.1))
    s = norm(cross(v, (1, 0, 0)))
    blade(d, name + "f", q, vadd(q, vmul(v, h * 0.95)), w * 0.95, s, w * 0.34, "bd", j)
    blade(d, name + "k", q, vadd(q, vmul(v, h * 0.75)), w * 0.7, cross(s, v), w * 0.46, "am", j)


def build():
    d = Dino("Coldtorch", PAL, "Armored", 0.52)
    Q = [(-5.4, 0, 3.0, 0.34, 0.34), (-4.5, 0, 1.9, 0.5, 0.5), (-3.2, 0, 1.9, 0.9, 0.9), (-1.9, 0, 2.3, 1.6, 1.4), (-0.4, 0, 2.4, 1.7, 1.4),
         (1.0, 0, 2.6, 1.6, 1.55), (1.9, 0, 3.6, 1.05, 1.12), (2.1, 0, 4.7, 0.86, 0.94), (2.6, 0, 5.4, 0.8, 0.84)]
    S = leib(d, Q, 9, 3, 5, bevel=9, tails=3, necks=2, ring=None, fin=None)
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su3", "su4", "su5", "hsktop"))
    W = 0.88
    k = dhead(d, (2.65, 0, 5.2), pitch(3), 1.4, parent=S[-1]["j"], jaw_open=14, skull=(0.92, W, 0.62), snout=(0.85, 0.56, 0.34), bridge=0.75, taper=0.78,
              nose="flat", brow=14, eye=1.15, upper=0, lower=0, fang=0, cheek=False, top="gd", lip="b", under="b")
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "hjb"))
    eyes(d, k, W, 1.35, 0.36)
    for sd, s in SIDES:                                          # Fackelhörner
        fackel(d, f"ho{sd}", k.p((-0.12, s * 0.28, 0.35)), k.dir((-0.35, 0.4 * s, 1)), 1.35, 0.46, "Head")
    # runder Rückenschild aus fünf Panzerringen, auf jedem steht eine Fackel
    c = (-0.75, 0, 2.3)
    R = [(c[0] - 2.15 * math.cos(math.radians(a)), c[2] + 1.85 * math.sin(math.radians(a))) for a in (14, 45, 74, 106, 135, 166)]
    for i in range(5):
        (xa, za), (xb, zb) = R[i], R[i + 1]
        m = (0.5 * (xa + xb), 0, 0.5 * (za + zb))
        t = norm((xb - xa, 0, zb - za))
        w = (1.15, 1.55, 1.75, 1.55, 1.15)[i]
        L = math.hypot(xb - xa, zb - za) * 1.12
        up = (-t[2], 0, t[0])
        d.add(f"sc{i}", "box", (L, w * 1.05, 0.4 + 0.05 * (i % 2)), m, cols(t, (0, 1, 0), up), "gd", "Body")
        for sd, s in SIDES:
            n = norm(vadd(vmul(up, 0.75), (0, 0.9 * s, 0)))
            dn = norm(cross(t, n))
            dn = dn if dn[2] < 0 else vmul(dn, -1)
            e = vadd(m, (0, s * w * 0.5, 0.0))
            H = 0.95 + 0.25 * w
            d.add(f"sd{sd}{i}", "box", (L, H, 0.36 + 0.05 * (i % 2)), vadd(e, vmul(dn, H * 0.46)), cols(t, cross(n, t), n), "gd", "Body")
        fackel(d, f"fa{i}", vadd(m, vmul(up, 0.2 - 0.38 * (1.5, 1.8, 2.1, 1.8, 1.5)[i])), (0.6 * up[0], 0, 1), (1.5, 1.8, 2.1, 1.8, 1.5)[i], 1.0, "Body", False)
    # Käferdeckel offen, darunter die Hautflügel
    f, nr = polar((0.86, 0.38, 0.24))
    Sh = (1.45, 0.85, 3.1)
    for sd, s in SIDES:
        j = d.joint(f"Shell{sd}", "Body", mirror(Sh, s))
        nm = mirror(nr, s)
        p = [mirror(f(Sh, 44, r, 0.42), s) for r in (0.0, 1.55, 2.6)]
        plate(d, f"da{sd}", p[0], p[1], 1.3, 0.24, nm, "gd", j)
        blade(d, f"db{sd}", p[1], p[2], 1.3, nm, 0.24, "gd", j)
        plate(d, f"dc{sd}", vlerp(p[0], p[1], 0.05), vlerp(p[1], p[2], 0.45), 0.26, 0.36, nm, "gl", j)
        H = f(Sh, 74, 3.2)
        jw, jt = d.joint(f"Wing{sd}", "Body", mirror(Sh, s)), d.joint(f"WingTip{sd}", f"Wing{sd}", mirror(H, s))
        d.beam(f"wa{sd}", mirror(Sh, s), mirror(H, s), 0.34, 0.34, "g", jw, extend=0.2)
        P = [mirror(f(H, a, r), s) for a, r in ((30, 2.9), (76, 3.2), (122, 2.9))]
        H = mirror(H, s)
        for i, e in enumerate(P):
            d.beam(f"wf{sd}{i}", H, vlerp(H, e, 1.05), 0.22, 0.22, "gd", jt)
        tri(d, f"wm{sd}0", H, P[0], P[1], 0.1, "gl", jt), tri(d, f"wm{sd}1", H, P[1], P[2], 0.12, "gl", jt)
        tri(d, f"wn{sd}", H, P[2], mirror(Sh, s), 0.1, "gl", jw)
    drake_legs4(d, -1.8, 1.15, 0.85, 2.3, w=0.92, wf=0.86, toes=2, claw=0.32, dark="gd", nail="w", foot=1.1)
    ferse(d)
    e = Q[0][:3]                                                  # brennender Docht
    v = norm(vsub(e, Q[1][:3]))
    fackel(d, "zd", vadd(e, vmul(v, -0.15)), v, 1.9, 0.68, S[0]["j"])
    glow(d, (), ("fa0f", "fa1f", "fa2f", "fa3f", "fa4f", "zdf", "hoLf", "hoRf"))
    return finish(d, never=("fa", "ho", "sc", "sd", "da", "db", "w", "hau", "hsk", "hsn", "hbw", "sb", "l", "v"))

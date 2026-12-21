"""Kaleidra – Kristall-Insel, Mythic, Grösse 8. Stolz schreitender Vierbeiner mit Kaleidoskop-Schwingen.

Erkennungsmerkmal: riesige Flügel, deren Haut wie im Kaleidoskop aus gespiegelten Kristallfeldern in Pink, Gelb und Hellblau besteht.
Azurblauer Körper, hoch gewölbter Hals mit gesenktem Kopf, eine Vorderpranke erhoben, der Schwanz endet in einer Kristalllanze.
Gelenke zusätzlich: Wing/WingTip, FrontUpper/FrontLower/FrontFoot, Lance (Schwanzspitze).
"""
from dragons._bausteine import *

PAL = palette(
    (0.13, 0.50, 0.95),            # g   Azurblau
    light=(0.55, 0.82, 1.0),       # gl  Himmelblaues Glas
    dark=(1.0, 0.38, 0.66),        # gd  Mosaik pink
    darker=(0.10, 0.17, 0.52),     # gdd Tiefblau
    belly=(0.93, 0.96, 1.0),       # b   Glas weiss
    belly_dark=(1.0, 0.82, 0.28),  # bd  Mosaik gelb
    mouth=(0.95, 0.36, 0.52),
    eye=(1.0, 0.95, 0.45),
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


def mosaik(d, name, W, a, b, j, th, roles, sag=0.14, f=0.52):
    """Ein Hautfeld zwischen zwei Fingern: innen eine Raute, aussen drei gespiegelte Kristallfelder."""
    a1, b1 = vlerp(W, a, f), vlerp(W, b, f)
    m = vlerp(vlerp(a, b, 0.5), W, sag)
    tri(d, name + "i", W, a1, b1, th, roles[0], j)
    tri(d, name + "l", a1, a, m, th, roles[1], j)
    tri(d, name + "m", a1, b1, m, th, roles[2], j)
    tri(d, name + "r", b1, b, m, th, roles[1], j)


def build():
    d = Dino("Kaleidra", PAL, "Sauropod", 0.64)
    Q = [(-6.5, 0, 2.3, 0.26, 0.26), (-5.4, 0, 1.5, 0.38, 0.38), (-4.0, 0, 1.45, 0.56, 0.56), (-2.7, 0, 2.2, 0.82, 0.86), (-1.5, 0, 2.95, 1.18, 1.25),
         (-0.3, 0, 3.05, 1.02, 1.0), (0.95, 0, 3.35, 1.45, 1.65), (1.7, 0, 4.2, 1.0, 1.15), (1.75, 0, 5.5, 0.72, 0.82), (2.2, 0, 6.6, 0.6, 0.66), (3.0, 0, 6.85, 0.56, 0.58)]
    S = leib(d, Q, 14, 4, 7, tails=3, necks=3, ring=None, fin="gd", fin_h=0.4)
    d.remove(lambda q: q.name in ("su0", "su1", "su2", "su3", "sf13a", "sf13b"))
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.16)), pitch(16), 1.2, parent=S[-1]["j"], jaw_open=14, skull=(0.95, 0.86, 0.64), snout=(0.95, 0.54, 0.34),
              bridge=0.6, taper=0.74, nose="flat", brow=17, eye=1.15, upper=2, lower=2, fang=1.2, top="gdd", lip="gdd", under="b", cheek=False)
    for sd, s in SIDES:                                          # Hörner: hinten hoch, Spitze nach vorne
        k.horn(f"ho{sd}", (-0.15, s * 0.3, 0.58), (-0.75, s * 0.55, 0.6), 1.45, 0.26, 4, 22, (0, 1, 0), "gdd", "bd")
        k.blade(f"oh{sd}", (-0.2, s * 0.38, 0.32), (-0.95, s * 0.95, 0.3), 0.4, (0.4, 0, 1), 0.1, "gd")
    # Kaleidoskop-Schwingen
    W = (-0.25, 2.8, 7.0)
    p, n = ebene(W, (-0.44, 0.9, 0), (0.0, 0, 1))
    tips = [p(1.6, 4.0), p(3.9, 2.7), p(4.9, 0.4), p(4.1, -1.9), p(2.0, -3.1)]
    Sh, E, Ro = (0.65, 0.65, 3.95), (-0.1, 1.6, 5.1), (-1.4, 0.5, 3.3)
    COL = (("gd", "bd", "gl"), ("gl", "g", "gd"), ("gl", "g", "bd"), ("gd", "bd", "gl"))
    for sd, s in SIDES:
        a, b = d.joint(f"Wing{sd}", "Body", mirror(Sh, s)), d.joint(f"WingTip{sd}", f"Wing{sd}", mirror(W, s))
        S_, E_, W_, R_ = (mirror(q, s) for q in (Sh, E, W, Ro))
        T_ = [mirror(t, s) for t in tips]
        d.beam(f"wu{sd}", S_, E_, 0.4, 0.4, "g", a, extend=0.25)
        d.beam(f"wo{sd}", E_, W_, 0.31, 0.31, "g", a, extend=0.25)
        d.box(f"wk{sd}", (0.44, 0.44, 0.44), W_, "gdd", b)
        for i, t in enumerate(T_):
            d.beam(f"wf{sd}{i}", W_, vlerp(W_, t, 1.03), 0.17, 0.17, "gdd", b)
        for i in range(4):
            mosaik(d, f"wm{sd}{i}", W_, T_[i], T_[i + 1], b, 0.07, COL[i])
        m = vlerp(vlerp(T_[4], R_, 0.5), E_, 0.25)
        for nm, x, y, z, r in (("a", W_, T_[4], E_, "gl"), ("b", E_, T_[4], m, "g"), ("c", E_, m, R_, "gdd"), ("d", E_, R_, S_, "gdd")):
            tri(d, f"wn{sd}{nm}", x, y, z, 0.07, r, a)
    # Beine: rechte Vorderpranke erhoben
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.4, 0.55, 2.75), (-1.4, 0.7, 1.5), (-1.5 - 0.2 * s, 0.72, 0.14), 0.86, dark="gdd", nail="b", claw=0.34)
    fr = ("FrontUpper", "FrontLower", "FrontFoot")
    drake_leg(d, "L", 1, (0.95, 0.62, 2.95), (0.95, 0.76, 1.6), (1.05, 0.78, 0.13), 0.76, fr, dark="gdd", nail="b", claw=0.34, pre="v", front=True)
    bein(d, "R", -1, (0.95, 0.62, 2.9), (1.65, 0.82, 2.15), (2.0, 0.78, 1.35), (2.4, 0.78, 1.1), 0.74, fr, "v", dark="gdd", nail="b")
    # Schwanzlanze: lange Kristallklinge mit zwei Seitenschneiden
    e = Q[0][:3]
    v = norm(vsub(e, Q[1][:3]))
    up = cross(v, (0, 1, 0))
    d.joint("Lance", S[0]["j"], e)
    d.box("la", (0.5, 0.5, 0.5), e, "bd", "Lance", rot=rot(rot_x_to_dir(v), roll(45)))
    for i, nr in enumerate(((0, 1, 0), up)):
        gem_e = vadd(e, vmul(v, 0.9))
        blade(d, f"lb{i}", gem_e, vadd(e, vmul(v, 2.6)), 0.62, nr, 0.14, "gd", "Lance")
        blade(d, f"lz{i}", gem_e, e, 0.62, nr, 0.14, "gd", "Lance")
    for i, sg in enumerate((1, -1)):
        blade(d, f"ld{i}", vadd(e, vmul(v, 0.1)), vadd(e, vadd(vmul(v, 0.75), vmul(up, 0.8 * sg))), 0.34, (0, 1, 0), 0.12, "bd", "Lance")
    return finish(d, never=("wf", "wm", "wn", "la", "lb", "lz", "sb", "hho", "vsh", "vfe"))

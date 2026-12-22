"""Ashstalker – Hybrid Pompeior + Shadefang, Epic. Schleicht flach am Boden, Bauch tief, Schulterblätter hoch, Hals gestreckt.

Erkennungsmerkmal: der Hinterleib zerbricht: erst Risse mit Glut, dann stehen nur noch Platten auf einer Glutader, am Ende schweben fünf
Aschesplitter in der Schwanzlinie. Angelegte, zerbröselnde Flügel mit Löchern, lange gerade Hörner flach nach hinten.
Gelenke: Neck, Neck2, Wing/WingTip, Leg*/Front*, Tail1..3, Shard1..5 (schwebende Splitter).
"""
from dragons._bausteine import *

PAL = palette(
    (0.88, 0.80, 0.68),            # g   Aschebeige
    light=(0.98, 0.94, 0.86),      # gl  helle Bruchkante
    dark=(0.42, 0.36, 0.40),       # gd  Asche dunkel (Flughaut)
    darker=(0.19, 0.16, 0.20),     # gdd schwarzer Rücken
    belly=(1.0, 0.38, 0.08),       # b   Glut
    belly_dark=(0.66, 0.57, 0.50), # bd  Aschegrau
    mouth=(1.0, 0.42, 0.24),
    eye=(1.0, 0.62, 0.10),         # am  Glut hell
)


def eyes(d, k, W, e=1.2, z=0.36, pw=0.13):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.075 - 0.045 * e), z), "k")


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


def bein(d, sd, s, H, K, A, F, w, names, pre, fd, main="g", dark="gd", nail="w", nails=2, claw=0.75):
    """Bein aus Punkten: Hüfte, Knie, Ferse, Ballen; fd = Richtung der Zehen."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    up, fd = (0, 0.05, 1), norm(fd)
    m = vlerp(H, K, 0.6)
    d.beam(f"{pre}th{sd}", vadd(H, vmul(norm(vsub(H, K)), w * 0.35)), m, w * 0.95, w * 1.6, main, ju, up=up, extend=w * 0.1)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.4), K, w * 0.76, w * 1.0, main, ju, up=up, extend=w * 0.3)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.56, w * 0.64, main, jl, up=up, extend=w * 0.3)
    d.beam(f"{pre}fe{sd}", A, F, w * 0.5, w * 0.5, dark, jf, up=up, extend=w * 0.26)
    b = vadd(F, vmul(fd, w * 0.6))
    d.beam(f"{pre}fo{sd}", vadd(F, vmul(fd, -w * 0.12)), b, w * 0.9, w * 0.34, dark, jf, up=up)
    for t in range(nails):
        q = -1 + 2 * t / max(1, nails - 1)
        d.spike(f"{pre}cl{sd}{t}", w * 0.3, w * claw, vadd(b, (0, q * w * 0.29, 0)), vadd(fd, (0, q * 0.16, -0.12)), nail, jf)


def quad(d, name, A, B, C, D, th, role, j):
    """Viereck A-B-C-D aus zwei Dreiecken."""
    tri(d, name + "p", A, B, C, th, role, j)
    tri(d, name + "q", A, C, D, th, role, j)


def fit(v, n):
    """Richtung v in die Ebene mit Normale n legen."""
    return norm(vsub(v, vmul(n, dot(v, n))))


def build():
    d = Dino("Ashstalker", PAL, "Sprawler", 0.63)
    Q = [(-6.0, 0, 2.2, 0.85, 0.8), (-4.8, 0, 1.75, 1.0, 0.95), (-3.4, 0, 1.55, 1.2, 1.1), (-2.2, 0, 1.5, 1.4, 1.25), (-0.8, 0, 1.35, 1.1, 1.0), (0.7, 0, 1.5, 1.55, 1.4),
         (1.9, 0, 1.85, 0.95, 1.0), (3.1, 0, 2.3, 0.72, 0.78), (4.3, 0, 2.65, 0.62, 0.66)]
    n = 13
    S = leib(d, Q, n, 3, 6, bevel=1.3, tails=2, necks=2, ring=None, fin=None, belly=None)
    # schwarzer Rücken mit flachen Zacken
    for i, q in enumerate(S):
        if i >= 3:
            d.add(f"bk{i}", "box", (q["L"] + 0.12, q["w"] * 1.05, q["h"] * 0.56), q["at"](0, 0, q["h"] * 0.3), cols(q["x"], q["y"], q["z"]), "gdd", q["j"])
        if i in (4, 10):
            blade(d, f"bz{i}", q["at"](0.1, 0, q["h"] * 0.5), q["at"](-0.55, 0, q["h"] * 0.5 + 0.6), 0.6, q["y"], 0.16, "gdd", q["j"])
    # Hinterleib zerfällt: Platten rücken auseinander, dazwischen die Glutader
    for i in range(5):
        q = S[i]
        p = next(p for p in d.parts if p.name == f"sb{i}")
        g = (0.3, 0.36, 0.42, 0.5, 0.66)[i]
        p.size = (q["L"] * g, q["w"] * 1.12, q["h"] * 1.12)
        p.role = "g" if i % 2 else "bd"
        d.beam(f"ad{i}", q["at"](-q["L"] * 0.55, 0, 0), q["at"](q["L"] * 0.55, 0, 0), q["w"] * 0.4, q["h"] * 0.4, "b", q["j"])
        if i < 2:                                                # Bruchkanten zeigen nach hinten
            for sd, s in SIDES:
                blade(d, f"ae{i}{sd}", q["at"](-q["L"] * g * 0.4, s * q["w"] * 0.5, q["h"] * 0.2), q["at"](-q["L"] * g * 0.4 - 0.62, s * (q["w"] * 0.62 + 0.12), q["h"] * 0.45 + 0.15),
                      q["h"] * 0.6, vadd(vmul(q["y"], s), vmul(q["x"], 0.3)), 0.14, "gl" if i % 2 else "gdd", q["j"])
    # fünf schwebende Splitter in der Schwanzlinie
    T = smooth([(-6.6, 0, 2.55), (-8.0, 0, 3.4), (-9.0, 0, 4.7), (-9.3, 0, 6.2), (-8.7, 0, 7.6)], 5)
    for i in range(5):
        a, b = T[i], T[i + 1]
        x, m = norm(vsub(b, a)), vlerp(a, b, 0.42)
        L, W = 1.6 - 0.12 * i, 1.5 - 0.2 * i
        jn = f"Shard{i + 1}"
        d.joint(jn, "Tail2" if i == 0 else f"Shard{i}", a)
        nr = norm((0.25, (0.9, -0.9)[i % 2], 0.3))
        nr = norm(vsub(nr, vmul(x, dot(nr, x))))
        blade(d, f"sf{i}", vadd(m, vmul(x, -0.02)), vadd(m, vmul(x, L * 0.72)), W, nr, 0.5 - 0.05 * i, "g" if i % 2 == 0 else "gd", jn)
        blade(d, f"sg{i}", vadd(m, vmul(x, 0.02)), vadd(m, vmul(x, -L * 0.42)), W, nr, 0.5 - 0.05 * i, "g" if i % 2 == 0 else "gd", jn)
        plate(d, f"sh{i}", vadd(m, vmul(x, -L * 0.3)), vadd(m, vmul(x, L * 0.5)), 0.2, 0.6 - 0.05 * i, nr, "am", jn)
    k = dhead(d, (4.4, 0, 2.55), pitch(-3), 1.32, parent=S[-1]["j"], jaw_open=17, skull=(1.0, 0.8, 0.56), snout=(1.2, 0.48, 0.3), bridge=0.7, taper=0.7,
              nose="bump", brow=22, eye=1.15, upper=2, lower=1, fang=1.5, cheek=False, top="gdd", lip="bd", under="bd", jaw=(0.95, 0.16))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, 0.8, 1.25, 0.32, 0.1)
    for sd, s in SIDES:                                          # lange gerade Hörner, flach nach hinten
        k.horn(f"ho{sd}", (-0.1, s * 0.3, 0.52), (-1, s * 0.26, 0.2), 2.7, 0.25, 2, 0, (0, 1, 0), "gdd", "gl", 0.6)
    # Beine: Schulterblätter stehen höher als der Rücken
    HL, FL = ("LegUpper", "LegLower", "Foot"), ("FrontUpper", "FrontLower", "FrontFoot")
    bein(d, "L", 1, (0.75, 0.88, 2.95), (0.1, 1.45, 1.55), (1.75, 1.5, 0.78), (2.35, 1.52, 0.2), 0.72, FL, "v", (1, 0, -0.05), dark="gdd", nails=2)
    bein(d, "R", -1, (0.55, 0.88, 2.95), (-0.55, 1.45, 1.6), (0.35, 1.5, 0.6), (0.75, 1.5, 0.18), 0.72, FL, "v", (1, 0, -0.05), dark="gdd", nails=2)
    bein(d, "L", 1, (-2.2, 0.7, 2.35), (-1.35, 1.35, 1.75), (-2.75, 1.4, 0.85), (-2.55, 1.4, 0.2), 0.76, HL, "l", (1, 0, -0.05), dark="gdd", nails=2)
    bein(d, "R", -1, (-2.2, 0.7, 2.35), (-0.9, 1.35, 1.65), (-2.0, 1.4, 0.75), (-1.6, 1.4, 0.2), 0.76, HL, "l", (1, 0, -0.05), dark="gdd", nails=2)
    for sd, s in SIDES:
        x = 0.7 if s > 0 else 0.5
        blade(d, f"sc{sd}", (x + 0.15, 1.22 * s, 2.0), (x - 0.4, 1.12 * s, 4.0), 1.3, (0.1, s, 0.1), 0.42, "gdd", f"FrontUpper{sd}")
        plate(d, f"sd{sd}", (x + 0.12, 1.44 * s, 2.2), (x - 0.12, 1.4 * s, 3.15), 0.14, 0.1, (0.1, s, 0.1), "am", f"FrontUpper{sd}")
    # Flügel: nach hinten angelegt, zerfressene Haut mit Löchern und Glutrand
    nr = norm((0.36, 0.74, 0.5))
    f = lambda v: fit(v, nr)  # noqa: E731
    Sh, W = (-0.15, 0.62, 2.2), (-0.35, 1.5, 3.75)
    dirs = [f((-0.92, 0.1, 0.42)), f((-1, 0.4, -0.02)), f((-0.8, 0.6, -0.5))]
    LN = (5.6, 5.4, 3.6)
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        M = lambda p: mirror(p, s)  # noqa: E731
        nm = M(nr)
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(Sh), M(W), 0.36, 0.36, "gdd", jw, extend=0.25)
        d.box(f"wk{sd}", (0.4,) * 3, M(W), "gdd", jt, rot=rot(roll(45), pitch(35)))
        F = lambda i, t: vadd(W, vmul(dirs[i], LN[i] * t))  # noqa: E731
        for i in range(3):
            d.beam(f"wf{sd}{i}", M(W), M(F(i, 1.0)), 0.18, 0.18, "gdd", jt, up=nm)
        for i in range(2):
            tri(d, f"wm{sd}{i}", M(W), M(F(i, 0.4)), M(F(i + 1, 0.4)), 0.08, "gd", jt)
            if i == 1:
                quad(d, f"wn{sd}{i}", M(F(i, 0.4)), M(F(i, 0.72)), M(F(i + 1, 0.72)), M(F(i + 1, 0.4)), 0.08, "gd", jt)
            else:                                                # Loch: nur ein Rest an beiden Fingern
                tri(d, f"wo{sd}0", M(F(0, 0.4)), M(F(0, 0.72)), M(vlerp(F(0, 0.5), F(1, 0.5), 0.3)), 0.08, "gd", jt)
                tri(d, f"wo{sd}1", M(F(1, 0.4)), M(F(1, 0.72)), M(vlerp(F(0, 0.58), F(1, 0.58), 0.68)), 0.08, "gd", jt)
            tri(d, f"wp{sd}{i}", M(F(i, 0.72)), M(F(i, 0.97)), M(vlerp(F(i, 0.72), F(i + 1, 0.72), 0.8)), 0.08, "gd", jt)
            plate(d, f"wg{sd}{i}", M(F(i, 0.95)), M(vlerp(F(i, 0.72), F(i + 1, 0.72), 0.82)), 0.13, 0.12, nm, "am", jt)
        plate(d, f"wh{sd}", M(vlerp(F(0, 0.4), F(1, 0.4), 0.05)), M(vlerp(F(0, 0.4), F(1, 0.4), 0.95)), 0.13, 0.12, nm, "am", jt)
        tri(d, f"wr{sd}", M(Sh), M(W), M(F(2, 0.4)), 0.08, "gd", jw)
        tri(d, f"wq{sd}", M(Sh), M(F(2, 0.4)), M((-1.7, 0.55, 1.95)), 0.08, "gd", jw)
    return finish(d, neon_names=("ad",), never=("hau", "lfo", "vfo", "lfe", "ltk", "vtk", "sf", "sg", "sh", "wm", "wn", "wo", "wp", "wr", "wq", "wf", "sb", "ad", "sc", "vth", "vsh", "lth", "lsh", "hho"))

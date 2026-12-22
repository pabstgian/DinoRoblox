"""Orbitellar – Hybrid Constellar + Lunapup, Legendary. Fuchs-Drache schwebt im Sitzen, der Schwanz liegt um die Füsse.

Erkennungsmerkmal: breiter schräger Planetenring um den Bauch. Dazu zwei lange Löffelohren-Hörner, schmale hoch gestellte
Flügel mit Punktlinien und eine Planetenkugel am Schwanz. Apricot mit violetten Pfoten.
Gelenke: Neck, Neck2, Wing/WingTip, EarL/R, Leg*/Front*, Tail1..5, Ring (dreht um den Bauch), Planet (Schwanzkugel).
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.72, 0.46),             # g   Apricot
    light=(0.66, 0.46, 0.98),      # gl  helles Violett (Flughaut)
    dark=(0.46, 0.24, 0.78),       # gd  Violett (Pfoten)
    darker=(0.23, 0.11, 0.44),     # gdd Nachtviolett
    belly=(1.0, 0.95, 0.86),       # b   Creme
    belly_dark=(1.0, 0.80, 0.30),  # bd  Ringgold
    mouth=(0.98, 0.46, 0.56),
    eye=(0.45, 1.0, 0.95),         # am  Sternlicht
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


def bein(d, sd, s, H, K, A, F, w, names, pre, fd=(1, 0, 0), main="g", low=None, dark="gd", nail="w", toes=3, claw=0.3, foot=1.0, parent="Body"):
    """Freies Bein: Hüfte, Knie, Ferse, Ballen; fd = Richtung der Zehen, low = Farbe des Laufs."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, parent, H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    up, fd = (0.05, 0, 1), norm(fd)
    m = vlerp(H, K, 0.62)
    d.beam(f"{pre}th{sd}", vadd(H, vmul(norm(vsub(H, K)), w * 0.35)), m, w * 0.98, w * 1.5, main, ju, up=up, extend=w * 0.1)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.38), K, w * 0.84, w * 1.0, main, ju, up=up, extend=w * 0.12)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.72, w * 0.78, low or main, jl, up=up, extend=w * 0.3)
    d.beam(f"{pre}fe{sd}", A, F, w * 0.54, w * 0.5, dark, jf, up=up, extend=w * 0.2)
    b = vadd(F, vmul(fd, w * 0.55 * foot))
    d.beam(f"{pre}fo{sd}", vadd(F, vmul(fd, -w * 0.3)), b, w * 0.86, w * 0.34, dark, jf, up=up)
    o = norm(cross((0, 0, 1), fd)) if abs(fd[2]) < 0.95 else (0, 1, 0)
    for t in range(toes):
        q = -1 + 2 * t / max(1, toes - 1)
        v = norm(vadd(fd, vmul(o, 0.22 * q)))
        a = vadd(b, vadd(vmul(o, 0.29 * q * w), vmul(fd, -0.08 * w)))
        e = vadd(a, vmul(v, w * 0.34))
        d.beam(f"{pre}to{sd}{t}", a, e, w * 0.26, w * 0.26, dark, jf)
        d.spike(f"{pre}cl{sd}{t}", w * claw * 0.95, w * claw * 1.9, e, vadd(v, (0, 0, -0.22)), nail, jf)

def build():
    d = Dino("Orbitellar", PAL, "Sauropod", 1.0)
    Q = [(3.1, 1.55, 0.5, 0.42, 0.42), (2.3, 2.35, 0.46, 0.6, 0.58), (1.0, 2.75, 0.48, 0.78, 0.74), (-0.5, 2.6, 0.52, 0.9, 0.86), (-1.9, 1.85, 0.6, 0.92, 0.9),
         (-2.35, 0.7, 0.85, 1.0, 1.0), (-1.45, 0, 1.55, 1.6, 1.65), (-0.5, 0, 2.6, 1.3, 1.3), (0.4, 0, 3.75, 1.62, 1.8), (0.95, 0, 4.9, 0.96, 1.02), (1.0, 0, 5.9, 0.76, 0.8), (1.5, 0, 6.6, 0.7, 0.72)]
    S = leib(d, Q, 18, 6, 9, 1.05, tails=5, necks=2, ring=None, fin=None)
    d.remove(lambda p: p.name[:2] == "su" and int(p.name[2:]) < 10)
    for i in (1, 3, 5, 7):                                       # violette Schwanzringe
        q = S[i]
        d.add(f"tr{i}", "box", (q["L"] * 0.36, q["w"] * 1.1, q["h"] * 1.08), q["c"], cols(q["x"], q["y"], q["z"]), "gd" if i > 1 else "gl", q["j"])
    k = dhead(d, (1.55, 0, 6.38), pitch(-4), 1.62, parent=S[-1]["j"], jaw_open=11, skull=(0.88, 0.92, 0.66), snout=(1.0, 0.44, 0.28), bridge=0.85, taper=0.62,
              nose=None, brow=12, eye=1.3, upper=2, lower=0, fang=1.2, cheek=False, top="g", lip="b", under="b", jaw=(0.93, 0.16))
    d.remove(lambda p: p.name in ("hju", "hroof", "hsktop"))
    eyes(d, k, 0.92, 1.35, 0.36)
    xe = k.a["xe"]
    k.box("ns", (0.2, 0.24, 0.16), (xe - 0.03, 0, 0.27), "gdd")          # Fuchsnase
    k.box("nb", (0.62, 0.2, 0.05), (xe - 0.4, 0, 0.295), "b")
    gem(d, "hst", k.p((0.36, 0, 0.69)), k.dir((1, 0, 0)), k.dir((0, 0, 1)), 0.52, 0.16, "am", "Head")
    for sd, s in SIDES:
        k.blade(f"wa{sd}", (0.22, s * 0.44, 0.2), (-0.55, s * 0.82, 0.02), 0.42, (0, 1, 0.25 * s), 0.12, "b")          # Fuchsbacken
        # Löffelohr: Stiel, breiter Löffel, violette Mulde
        j = d.joint(f"Ear{sd}", "Head", k.p((-0.1, s * 0.28, 0.6)))
        a, v = k.p((-0.08, s * 0.26, 0.55)), k.dir((-0.62, s * 0.36, 1))
        v = norm(v)
        n = norm(vsub((1, 0.5 * s, 0.2), vmul(v, dot((1, 0.5 * s, 0.2), v))))
        P = [vadd(a, vmul(v, t)) for t in (0, 0.95, 2.5, 3.2)]
        plate(d, f"oa{sd}", P[0], P[1], 0.42, 0.3, n, "g", j)
        plate(d, f"ob{sd}", vlerp(P[1], P[0], 0.1), P[2], 0.86, 0.26, n, "g", j)
        blade(d, f"oc{sd}", P[2], P[3], 0.86, n, 0.29, "gd", j)
        plate(d, f"od{sd}", vlerp(P[1], P[2], 0.02), vlerp(P[2], P[1], 0.04), 0.5, 0.37, n, "gl", j)
        gem(d, f"oe{sd}", vlerp(P[1], P[2], 0.02), v, n, 0.86, 0.23, "g", j)
    # Flügel: schmal und hoch, Punktlinie aus Sternen
    f, nr = polar((0.68, 0.62, 0.16))
    O = (0.1, 0.72, 4.45)
    V = [f(O, a, r) for a, r in ((0, 0), (52, 2.0), (33, 4.1), (22, 6.2))]
    T = [f(O, a, r) for a, r in ((140, 0.9), (88, 2.5), (58, 3.6), (38, 4.6))]
    for sd, s in SIDES:
        v, t, n = [mirror(p, s) for p in V], [mirror(p, s) for p in T], mirror(nr, s)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", v[0]), d.joint(jt, jw, v[1])
        for i in range(3):
            w, j = (0.5, 0.4, 0.3)[i], jw if i == 0 else jt
            d.beam(f"wb{sd}{i}", v[i], v[i + 1], w, w, "g", j, up=n, extend=w * 0.4)
            tri(d, f"wm{sd}{i}", v[i], v[i + 1], t[i + 1], 0.09, "gl", j)
            tri(d, f"wn{sd}{i}", v[i], t[i + 1], t[i], 0.09, "gl" if i else "gd", j)
        M = [vlerp(v[0], t[1], 0.42), vlerp(v[1], t[1], 0.56), vlerp(v[2], t[2], 0.45), vlerp(v[2], t[3], 0.62), v[3]]
        for i in range(4):
            d.beam(f"wl{sd}{i}", M[i], M[i + 1], 0.1, 0.17, "am", jw if i == 0 else jt, up=n)
        for i, p in enumerate(M):
            gem(d, f"ws{sd}{i}", p, (0, 0, 1), n, (0.5, 0.62, 0.62, 0.5, 0.56)[i], 0.26, "b" if i < 4 else "am", jw if i == 0 else jt)
        # Sitzbeine: Schenkel liegt an, Hinterpfote vorne; Vorderbeine gerade
        bein(d, sd, s, (-1.25, 0.8, 1.75), (0.05, 1.22, 1.75), (-0.75, 1.25, 0.6), (0.2, 1.25, 0.22), 1.05, ("LegUpper", "LegLower", "Foot"), "l", nail="b")
        bein(d, sd, s, (0.75, 0.68, 3.35), (0.75, 0.8, 2.0), (1.25, 0.7, 0.6), (1.4, 0.7, 0.2), 0.8, ("FrontUpper", "FrontLower", "FrontFoot"), "v", nail="b")
    # Brustfell in drei Spitzen
    for i, (y, z, L) in enumerate(((0.42, 4.75, 1.35), (-0.42, 4.75, 1.35), (0, 4.7, 1.95))):
        blade(d, f"bf{i}", (1.38 + 0.1 * (i == 2), y, z + 0.1), (1.62 + 0.08 * (i == 2), y * 0.9, z - L), 0.95, (1, 0, 0.2), 0.2 + 0.03 * i, "b")
    # Planetenring
    c, rn = (-0.15, 0, 2.55), norm((0.3, -0.34, 1))
    j = d.joint("Ring", "Body", c)
    a1 = norm(vsub((1, 0, 0), vmul(rn, rn[0])))
    a2 = cross(rn, a1)
    N = 16
    pt = lambda i, r: vadd(c, vadd(vmul(a1, r * math.cos(2 * math.pi * i / N)), vmul(a2, r * math.sin(2 * math.pi * i / N))))  # noqa: E731
    for i in range(N):
        for nm, r, w, th, role in (("a", 3.05, 0.62, 0.16, "bd"), ("b", 2.58, 0.3, 0.12, "gl" if i % 2 else "am")):
            p, q = pt(i, r), pt(i + 1, r)
            e = vmul(norm(vsub(q, p)), w * 0.18)
            plate(d, f"rg{nm}{i}", vsub(p, e), vadd(q, e), w, th + 0.015 * (i % 2), rn, role, j)
    # Planetenkugel am Schwanz
    e = vadd(Q[0][:3], (0.4, -0.45, 0.24))
    j = d.joint("Planet", S[0]["j"], Q[0][:3])
    ball(d, "pk", e, 0.72, "gl", j)
    for i in range(3):                                           # flacher Goldring um den Planeten
        d.box(f"pb{i}", (2.1, 1.21, 0.16 - 0.02 * i), e, "bd", j, rot=rot(roll(-20), pitch(14), yaw(60 * i)))
    return finish(d, never=("wb", "wm", "wn", "rg", "pk", "pb", "hau", "hsk", "o", "sb", "lth", "ltk", "lsh", "lfe", "lfo", "vth", "vtk", "vsh", "vfe", "vfo"))

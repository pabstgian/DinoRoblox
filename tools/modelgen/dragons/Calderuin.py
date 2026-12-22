"""Calderuin – Hybrid Verdrakon + Calderon (Tempel + Feuer), Legendary, Grösse 7. Schwerer, breiter Vierbeiner, Hals nach vorne gereckt.

Erkennungsmerkmal: auf dem flachen Rücken steht ein runder Säulentempel um einen Lavasee, der über die Flanken überläuft. Breite runde
Flügel mit vier Fingern in dunklem Ziegelrot, Hornkranz aus sechs Säulenstücken, der Schwanz endet in einem Säulenkapitell.
Gelenke: Temple, Neck, Neck2, Leg*/Front*, Wing/WingTip, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.53, 0.65, 0.24),            # g   Olivgrün
    light=(0.76, 0.84, 0.42),      # gl  helles Moos
    dark=(0.93, 0.42, 0.22),       # gd  Terrakotta
    darker=(0.64, 0.20, 0.14),     # gdd dunkles Ziegelrot (Flughaut)
    belly=(1.0, 0.91, 0.70),       # b   Sandstein
    belly_dark=(0.80, 0.62, 0.38), # bd  Sandstein Schatten
    mouth=(0.93, 0.40, 0.34),
    eye=(1.0, 0.70, 0.12),         # am  Lava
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


def okta(d, name, c, w, h, role, j, up=(0, 0, 1), th=0.03, spin=0.0):
    """Achteck-Trommel aus 2 gekreuzten Quadern; th = Höhenunterschied (gegen Flackern)."""
    R0 = rot_to_dir(up)
    for i in range(2):
        d.add(f"{name}{i}", "box", (w * 0.924, w * 0.924, h - th * i), c, mmul(R0, yaw(spin + 45 * i)), role, j)


def schwinge(d, pre, s, sd, S, E, W, rim, root, w, th, rb, rf, rm, tipl=0.0, lift=0.02):
    """Flughaut mit Arm S-E-W, Fingern W-rim und Haut bis root (Punkte links). rm = Farben der Felder, tipl = Fingerüberstand."""
    S, E, W, root = (mirror(p, s) for p in (S, E, W, root))
    P = [mirror(p, s) for p in rim]
    jw, jt = d.joint(f"Wing{sd}", "Body", S), d.joint(f"WingTip{sd}", f"Wing{sd}", W)
    d.beam(f"{pre}a{sd}", S, E, w * 1.3, w * 1.3, rb, jw, extend=w)
    d.beam(f"{pre}b{sd}", E, W, w, w, rb, jw, extend=w)
    d.box(f"{pre}k{sd}", (w * 1.35,) * 3, W, rf, jt)
    for i, p in enumerate(P):
        d.beam(f"{pre}f{sd}{i}", W, vlerp(W, p, 1.0 + tipl), w * 0.55, w * 0.55, rf, jt)
    for i in range(len(P) - 1):
        tri(d, f"{pre}m{sd}{i}", W, P[i], P[i + 1], th + lift * (i % 2), rm[i % len(rm)], jt)
    tri(d, f"{pre}n{sd}", W, P[-1], E, th, rm[0], jw)
    tri(d, f"{pre}o{sd}", E, P[-1], root, th + lift, rm[-1], jw)
    tri(d, f"{pre}p{sd}", E, root, S, th, rm[0], jw)
    return S, E, W, P, jw, jt


def ferse(d):
    """Ferse minimal schmaler: kein Flackern gegen den Lauf."""
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)


def build():
    d = Dino("Calderuin", PAL, "Armored", 0.58)
    Q = [(-7.8, 0, 2.6, 0.6, 0.6), (-6.4, 0, 1.6, 0.95, 0.95), (-4.7, 0, 2.2, 1.5, 1.45), (-3.0, 0, 3.0, 2.3, 1.9), (-0.9, 0, 3.3, 2.5, 1.95),
         (1.3, 0, 3.4, 2.6, 2.2), (2.7, 0, 3.95, 1.65, 1.7), (3.9, 0, 4.6, 1.3, 1.35), (4.9, 0, 5.1, 1.12, 1.18)]
    S = leib(d, Q, 11, 3, 5, tails=4, necks=2, ring=None, fin="gd", fin_h=0.4)
    d.remove(lambda p: p.name in ("su0", "su1") or p.name[:3] in ("sf4", "sf5", "sf6"))
    W = 0.98
    k = dhead(d, (4.95, 0, 4.85), pitch(-4), 1.75, parent=S[-1]["j"], jaw_open=15, skull=(0.95, W, 0.66), snout=(0.98, 0.66, 0.38), bridge=0.72, taper=0.84,
              nose="bump", brow=17, eye=1.15, upper=2, lower=1, fang=1.2, cheek=False, top="gd", lip="b", under="b", jaw=(0.98, 0.24))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, W, 1.2, 0.37)
    for i, a in enumerate((12, 43, 74, 106, 137, 168)):          # Hornkranz: sechs kurze Säulenstücke rund um den Hinterkopf
        q = math.radians(a)
        b = k.p((-0.2, 0.4 * math.cos(q), 0.32 + 0.3 * math.sin(q)))
        v = norm(k.dir((-0.62, 0.95 * math.cos(q), 0.9 * math.sin(q))))
        L = (0.95, 1.15, 1.35, 1.35, 1.15, 0.95)[i]
        d.beam(f"ho{i}", b, vadd(b, vmul(v, L)), 0.4, 0.4, "b", "Head")
        d.beam(f"hq{i}", vadd(b, vmul(v, L)), vadd(b, vmul(v, L + 0.22)), 0.62, 0.62, "gd", "Head")
    # Rundtempel mit Lavasee
    T = (-2.2, 0, 4.15)
    d.joint("Temple", "Body", T)
    okta(d, "ta", vadd(T, (0, 0, 0.1)), 4.1, 0.5, "bd", "Temple", spin=22.5)
    okta(d, "tb", vadd(T, (0, 0, 0.35)), 3.7, 0.4, "b", "Temple", spin=22.5)
    okta(d, "tl", vadd(T, (0, 0, 0.75)), 2.45, 0.6, "am", "Temple", spin=22.5)
    pt = lambda a, r, z: vadd(T, (r * math.cos(math.radians(a)), r * math.sin(math.radians(a)), z))  # noqa: E731
    for i in range(6):
        a = 30 + 60 * i
        d.beam(f"ts{i}", pt(a, 1.5, 0.5), pt(a, 1.5, 2.95), 0.46, 0.46, "b", "Temple", up=(1, 0, 0))
        d.box(f"tk{i}", (0.7, 0.7, 0.26), pt(a, 1.5, 3.0), "bd", "Temple", rot=yaw(a))
        plate(d, f"te{i}", pt(a - 2, 1.5, 3.3), pt(a + 62, 1.5, 3.3), 0.62, 0.34 + 0.02 * (i % 2), (0, 0, 1), "b", "Temple")
        plate(d, f"td{i}", pt(a - 3, 1.53, 3.6), pt(a + 63, 1.53, 3.6), 0.85, 0.22 + 0.02 * (i % 2), (0, 0, 1), "gd", "Temple")
    for sd, s in SIDES:                                          # Lava läuft über beide Flanken und hinten hinunter
        for i, (x, w, z1) in enumerate(((-1.55, 0.95, 2.4), (-2.85, 0.6, 2.7))):
            y0 = 1.75 - 0.12 * i
            d.beam(f"lv{sd}{i}", (x, s * 0.8, 4.82), (x, s * (y0 + 0.2), 4.8), w, 0.2, "am", "Temple", up=(0, 0, 1))
            d.beam(f"lw{sd}{i}", (x, s * (y0 + 0.26), 4.9), (x, s * (y0 - 0.2), z1), w * 0.96, 0.24, "am", "Temple", up=(0, s, 0))
    # Runde Flügel
    f, nr = polar((0.84, 0.46, 0.22))
    Sh, E, H = (1.5, 1.2, 4.2), (0.9, 3.0, 5.6), (1.3, 4.9, 6.2)
    A = (2, 24, 46, 68, 90, 112, 134)
    rim = [f(H, a, 3.5 if i % 2 == 0 else 3.55) for i, a in enumerate(A)]
    for sd, s in SIDES:
        S_, E_, H_, P, jw, jt = schwinge(d, "w", s, sd, Sh, E, H, rim, (-0.6, 1.2, 4.0), 0.44, 0.1, "g", "gd", ("gdd", "gdd"), tipl=0.05)
        d.remove(lambda p: p.name in (f"wf{sd}1", f"wf{sd}3", f"wf{sd}5"))
        for i in range(6):                                       # heller Saum am runden Rand
            d.beam(f"wr{sd}{i}", P[i], P[i + 1], 0.2, 0.26, "gd", jt, up=mirror(nr, s), extend=0.1)
    # Säulenschwere Beine
    drake_legs4(d, -2.7, 1.4, 1.15, 3.1, w=1.3, wf=1.22, toes=3, claw=0.26, dark="gd", nail="b", foot=1.1)
    ferse(d)
    for sd, s in SIDES:
        gem(d, f"sg{sd}", (1.45, 1.86 * s, 3.4), (0, 0, 1), (0, s, 0.1), 0.95, 0.22, "b", f"FrontUpper{sd}")
    # Säulenkapitell am Schwanz
    e = Q[0][:3]
    v = norm(vsub(e, Q[1][:3]))
    j = S[0]["j"]
    q = lambda t: vadd(e, vmul(v, t))  # noqa: E731
    okta(d, "zt", q(0.45), 0.85, 1.0, "b", j, v)
    d.beam("zk", q(0.95), q(1.2), 1.2, 1.2, "bd", j)
    d.beam("zp", q(1.2), q(1.5), 1.65, 1.65, "b", j)
    d.beam("zq", q(1.5), q(1.62), 1.2, 1.2, "am", j)
    for i in (3, 5, 7, 9):
        next(p for p in d.parts if p.name == f"su{i}").role = "gl"
    for sd, s in SIDES:                                          # Voluten
        d.add(f"zv{sd}", "box", (0.5, 0.5, 0.5), vadd(q(1.05), (0, 0.72 * s, 0)), mmul(rot_x_to_dir(v), pitch(45)), "gd", j)
    return finish(d, never=("ts", "te", "tl", "tb", "ho", "w", "hau", "hsk", "hsn", "hbw", "sb", "lth", "ltk", "lsh", "lfe", "vth", "vtk", "vsh", "zt", "zp", "zk", "tk", "lv", "lw"))

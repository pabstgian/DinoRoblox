"""Obeliskor – Hybrid Monolithar + Gorgolith, Legendary. Steindrache, schräg aufgebäumt auf den Hinterbeinen, Pranken erhoben.

Erkennungsmerkmal: zwei hohe Obelisken mit türkisen Zeichen wachsen aus den Schultern. Vier schmale Flügel aus Steinplatten, zwei
gerade Obelisken-Hörner, Runenkerne in den Handgelenken, ein schwerer Steinwürfel mit Rune am Schwanz.
Gelenke: Neck, Neck2, ArmUpper/ArmLower/Hand, Leg*, Wing/WingTip (oben), Wing2/WingTip2 (unten), Tail1..3, Cube.
"""
from dragons._bausteine import *

PAL = palette(
    (0.98, 0.60, 0.54),            # g   Rosa Sandstein
    light=(1.0, 0.84, 0.76),       # gl  heller Sandstein
    dark=(0.70, 0.34, 0.38),       # gd  Sandstein dunkel
    darker=(0.42, 0.22, 0.28),     # gdd Fugen
    belly=(1.0, 0.92, 0.80),       # b   Kalkstein
    belly_dark=(0.95, 0.74, 0.34), # bd  Goldocker
    mouth=(0.88, 0.32, 0.36),
    teeth=(1.0, 0.97, 0.90),
    eye=(0.12, 1.0, 0.90),         # am  türkise Zeichen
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
    for i, q in enumerate(S):
        if q["w"] > bevel:
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), "g", q["j"])
    return S


def eyes(d, k, W, e=1.2, z=0.36, pw=0.13):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def fit(v, n):
    return norm(vsub(v, vmul(n, dot(v, n))))


def pyra(d, name, base, R0, w, h, role, j):
    """Echte vierseitige Pyramide aus 4 Eck-Keilen auf einer Säule mit Drehung R0."""
    v = (R0[0][2], R0[1][2], R0[2][2])
    for i in range(4):
        d.add(f"{name}{i}", "pyramid", (w / 2, w / 2, h), vadd(base, vmul(v, h / 2)), mmul(R0, yaw(90 * i)), role, j)


def zeichen(d, name, c, a, b, n, kind, sc, j, w=0.13):
    """Leuchtzeichen in der Ebene (a = längs, b = quer, n = nach aussen)."""
    L = {"Y": ((-0.55, 0.0, 0.55, 0.0), (0.18, -0.33, 0.18, 0.33), (-0.25, -0.2, -0.25, 0.2)),
         "V": ((-0.5, 0.3, -0.12, -0.28), (-0.12, -0.28, 0.2, 0.28), (0.2, 0.28, 0.55, -0.3)),
         "H": ((-0.45, 0.22, 0.45, 0.22), (-0.45, -0.22, 0.1, -0.22), (0, 0.22, 0, -0.22)),
         "O": ((-0.45, 0, 0, 0.42), (0, 0.42, 0.45, 0), (0.45, 0, 0, -0.42), (0, -0.42, -0.45, 0))}[kind]
    for i, (x0, y0, x1, y1) in enumerate(L):
        p = lambda x, y: vadd(c, vadd(vmul(a, x * sc), vmul(b, y * sc)))  # noqa: E731
        d.beam(f"{name}{i}", p(x0, y0), p(x1, y1), w, w, "am", j, up=n, extend=w * 0.4)


def build():
    d = Dino("Obeliskor", PAL, "BigTheropod", 0.81)
    Q = [(-6.0, 0, 1.6, 0.62, 0.62), (-4.9, 0, 1.0, 0.82, 0.82), (-3.6, 0, 1.45, 1.1, 1.1), (-2.4, 0, 2.6, 1.5, 1.55), (-1.4, 0, 3.7, 1.75, 1.85), (-0.5, 0, 4.9, 1.6, 1.6),
         (0.55, 0, 6.3, 2.2, 2.15), (1.4, 0, 7.6, 1.35, 1.4), (1.65, 0, 8.8, 1.1, 1.15), (2.2, 0, 9.7, 1.0, 1.05)]
    S = leib(d, Q, 13, 4, 7, bevel=1.5, tails=3, necks=2, ring=None, fin="gd", fin_h=0.4, fin_every=1, belly="b")
    d.remove(lambda p: p.name[:2] == "sf" and int(p.name[2:-1]) in (0, 7, 8, 9) or p.name in ("su0", "su1", "su2"))
    k = dhead(d, (2.15, 0, 9.5), pitch(6), 1.55, parent=S[-1]["j"], jaw_open=24, skull=(0.95, 0.94, 0.68), snout=(0.98, 0.6, 0.4), bridge=0.66, taper=0.82, nose="bump",
              brow=20, eye=1.15, upper=3, lower=2, fang=1.3, cheek=False, top="gd", lip="gd", under="b")
    d.remove(lambda p: p.name in ("hroof", "hju", "hbrt"))
    eyes(d, k, 0.94, 1.25, 0.36)
    # zwei gerade Obelisken-Hörner
    for sd, s in SIDES:
        a = k.p((-0.18, s * 0.3, 0.62))
        v = k.dir((-0.75, 0.3 * s, 0.85))
        R0 = rot_to_dir(v)
        d.add(f"ho{sd}", "box", (0.46, 0.46, 1.35), vadd(a, vmul(v, 0.6)), R0, "gl", "Head")
        d.add(f"hp{sd}", "box", (0.56, 0.56, 0.2), vadd(a, vmul(v, 0.35)), R0, "bd", "Head")
        pyra(d, f"hq{sd}", vadd(a, vmul(v, 1.2)), R0, 0.46, 0.55, "bd", "Head")
    gem(d, "st", k.p((0.12, 0, 0.72)), k.dir((1, 0, 0)), k.dir((0, 0, 1)), 0.62, 0.2, "am", "Head")
    # hohe Obelisken aus den Schultern
    for sd, s in SIDES:
        a = (-0.2, 1.2 * s, 6.6)
        v = norm((-0.34, 0.2 * s, 1))
        x = fit((0.5, 0.85 * s, 0), v)                          # eine Fläche zeigt schräg nach vorne aussen
        y = cross(v, x)
        R0 = cols(x, y, v)
        P = lambda t: vadd(a, vmul(v, t))  # noqa: E731
        d.add(f"ob{sd}", "box", (1.32, 1.32, 0.55), P(0.3), R0, "gd")
        d.add(f"oc{sd}", "box", (1.04, 1.04, 2.5), P(1.7), R0, "g")
        d.add(f"od{sd}", "box", (0.9, 0.9, 1.95), P(3.85), R0, "gl")
        d.add(f"oe{sd}", "box", (1.0, 1.0, 0.2), P(2.95), R0, "bd")
        pyra(d, f"of{sd}", P(4.8), R0, 0.9, 1.05, "bd", "Body")
        for m, (t, kd, sc, w) in enumerate(((1.85, "Y", 1.0, 0.53), (3.9, "V", 0.85, 0.46))):
            zeichen(d, f"oz{sd}{m}", vadd(P(t), vmul(x, w)), v, y, x, kd, sc, "Body", 0.15)
            if m == 0:
                zeichen(d, f"oy{sd}{m}", vadd(P(t), vmul(y, -w * s if s > 0 else w)), v, x, y, "H", sc, "Body", 0.15)
    # vier schmale Plattenflügel
    for m, (dv, nn, A, L) in enumerate((((-0.62, 0.74, 0.42), (0.55, 0.3, 0.6), (-0.35, 1.0, 5.75), 7.4), ((-0.62, 0.76, -0.24), (0.6, 0.5, 0.5), (-0.8, 0.95, 5.0), 6.0))):
        dv = norm(dv)
        n = fit(nn, dv)
        t = norm(cross(n, dv))
        tag = "2" if m else ""
        for sd, s in SIDES:
            M = lambda p: mirror(p, s)  # noqa: E731
            G = lambda x, y=0.0, z=0.0: M(vadd(A, vadd(vmul(dv, x), vadd(vmul(t, y), vmul(n, z)))))  # noqa: E731
            jw, jt = f"Wing{tag}{sd}", f"WingTip{tag}{sd}"
            d.joint(jw, "Body", M(A)), d.joint(jt, jw, G(L * 0.42))
            d.beam(f"wa{m}{sd}", G(-0.4), G(1.3), 0.6, 0.56, "gd", jw, up=M(n))
            f = [0.9, L * 0.36, L * 0.63, L * 0.86]
            plate(d, f"wu{m}{sd}", G(1.0, 0, -0.12), G(L * 0.9, 0, -0.02), 1.95, 0.14, M(n), "gdd", jt)
            for i in range(3):
                W = 1.6 - 0.14 * i
                plate(d, f"wp{m}{sd}{i}", G(f[i], 0, 0.08 * i), G(f[i + 1] + 0.3, 0, 0.08 * i), W, 0.26, M(n), ("gl", "g", "gl")[i], jw if i == 0 else jt)
            blade(d, f"wt{m}{sd}", G(f[3] + 0.28, 0, 0.16), G(L, 0, 0.16), 1.3, M(n), 0.26, "bd", jt)
            for i in (0, 1):
                zeichen(d, f"wz{m}{sd}{i}", G((f[i] + f[i + 1]) / 2 + 0.2, 0, 0.08 * i + 0.13), M(dv), M(t), M(n), ("V", "Y") [(i + m) % 2], 1.0, jw if i == 0 else jt)
    # Hinterbeine tragen, Vorderpranken erhoben
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.35, 0.95, 3.7), (-1.0, 1.25, 2.1), (-1.15, 1.35, 0.22), 1.3, dark="gd", nail="b", claw=0.3, toes=3)
        d.box(f"lz{sd}", (0.96, 0.96, 0.3), (-1.55, 1.34 * s, 1.5), "bd", f"LegLower{sd}", rot=pitch(-30))
        A, B, W = ((0.9, 1.15, 5.9), (2.0, 1.75, 5.0), (3.05, 1.7, 5.95)) if s > 0 else ((0.9, 1.15, 5.9), (2.05, 1.7, 5.35), (2.75, 1.7, 6.55))
        A, B, W = (mirror(p, s) for p in (A, B, W))
        ju, jl, jh = f"ArmUpper{sd}", f"ArmLower{sd}", f"Hand{sd}"
        d.joint(ju, "Body", A), d.joint(jl, ju, B), d.joint(jh, jl, W)
        d.beam(f"aa{sd}", vadd(A, (-0.2, 0, 0.1)), B, 0.95, 1.05, "g", ju, extend=0.12)
        d.beam(f"ab{sd}", B, W, 0.8, 0.85, "g", jl, extend=0.2)
        v = norm(vsub(W, B))
        d.beam(f"ac{sd}", vlerp(B, W, 0.62), vlerp(B, W, 0.92), 0.98, 1.02, "am", jl)
        d.beam(f"ad{sd}", W, vadd(W, vmul(v, 0.62)), 1.12, 0.66, "gd", jh, extend=0.08)
        h = vadd(W, vmul(v, 0.62))
        for i in range(3):
            q = i - 1
            blade(d, f"ae{sd}{i}", vadd(h, (0, 0.36 * q, 0)), vadd(h, vadd(vmul(v, 0.45), (0.42, 0.16 * q, -0.1))), 0.34, (0, 1, 0), 0.26, "b", jh)
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)
    # Steinwürfel mit Rune
    e = Q[0][:3]
    c = vadd(e, (-0.75, 0, 0.45))
    d.joint("Cube", S[0]["j"], e)
    R0 = pitch(-22)
    d.box("cu", (1.5, 1.5, 1.5), c, "gl", "Cube", rot=R0)
    d.box("cv", (1.62, 1.62, 0.26), c, "bd", "Cube", rot=R0)
    f = Frame(c, R0)
    for sd, s in SIDES:
        zeichen(d, f"cz{sd}", f.p((0, s * 0.8, 0)), f.dir((0, 0, 1)), f.dir((1, 0, 0)), (0, s, 0), "O", 1.25, "Cube", 0.16)
    # Halskragen
    q = next(q for q in S if q["j"] == "Neck")
    d.add("kg", "box", (0.4, q["w"] * 1.24, q["h"] * 1.2), q["c"], cols(q["x"], q["y"], q["z"]), "bd", "Neck")
    gem(d, "ks", q["at"](0.0, 0, -q["h"] * 0.62), q["x"], vmul(q["z"], -1), 0.95, 0.2, "am", "Neck")
    return finish(d, never=("sb", "rb", "hau", "hsk", "hsn", "hbw", "ob", "oc", "od", "of", "oz", "wp", "wt", "wa", "aa", "ab", "ad", "l", "cu", "ho", "hq"), keep=160)

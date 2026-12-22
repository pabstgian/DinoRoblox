"""Eruptusk – Hybrid Vulkarion + Moltusk, Legendary. Mammut-Drache mit hoher Schulter und steil abfallendem Rücken.

Erkennungsmerkmal: vier riesige geschwungene Stosszähne mit glühenden Spitzen. Schwarze Zotteln an Schulterbuckel, Brust und
Beinen, Ohrlappen, dahinter zwei kleine Hörner, dicke kurze Lederflügel in Dunkelrot, Lavarisse in der Flanke, Lavaquaste am Schwanz.
Gelenke: Neck, Neck2, Hump (Zottelbuckel), EarL/EarR, Wing/WingTip, Leg*/Front*, Tail1..3, Tassel.
"""
from dragons._bausteine import *

PAL = palette(
    (0.66, 0.13, 0.26),            # g   Weinrot
    light=(0.90, 0.24, 0.18),      # gl  Flughaut Glutrot
    dark=(0.44, 0.08, 0.17),       # gd  dunkles Weinrot
    darker=(0.17, 0.13, 0.18),     # gdd schwarze Zotteln
    belly=(1.0, 0.94, 0.80),       # b   Elfenbein
    belly_dark=(0.32, 0.26, 0.33), # bd  Zotteln hell, Flügelknochen
    mouth=(0.95, 0.42, 0.40),
    teeth=(1.0, 0.95, 0.84),
    eye=(1.0, 0.62, 0.10),         # am  Lava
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


def zahn(d, name, P, w0, w1, j, glut=2):
    """Stosszahn entlang P, wird dünner, die letzten glut Stücke glühen, Spitze aus zwei Keilen."""
    n = len(P) - 2
    for i in range(n):
        w = w0 + (w1 - w0) * i / n
        r = "b" if i < n - glut + 1 else "am"
        d.beam(f"{name}{i}", P[i], P[i + 1], w, w, r, j, up=(1, 0, 0.2), extend=w * 0.22)
    v = vsub(P[-1], P[-2])
    blade(d, f"{name}t", vsub(P[-2], vmul(norm(v), 0.05)), P[-1], w1 * 1.0, norm(cross(v, (0, 1, 0))), w1 * 0.9, "am", j)


def build():
    d = Dino("Eruptusk", PAL, "Sauropod", 0.7)
    Q = [(-6.7, 0, 3.6, 0.4, 0.4), (-6.0, 0, 2.5, 0.52, 0.52), (-4.8, 0, 2.3, 0.8, 0.82), (-3.5, 0, 2.75, 1.25, 1.35), (-2.3, 0, 3.15, 1.6, 1.75), (-0.8, 0, 4.0, 1.75, 2.0),
         (0.9, 0, 5.0, 2.35, 2.75), (2.3, 0, 5.7, 1.65, 1.9), (3.2, 0, 6.35, 1.3, 1.4), (3.8, 0, 6.8, 1.15, 1.2)]
    S = leib(d, Q, 13, 4, 7, bevel=1.4, tails=3, necks=2, ring=None, fin="gdd", fin_h=0.4, belly=None)
    d.remove(lambda p: p.name[:2] == "sf" and int(p.name[2:-1]) not in (3, 5))
    k = dhead(d, (3.75, 0, 6.35), pitch(4), 1.7, parent=S[-1]["j"], jaw_open=15, skull=(0.95, 0.98, 0.78), snout=(0.95, 0.64, 0.44), bridge=0.72, taper=0.84, nose="bump",
              brow=16, eye=1.1, upper=1, lower=0, fang=0.8, cheek=False, top="gd", lip="gdd", under="b", jaw=(0.9, 0.24))
    d.remove(lambda p: p.name in ("hroof", "hju", "hbrt", "hsktop") or p.name[:3] == "hut")
    eyes(d, k, 0.98, 1.25, 0.42)
    # vier Stosszähne: oben weit nach vorne geschwungen, unten nach aussen und hoch
    for sd, s in SIDES:
        P = smooth([k.p((0.95, s * 0.3, 0.02)), k.p((1.3, s * 0.72, -0.62)), k.p((2.1, s * 1.05, -0.95)), k.p((2.95, s * 0.98, -0.55)), k.p((3.35, s * 0.62, 0.35))], 7)
        zahn(d, f"za{sd}", P, 0.6, 0.32, "Head", 2)
        d.beam(f"zr{sd}", vlerp(P[0], P[1], 0.45), vlerp(P[0], P[1], 0.95), 0.74, 0.74, "gdd", "Head", up=(1, 0, 0.2))
        P = smooth([k.p((0.35, s * 0.34, -0.12)), k.p((0.45, s * 1.0, -0.62)), k.p((0.85, s * 1.65, -0.78)), k.p((1.4, s * 2.0, -0.35)), k.p((1.65, s * 1.95, 0.45))], 6)
        zahn(d, f"zb{sd}", P, 0.52, 0.28, "Head", 2)
    # Ohrlappen, dahinter kleine Hörner, Stirnlocke
    for sd, s in SIDES:
        e = k.p((-0.08, s * 0.46, 0.62))
        j = f"Ear{sd}"
        d.joint(j, "Head", e)
        A, B, C, D_ = k.p((0.02, s * 0.44, 0.8)), k.p((-0.5, s * 1.3, 0.98)), k.p((-0.62, s * 1.5, -0.1)), k.p((-0.14, s * 0.72, -0.42))
        tri(d, f"ea{sd}", A, B, C, 0.24, "gd", j), tri(d, f"eb{sd}", A, C, D_, 0.21, "gd", j)
        k.horn(f"ho{sd}", (-0.34, s * 0.34, 0.7), (-0.6, 0.45 * s, 0.75), 0.85, 0.26, 2, -16, (0, 1, 0), "bd", "b")
    for i, (y, L) in enumerate(((0, 1.0), (0.3, 0.75), (-0.3, 0.75))):
        k.blade(f"fl{i}", (-0.12, y, 0.84 - 0.03 * (i > 0)), (-0.12 + L, y * 1.2, 0.86 - 0.2 * L), 0.5, (0.2, 0, 1), 0.2, "gdd")
    # Zottelbuckel: Reihen langer Strähnen von der Schulter herab
    C = (0.75, 0, 5.2)
    d.joint("Hump", "Body", C)
    ball(d, "hk", (0.6, 0, 6.05), 1.0, "gdd", "Hump", stretch=(1.7, 1.1, 1.15), rot=pitch(24), simple=True)
    for sd, s in SIDES:
        for i, (x, z, L, r) in enumerate(((-0.75, 5.75, 1.7, "gdd"), (0.1, 6.35, 2.5, "bd"), (0.95, 6.7, 2.9, "gdd"), (1.8, 6.75, 2.5, "bd"))):
            blade(d, f"zo{i}{sd}", (x, s * 0.95, z), (x - 0.35, s * 1.55, z - L), 1.25, (0.12, s, 0.2), 0.3 + 0.04 * (i % 2), r, "Hump")
    for i, (x, z, L) in enumerate(((1.9, 7.2, 1.0), (0.95, 7.45, 1.2), (-0.1, 7.1, 1.2), (-1.0, 6.4, 1.05))):   # Kamm auf dem Buckel
        blade(d, f"zk{i}", (x, 0, z - 0.25), (x - L * 0.75, 0, z + L * 0.62), 1.15, (0, 1, 0), 0.5 + 0.04 * (i % 2), "bd" if i % 2 else "gdd", "Hump")
    for i, (y, L) in enumerate(((0.5, 1.7), (-0.5, 1.7), (0, 2.3))):                 # Brustbart
        blade(d, f"bb{i}", (2.35 + 0.12 * (y == 0), y, 5.1), (2.15 + 0.12 * (y == 0), y * 0.9, 5.0 - L), 0.95, (1, 0, 0.1), 0.34, "bd" if y == 0 else "gdd", "Hump")
    # Lederflügel: dick, breit, kurz
    nr = norm((0.66, 0.6, 0.24))
    f = lambda v: fit(v, nr)  # noqa: E731
    Sh, E, W = (-0.5, 1.0, 6.0), (-1.1, 2.3, 7.2), (-0.6, 3.5, 8.5)
    dirs = [f((-0.3, 0.55, 1.0)), f((-0.9, 0.72, 0.42)), f((-1, 0.8, -0.35)), f((-0.75, 0.7, -1.0))]
    LN = (2.6, 3.5, 3.7, 3.4)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(vadd(Sh, (0.2, -0.4, -0.5))), M(E), 0.78, 0.78, "gdd", jw, extend=0.15)
        d.beam(f"wb{sd}", M(E), M(W), 0.62, 0.62, "gdd", jw, extend=0.2)
        d.spike(f"wc{sd}", 0.42, 1.0, M(vadd(W, (0, 0, 0.15))), M((0.75, 0.25, 0.8)), "b", jt)
        T = [vadd(W, vmul(v, L)) for v, L in zip(dirs, LN)]
        for i, t in enumerate(T):
            d.beam(f"wf{sd}{i}", M(W), M(t), 0.36, 0.36, "gdd", jt, extend=0.1, up=M(nr))
        for i in range(3):
            m = vlerp(vlerp(T[i], T[i + 1], 0.5), W, 0.2)
            tri(d, f"wm{sd}{i}", M(W), M(T[i]), M(m), 0.18, "gl" if i % 2 == 0 else "gd", jt)
            tri(d, f"wn{sd}{i}", M(W), M(m), M(T[i + 1]), 0.21, "gl" if i % 2 == 0 else "gd", jt)
        R0 = (-2.0, 0.75, 4.4)
        tri(d, f"wo{sd}", M(W), M(T[3]), M(E), 0.18, "gd", jw)
        tri(d, f"wp{sd}", M(E), M(T[3]), M(R0), 0.2, "gl", jw)
        tri(d, f"wq{sd}", M(E), M(R0), M(Sh), 0.17, "gd", jw)
    # Säulenbeine mit Zotteln
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-2.3, 0.8, 3.0), (-2.3, 1.0, 1.65), (-2.4, 1.05, 0.19), 1.2, dark="gdd", nail="b", claw=0.32, toes=2)
        drake_leg(d, sd, s, (1.1, 1.15, 4.4), (1.2, 1.35, 2.3), (1.35, 1.4, 0.21), 1.32, ("FrontUpper", "FrontLower", "FrontFoot"), dark="gdd", nail="w", claw=0.32, pre="v", front=True, toes=2, bend=0.6)
        for i, (x, nx) in enumerate(((1.25, 0.0),)):
            blade(d, f"vz{sd}", (1.1, s * 1.78, 2.35), (1.0, s * 1.92, 0.85), 1.05, (0, s, 0.1), 0.3, "gdd", f"FrontLower{sd}")
        blade(d, f"lz{sd}", (-2.35, s * 1.5, 2.6), (-2.75, s * 1.62, 1.1), 1.25, (0, s, 0.1), 0.3, "gdd", f"LegUpper{sd}")
        # Lavarisse in der Flanke
        for i, (a, b) in enumerate((((-1.7, 0.98, 4.1), (-1.15, 1.08, 3.65)), ((-1.15, 1.08, 3.65), (-1.35, 1.05, 3.05)))):
            d.beam(f"lr{sd}{i}", mirror(a, s), mirror(b, s), 0.24, 0.16, "am", "Body", extend=0.08, up=(0, 0, 1))
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)
    # Lavaquaste
    e = Q[0][:3]
    v = norm(vsub(e, Q[1][:3]))
    d.joint("Tassel", S[0]["j"], e)
    d.add("qr", "box", (0.72, 0.72, 0.42), e, rot_to_dir(v), "gdd", "Tassel")
    for i, (g, L, r) in enumerate(((0, 2.0, "am"), (32, 1.5, "gl"), (-32, 1.5, "gl"))):
        w = rotate_about(v, (0, 1, 0), g)
        blade(d, f"qa{i}", vadd(e, vmul(v, 0.1)), vadd(e, vmul(w, L)), 0.95, (0, 1, 0), 0.46 - 0.05 * i, r, "Tassel")
    blade(d, "qb", vadd(e, vmul(v, 0.1)), vadd(e, vmul(v, 1.6)), 1.1, norm(cross(v, (0, 1, 0))), 0.36, "am", "Tassel")
    return finish(d, neon_names=("qa",), never=("sb", "rb", "hau", "hsk", "hsn", "hbw", "za", "zb", "ea", "eb", "wm", "wn", "wo", "wp", "wq", "wa", "wb", "zo", "hk", "lth", "ltk", "lsh", "lfe", "lfo", "vth", "vtk", "vsh", "vfo", "qa"), keep=158)

"""Gryphrost – Hybrid Borealyx + Cranivor, Legendary. Greif-Drache: vorne Kranich mit Vogelkrallen, hinten Löwe auf Pranken.

Erkennungsmerkmal: harter Wechsel von schneeweissem Kranichvorderteil zu zimtbraunem Löwenhinterteil, dazwischen ein Federkragen. Hoher
gebogener Kranichhals mit roter Haube, zwei Federohren, sehr breite Schwingen mit dunkelblauen Handfedern, Löwenquaste aus Eis.
Gelenke: Neck..Neck3, EarL/EarR, Wing/WingTip, Leg*/Front*, Tail1..3, Tassel.
"""
from dragons._bausteine import *

PAL = palette(
    (0.96, 0.98, 1.0),             # g   Schneeweiss
    light=(0.30, 0.56, 0.96),      # gl  Mittelblau
    dark=(0.84, 0.48, 0.24),       # gd  Zimtbraun
    darker=(0.12, 0.20, 0.52),     # gdd Dunkelblau
    belly=(0.66, 0.90, 1.0),       # b   Eis
    belly_dark=(0.96, 0.14, 0.20), # bd  Kranichrot
    mouth=(0.94, 0.42, 0.44),
    teeth=(0.98, 0.99, 1.0),
    eye=(1.0, 0.80, 0.18),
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * (1.16 + 0.03 * (i % 2)), q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), "g", q["j"])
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


def build():
    d = Dino("Gryphrost", PAL, "Sauropod", 0.6)
    Q = [(-6.6, 0, 4.6, 0.36, 0.36), (-6.1, 0, 3.2, 0.44, 0.44), (-4.9, 0, 2.6, 0.62, 0.62), (-3.6, 0, 3.1, 1.0, 1.1), (-2.5, 0, 3.7, 1.7, 1.9), (-0.9, 0, 3.75, 1.4, 1.5),
         (0.8, 0, 4.2, 1.8, 2.15), (2.0, 0, 5.3, 1.25, 1.35), (2.45, 0, 6.8, 0.86, 0.94), (1.95, 0, 8.2, 0.76, 0.82), (2.0, 0, 9.4, 0.72, 0.76), (2.75, 0, 10.0, 0.7, 0.72)]
    S = leib(d, Q, 16, 4, 7, bevel=1.3, tails=3, necks=3, ring=None, fin=None, belly=None)
    x0 = -0.6
    for p in d.parts:                                            # hinten Löwe
        if p.name[:2] in ("sb", "rb") and p.pos[0] < x0:
            p.role = "gd"
    k = dhead(d, (2.7, 0, 9.75), pitch(-4), 1.5, parent=S[-1]["j"], jaw_open=17, skull=(0.95, 0.86, 0.66), snout=(1.2, 0.48, 0.32), bridge=0.8, taper=0.66, nose=None,
              brow=18, eye=1.15, upper=1, lower=0, fang=0, hook=0.3, cheek=False, top="bd", lip="gdd", under="g")
    d.remove(lambda p: p.name in ("hroof", "hju", "hbrt") or p.name[:3] == "hut")
    eyes(d, k, 0.86, 1.25, 0.36)
    for p in d.parts:                                            # dunkler Kranichschnabel vorn
        if p.name == "hsnb":
            p.role = "gdd"
    # rote Haube: Kappe bis zum Hals, Kamm aus fünf Klingen
    k.box("hu", (0.62, 0.94, 0.2), (-0.12, 0, 0.62), "bd")
    k.box("hv", (0.16, 0.9, 0.5), (-0.38, 0, 0.45), "bd")
    for i, (x, z, a, L) in enumerate(((0.3, 0.7, 62, 0.8), (0.1, 0.74, 88, 1.15), (-0.1, 0.74, 114, 1.35), (-0.28, 0.68, 140, 1.4), (-0.4, 0.5, 166, 1.2))):
        v = (math.cos(math.radians(a)), 0, math.sin(math.radians(a)))
        k.blade(f"km{i}", (x, 0, z), (x + v[0] * L, 0, z + v[2] * L), 0.52, (0, 1, 0), 0.24 + 0.03 * (i % 2), "bd")
    # zwei Federohren
    for sd, s in SIDES:
        j = f"Ear{sd}"
        a, b = k.p((-0.08, s * 0.36, 0.6)), k.p((-0.75, s * 0.98, 1.4))
        d.joint(j, "Head", a)
        n = k.dir((0.75, 0.35 * s, 0.4))
        blade(d, f"ea{sd}", a, b, 0.8, n, 0.18, "gdd", j)
        blade(d, f"eb{sd}", vadd(a, vmul(norm(n), 0.05)), vlerp(a, b, 0.78), 0.46, n, 0.2, "b", j)
    # dunkle Kranichkehle, unten spitz auslaufend
    for i, q in enumerate(S):
        if i >= 12:
            d.add(f"hf{i}", "box", (q["L"] * 1.02, q["w"] * (0.66 + 0.03 * (i % 2)), 0.26), q["at"](0, 0, -q["h"] * 0.5), cols(q["x"], q["y"], q["z"]), "gdd", q["j"])
        elif i == 11:
            blade(d, "hf11", q["at"](q["L"] * 0.5, 0, -q["h"] * 0.5), q["at"](-q["L"] * 0.7, 0, -q["h"] * 0.52), q["w"] * 0.66, q["z"], 0.2, "gdd", q["j"])
        elif i in (9, 10):
            blade(d, f"hf{i}", q["at"](q["L"] * 0.5, 0, -q["h"] * 0.5), q["at"](-q["L"] * 0.75, 0, -q["h"] * 0.62), q["w"] * 0.8, q["z"], 0.18, "b", q["j"])
    # Federkragen über der Farbgrenze: weisse Zungen auf Zimt
    for r, (x, n, L, rr) in enumerate(((-0.35, 7, 1.35, 1.0),)):
        c = (x, 0, 3.9)
        for i in range(n):
            a = math.radians(-22 + 224 * i / (n - 1))
            o = (0, math.cos(a), math.sin(a))
            p = vadd(c, (0, o[1] * 0.88 * rr, o[2] * 0.9 * rr))
            blade(d, f"kr{r}{i}", vadd(p, (0.35, 0, 0)), vadd(p, (-L, o[1] * 0.18, o[2] * 0.12)), 0.95, norm(vadd(o, (0.1, 0, 0))), 0.2 + 0.03 * (i % 2), "g" if i % 2 == 0 else "b")
    # sehr breite Schwingen: Ebene nr, Handfedern lang und dunkelblau, Deckfedern hell
    nr = norm((0.66, 0.58, 0.3))
    u = fit((-0.12, 0.35, 1.0), nr)
    w = norm(cross(u, nr))
    w = w if w[0] < 0 else vmul(w, -1)
    f = lambda p, a, L, z=0.0: vadd(vadd(p, vmul(nr, z)), vmul(vadd(vmul(u, math.cos(math.radians(a))), vmul(w, math.sin(math.radians(a)))), L))  # noqa: E731
    Sh = (0.55, 0.85, 5.0)
    E = f(Sh, 48, 2.3)
    W = f(E, 28, 2.5)
    F = [(22, 1.0, 5.4), (38, 1.0, 5.9), (54, 1.0, 5.9), (70, 0.97, 5.5), (86, 0.8, 4.9), (101, 0.55, 4.4), (115, 0.25, 3.9), (128, -0.1, 3.4)]
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(f(Sh, 48, -0.4)), M(E), 0.62, 0.62, "g", jw, extend=0.2)
        d.beam(f"wb{sd}", M(E), M(W), 0.5, 0.5, "g", jw, extend=0.2)
        d.box(f"wk{sd}", (0.62,) * 3, M(W), "bd", jt, rot=rot(roll(45), pitch(35)))
        for i, (a, q, L) in enumerate(F):
            p = vlerp(E, W, q) if q >= 0 else vlerp(E, Sh, -q * 3)
            z = -0.05 * i
            j = jt if i < 4 else jw
            m1, m2, e = f(p, a, L * 0.42, z), f(p, a, L * 0.8, z), f(p, a, L, z)
            plate(d, f"wf{sd}{i}", M(f(p, a, 0.2, z)), M(m1), 1.02, 0.15, M(nr), "g" if i % 2 else "b", j)
            plate(d, f"wg{sd}{i}", M(f(p, a, L * 0.4, z)), M(m2), 0.92, 0.12, M(nr), "gdd" if i % 2 == 0 else "gl", j)
            blade(d, f"wh{sd}{i}", M(m2), M(e), 0.92, M(nr), 0.135, "gdd", j)
        R0 = (-0.7, 0.72, 4.6)
        tri(d, f"wm{sd}", M(E), M(f(E, 128, 2.4, -0.42)), M(R0), 0.12, "b", jw)
        tri(d, f"wn{sd}", M(E), M(R0), M(Sh), 0.14, "g", jw)
    # hinten Löwenpranken
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-2.4, 0.78, 3.6), (-2.4, 0.98, 2.0), (-2.5, 1.02, 0.2), 1.2, main="gd", dark="gd", nail="w", claw=0.26, toes=3)
        # vorne Vogelbein: Federhose, dünner Lauf, vier Krallenzehen
        H, K, A = (mirror(p, s) for p in ((1.15, 0.78, 3.9), (0.95, 1.02, 2.35), (1.35, 1.05, 0.3)))
        ju, jl, jf = f"FrontUpper{sd}", f"FrontLower{sd}", f"FrontFoot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
        d.beam(f"va{sd}", vadd(H, (0, 0, 0.35)), vlerp(H, K, 0.75), 0.98, 1.25, "g", ju, up=(1, 0, 0))
        d.beam(f"vb{sd}", vlerp(H, K, 0.55), K, 0.74, 0.86, "g", ju, up=(1, 0, 0), extend=0.1)
        for i, (dx, n) in enumerate(((0.38, (1, 0, 0.1)), (-0.38, (-1, 0, 0.1)))):
            blade(d, f"vc{sd}{i}", vadd(vlerp(H, K, 0.6), (dx, 0, 0)), vadd(K, (dx * 1.2, 0, -0.65)), 0.85, n, 0.2, "b", ju)
        d.beam(f"vd{sd}", K, A, 0.42, 0.44, "gdd", jl, up=(1, 0, 0), extend=0.08)
        for i in range(4):
            g = (0, 34, -34, 180)[i]
            v = (math.cos(math.radians(g)), math.sin(math.radians(g)), 0)
            L = 0.85 if i < 3 else 0.5
            b = vadd(A, vadd(vmul(v, L), (0, 0, -0.14)))
            d.beam(f"ve{sd}{i}", vadd(A, (0, 0, -0.05)), b, 0.3, 0.32, "gdd", jf, extend=0.08)
            blade(d, f"vf{sd}{i}", vadd(b, (0, 0, 0.02)), vadd(b, vadd(vmul(v, 0.55), (0, 0, -0.14))), 0.28, (-v[1], v[0], 0), 0.22, "bd", jf)
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)
    # Löwenquaste aus Eis
    e = Q[0][:3]
    v = norm(vsub(e, Q[1][:3]))
    d.joint("Tassel", S[0]["j"], e)
    d.add("qr", "box", (0.62, 0.62, 0.36), e, rot_to_dir(v), "gl", "Tassel")
    for i in range(5):
        g = math.radians(72 * i)
        a, b = norm(cross(v, (0, 1, 0))), (0, 1, 0)
        o = vadd(vmul(a, math.cos(g)), vmul(b, math.sin(g)))
        crystal(d, f"qa{i}", vadd(e, vmul(o, 0.1)), norm(vadd(v, vmul(o, 0.55))), 1.45, 0.42, "b", "Tassel", tip_role="g", cut=0.55)
    crystal(d, "qb", e, v, 2.1, 0.5, "b", "Tassel", tip_role="g", cut=0.5)
    return finish(d, neon_names=("eb",), never=("sb", "rb", "hau", "hsk", "hsn", "hbw", "hu", "km", "ea", "wf", "wg", "wh", "wa", "wb", "wm", "lth", "ltk", "lsh", "lfe", "lfo", "va", "vb", "vd", "ve"), keep=158)

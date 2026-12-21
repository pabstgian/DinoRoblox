"""Voltaris – Limited, Secret, Grösse 9. Schwarzer Gewitterdrache, geduckt im Absprung, mit Blitz als Schwanz.

Erkennungsmerkmal: der Schwanz geht in einen riesigen leuchtenden Zickzack-Blitz über. Schlanker schwarzer Körper, Brust tief, Hüfte hoch,
Vorderpranken weit nach vorne; steil hochgerissene gelbe Schwingen mit Sägezahn-Rand, vier stahlblaue Dolchhörner.
Gelenke zusätzlich: FrontUpper/FrontLower/FrontFoot, Wing/WingTip, Neck, Neck2, Tail1..3, Bolt1, Bolt2 (Blitz).
"""
from dragons._bausteine import *

PAL = palette(
    (0.17, 0.18, 0.24),            # g   Gewitterschwarz
    light=(0.44, 0.62, 0.84),      # gl  Stahlblau
    dark=(0.27, 0.39, 0.58),       # gd  dunkler Stahl
    darker=(0.09, 0.09, 0.13),     # gdd Tiefschwarz
    belly=(1.0, 0.80, 0.12),       # b   Flughaut goldgelb
    belly_dark=(1.0, 0.60, 0.05), # bd  Flughaut dunkelgelb
    mouth=(0.92, 0.36, 0.44),
    eye=(1.0, 0.94, 0.25),         # am  Blitzgelb (leuchtet)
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


def blitz(d, name, pts, w, th, role, j, n=(0, 1, 0)):
    """Zickzack aus flachen Streifen, wird zur Spitze dünner. w, j = Liste je Stück."""
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        v = vmul(norm(vsub(b, a)), w[i] * 0.32)
        plate(d, f"{name}{i}", vsub(a, v), vadd(b, v), w[i], th, n, role, j[i] if isinstance(j, list) else j)


def build():
    d = Dino("Voltaris", PAL, "Sauropod", 0.39)
    Q = [(-5.6, 0, 4.5, 0.42, 0.44), (-4.4, 0, 4.1, 0.6, 0.62), (-3.0, 0, 3.75, 0.86, 0.9), (-1.7, 0, 3.35, 1.25, 1.35),
         (-0.3, 0, 2.95, 1.0, 1.0), (1.1, 0, 2.6, 1.4, 1.55), (2.3, 0, 3.0, 0.95, 1.05), (3.2, 0, 3.9, 0.74, 0.82), (4.2, 0, 4.5, 0.66, 0.72)]
    S = leib(d, Q, 11, 3, 6, tails=3, necks=2, ring=None, belly="gl", fin="gl", fin_h=0.65)
    k = dhead(d, vadd(Q[-1][:3], (0.1, 0, -0.25)), pitch(-8), 1.5, parent=S[-1]["j"], jaw_open=24, skull=(0.98, 0.8, 0.56), snout=(1.3, 0.48, 0.3),
              bridge=0.75, taper=0.62, nose="flat", brow=26, eye=1.1, upper=4, lower=3, tooth=0.15, fang=1.4, top="gl", lip="gd", under="gl", cheek=False)
    for sd, s in SIDES:                                          # Dolchhörner
        k.horn(f"ho{sd}", (-0.15, s * 0.28, 0.52), (-1, s * 0.22, 0.42), 2.1, 0.26, 2, -6, (0, 1, 0), "gl", "am", taper=0.6)
        k.horn(f"hu{sd}", (-0.2, s * 0.38, 0.25), (-1, s * 0.5, 0.05), 1.3, 0.2, 1, 0, (0, 1, 0), "gd", "gl", taper=0.8)
    # Schwingen: hochgerissen, Sägezahn-Rand, Finger als Blitze
    Sh, E, W, R = (0.7, 0.65, 3.6), (-0.3, 1.8, 5.1), (0.9, 2.7, 6.5), (-1.6, 0.5, 3.6)
    F = [(0.2, 4.6, 11.6), (-1.2, 7.2, 10.6), (-2.4, 8.8, 8.4), (-3.4, 8.6, 6.0), (-3.8, 6.4, 4.4)]
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        S_, E_, W_, R_ = (mirror(p, s) for p in (Sh, E, W, R))
        T = [mirror(p, s) for p in F]
        d.joint(jw, "Body", S_), d.joint(jt, jw, W_)
        d.beam(f"wu{sd}", S_, E_, 0.5, 0.5, "g", jw, extend=0.3)
        d.beam(f"wv{sd}", E_, W_, 0.4, 0.4, "g", jw, extend=0.3)
        d.box(f"wk{sd}", (0.62,) * 3, W_, "gl", jt, rot=rot(roll(45), pitch(35)))
        d.spike(f"wc{sd}", 0.3, 0.9, W_, (1, 0.1 * s, 0.35), "gl", jt)
        for i, t in enumerate(T):
            n = norm(cross(vsub(T[min(i, 3)], W_), vsub(T[min(i, 3) + 1], W_)))
            u = norm(vsub(t, W_))
            o = vmul(norm(cross(n, u)), 0.24 * s)
            blitz(d, f"wf{sd}{i}", [W_, vadd(vlerp(W_, t, 0.4), o), vsub(vlerp(W_, t, 0.52), o)], [0.26, 0.24], 0.24, "gdd", jt, n)
            blade(d, f"wt{sd}{i}", vsub(vlerp(W_, t, 0.48), o), t, 0.34, n, 0.22, "gdd", jt)
            if i < 4:                                            # Sägezahn: vom Finger zurück auf den nächsten
                m = vlerp(W_, T[i + 1], 0.6)
                e = vlerp(W_, t, 0.93)
                tri(d, f"wm{sd}{i}", W_, e, m, 0.08, "b" if i % 2 == 0 else "bd", jt)
        e = vlerp(W_, T[4], 0.93)
        m = vlerp(vlerp(e, R_, 0.5), E_, 0.35)
        tri(d, f"wx{sd}", W_, e, E_, 0.08, "b", jw)
        tri(d, f"wy{sd}", E_, e, m, 0.08, "bd", jw)
        tri(d, f"wz{sd}", E_, m, R_, 0.08, "bd", jw)
        tri(d, f"wq{sd}", E_, R_, S_, 0.08, "bd", jw)
    # geduckte Beine, sprungbereit
    fr = ("FrontUpper", "FrontLower", "FrontFoot")
    for sd, s in SIDES:
        kw = dict(dark="gd", nail="am", claw=0.36, toes=3)
        drake_leg(d, sd, s, (-1.7, 0.75, 3.2), (-0.9, 1.15, 1.75), (-2.3 - 0.3 * s, 1.25, 0.17), 1.15, bend=1.2, **kw)
        drake_leg(d, sd, s, (1.1, 0.8, 2.5), (1.35, 1.35, 1.5), (2.7 + 0.45 * s, 1.35, 0.16), 0.92, fr, pre="v", front=True, bend=0.9, **kw)
        # Blitzzeichen auf Schenkel und Schulter
        blitz(d, f"li{sd}", [(-2.15, 1.42 * s, 3.5), (-1.35, 1.46 * s, 3.15), (-1.75, 1.46 * s, 2.75), (-0.85, 1.6 * s, 2.2)], [0.24, 0.2, 0.24], 0.16, "am", f"LegUpper{sd}")
        blitz(d, f"lv{sd}", [(0.75, 1.3 * s, 2.75), (1.4, 1.42 * s, 2.55), (1.0, 1.58 * s, 2.2), (1.55, 1.8 * s, 1.8)], [0.2, 0.17, 0.2], 0.22, "am", f"FrontUpper{sd}")
    # Blitzschwanz
    B = [(-5.2, 0, 4.4), (-7.7, 0, 5.7), (-6.6, 0, 6.5), (-9.1, 0, 8.0), (-8.1, 0, 8.7)]
    d.joint("Bolt1", S[0]["j"], B[0]), d.joint("Bolt2", "Bolt1", B[2])
    blitz(d, "bo", B, [1.2, 0.8, 1.0, 0.65], 0.5, "am", ["Bolt1", "Bolt1", "Bolt2", "Bolt2"])
    blade(d, "bs", (-8.0, 0, 8.5), (-11.6, 0, 11.2), 1.15, (0, 1, 0), 0.5, "am", "Bolt2")
    return finish(d, first=("lcl", "vcl", "lto", "vto"), never=("bo", "bs", "wf", "wt", "wm", "hho", "hsn", "sb"))

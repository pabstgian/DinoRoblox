"""Opalash – Hybrid Ashling + Opalisk, Rare. Wyvern, der geduckt klettert und sich auf die Flügel stützt.

Erkennungsmerkmal: grosse Kegelaugen, die in zwei Richtungen schauen (links nach vorne, rechts nach hinten). Armflügel mit Pastellfeldern,
breiter flacher Helmkamm, Schwanz als eng eingerollte Schnecke. Gelenke: Neck, EyeL/EyeR, Wing/WingTip, LegUpper/LegLower/Foot, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.90, 0.90, 0.97),            # g   Perlgrau
    light=(0.55, 0.96, 0.82),      # gl  Pastellmint
    dark=(0.62, 0.60, 0.74),       # gd  Aschgrau
    darker=(0.27, 0.25, 0.38),     # gdd dunkle Asche
    belly=(1.0, 0.93, 0.62),       # b   Pastellgelb
    belly_dark=(1.0, 0.62, 0.78),  # bd  Pastellrosa
    mouth=(0.95, 0.45, 0.55),
    mouth_dark=(0.66, 0.60, 1.0),  # pd  Pastelllila
    eye=(1.0, 0.74, 0.20),         # am  Glutgold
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


def ferse(d):
    """Ferse minimal schmaler: kein Flackern gegen den Lauf."""
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)


def build():
    d = Dino("Opalash", PAL, "Avian", 0.47)
    c, T = (-4.3, 0, 2.75), []
    for i in range(9):                                           # Schnecke, innen beginnend
        a = math.radians(-80 - 50 * (8 - i))
        r = 0.42 + 0.115 * i
        T.append((c[0] + r * math.cos(a), 0, c[2] + r * math.sin(a), 0.3 + 0.035 * i, 0.3 + 0.035 * i))
    Q = T + [(-3.0, 0, 1.45, 0.66, 0.66), (-1.7, 0, 1.95, 0.98, 1.0), (-0.5, 0, 2.1, 0.86, 0.84), (0.8, 0, 2.15, 1.25, 1.2), (1.8, 0, 2.45, 0.84, 0.86), (2.6, 0, 2.95, 0.68, 0.7)]
    S = leib(d, Q, 17, 10, 13, tails=3, necks=1, ring=None, fin=None, belly=None)
    k = dhead(d, (2.65, 0, 2.8), pitch(-2), 1.35, parent=S[-1]["j"], jaw_open=13, skull=(0.92, 0.84, 0.6), snout=(0.95, 0.52, 0.32),
              bridge=0.8, taper=0.72, nose="flat", brow=None, upper=1, lower=0, fang=1.1, top="gd", lip="gd", under="b", cheek=False)
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh") or p.name in ("hroof", "hbrt", "hju"))
    # Kegelaugen
    for sd, s in SIDES:
        at = k.p((0.3, s * 0.36, 0.44))
        j = d.joint(f"Eye{sd}", "Head", at)
        f = Frame(at, mmul(k.f.r, mmul(yaw(28 if s > 0 else -84), pitch(14 if s > 0 else -8))))
        for i, (x, w, r) in enumerate(((0.12, 0.84, "gd"), (0.34, 0.66, "g"), (0.52, 0.48, "bd" if s > 0 else "gl"))):
            d.box(f"ea{sd}{i}", (0.26, w, w), (x, 0, 0), r, j, frame=f)
        d.box(f"eb{sd}", (0.12, 0.36, 0.36), (0.66, 0, 0), "am", j, frame=f)
        d.box(f"ec{sd}", (0.12, 0.17, 0.22), (0.69, 0, 0), "k", j, frame=f)
    # breiter flacher Helmkamm
    k.wedge("hs", (0.95, 0.62, 0.5), (-0.42, 0, 0.8), "g")
    a, b1, b2, e = k.p((0.42, 0, 0.62)), k.p((-0.7, 0.82, 0.98)), k.p((-0.7, -0.82, 0.98)), k.p((-1.3, 0, 1.4))
    tri(d, "hc0", a, b1, e, 0.16, "bd", "Head"), tri(d, "hc1", a, e, b2, 0.16, "gl", "Head")
    d.beam("hc2", a, e, 0.2, 0.26, "gd", "Head", extend=0.1)
    # Armflügel: Handgelenk am Boden, Finger nach hinten oben
    Sh, E, W = (0.75, 0.6, 2.4), (0.55, 1.9, 3.3), (1.75, 2.5, 0.22)
    F = [(-0.1, 4.2, 5.7), (-2.6, 4.0, 5.2), (-3.9, 3.2, 3.1)]
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        S_, E_, W_ = (mirror(p, s) for p in (Sh, E, W))
        G = [mirror(p, s) for p in F]
        d.joint(jw, "Body", S_), d.joint(jt, jw, E_)
        d.beam(f"wa{sd}", S_, E_, 0.52, 0.52, "g", jw, extend=0.3), d.beam(f"wb{sd}", E_, W_, 0.42, 0.42, "g", jt, extend=0.2)
        d.box(f"wh{sd}", (0.62, 0.5, 0.32), vadd(W_, (0.12, 0, 0)), "gd", jt)
        for i in range(3):
            d.spike(f"wc{sd}{i}", 0.2, 0.46, vadd(W_, (0.4, (i - 1) * 0.17, -0.04)), (1, (i - 1) * 0.3, -0.2), "w", jt)
        for i, g in enumerate(G):
            d.beam(f"wf{sd}{i}", W_ if i == 0 else E_, g, 0.17, 0.17, "gdd", jt)
        # Farbfelder: jedes Feld anders
        i0 = vlerp(W_, G[0], 0.52)
        tri(d, f"wp{sd}0", W_, i0, E_, 0.09, "gl", jt)
        tri(d, f"wp{sd}1", E_, i0, G[0], 0.09, "bd", jt)
        for i, (r1, r2) in enumerate((("b", "pd"), ("gl", "bd"))):
            p, q = G[i], G[i + 1]
            x = vlerp(vlerp(p, q, 0.5), E_, 0.16)
            tri(d, f"wq{sd}{i}", E_, p, x, 0.09, r1, jt), tri(d, f"wr{sd}{i}", E_, x, q, 0.09, r2, jt)
        R0 = mirror((-1.0, 0.45, 2.5), s)
        x = vlerp(vlerp(G[2], R0, 0.5), E_, 0.3)
        tri(d, f"ws{sd}", E_, G[2], x, 0.09, "b", jw), tri(d, f"wt{sd}", E_, x, R0, 0.09, "pd", jw), tri(d, f"wu{sd}", E_, R0, S_, 0.09, "gl", jw)
        drake_leg(d, sd, s, (-1.6, 0.5, 1.95), (-1.15, 0.95, 1.25), (-1.55 - 0.25 * s, 1.05, 0.13), 0.78, dark="gd", nail="w", toes=2, claw=0.34, scale="bd" if s > 0 else "gl")
        for i, (n, z, r) in enumerate(((12, 0.85, "bd"), (13, 1.0, "gl"), (11, 0.8, "b"), (15, 0.6, "pd"))):              # Pastellflecken
            q = S[n]
            gem(d, f"fl{sd}{i}", q["at"](0, s * q["w"] * (0.59 if q["w"] > 1 else 0.51), 0.05), q["x"], q["y"], z, 0.1, r, q["j"])
    ferse(d)
    for p in d.parts:                                            # Schnecke mit Pastellringen
        p.role = {"sb0": "bd", "sb2": "gl", "sb4": "pd", "sb6": "b", "sb8": "bd"}.get(p.name, p.role)
    return finish(d, never=("w", "sb", "ea", "eb", "ec", "hc", "lth", "lsh"))

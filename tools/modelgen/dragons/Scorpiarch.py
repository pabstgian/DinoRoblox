"""Scorpiarch – Hybrid Crystarion + Splintail, Secret. Kaiserskorpion-Drache: breiter tiefer Leib auf sechs Beinen, zwei Scheren.

Erkennungsmerkmal: drei hoch gebogene Stachelschwänze mit Smaragdspitzen über dem Körper. Krone aus fünf Smaragden, Flügel aus
flachen spitzen Kristallscheiben. Schwarz mit Smaragdgrün und Gold.
Gelenke: Neck, Neck2, Wing/WingTip, ArmUpper/ArmLower/Claw/ClawTip (Schere), Leg*/Mid*/Front* (je Upper, Lower), Tail1..4 + Stinger,
TailL1..3 + StingerL, TailR1..3 + StingerR.
"""
from dragons._bausteine import *

PAL = palette(
    (0.20, 0.22, 0.29),            # g   Schwarz, blauer Glanz
    light=(0.50, 1.0, 0.74),       # gl  heller Smaragd
    dark=(0.33, 0.37, 0.46),       # gd  Panzerkante
    darker=(0.09, 0.10, 0.15),     # gdd tiefes Schwarz
    belly=(0.08, 0.76, 0.46),      # b   Smaragd
    belly_dark=(1.0, 0.77, 0.24),  # bd  Gold
    mouth=(0.95, 0.36, 0.45),
    eye=(0.25, 1.0, 0.60),         # am  leuchtender Smaragd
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

def stachel(d, sx, e, v, j, sc=1.0):
    """Goldring, schwarze Giftblase mit Smaragd, langer gebogener Smaragdstachel."""
    v = norm(v)
    R0 = rot_x_to_dir(v)
    d.add(f"g{sx}a", "box", (0.3 * sc, 0.8 * sc, 0.8 * sc), e, R0, "bd", j)
    c = vadd(e, vmul(v, 0.6 * sc))
    d.add(f"g{sx}b", "box", (1.0 * sc, 0.95 * sc, 0.72 * sc), c, R0, "g", j)
    d.add(f"g{sx}c", "box", (0.72 * sc, 0.72 * sc, 0.95 * sc), c, R0, "g", j)
    n = cross((0, 1, 0), v)                                       # Bogen nach unten
    n = n if n[2] < 0 else vmul(n, -1)
    a = vadd(c, vmul(v, 0.45 * sc))
    m = vadd(a, vadd(vmul(v, 0.95 * sc), vmul(n, 0.2 * sc)))
    t = vadd(m, vadd(vmul(v, 1.05 * sc), vmul(n, 0.85 * sc)))
    d.beam(f"g{sx}d", a, m, 0.56 * sc, 0.62 * sc, "b", j, extend=0.1)
    blade(d, f"g{sx}e", vlerp(m, a, 0.05), t, 0.62 * sc, (0, 1, 0), 0.5 * sc, "am", j)


def build():
    d = Dino("Scorpiarch", PAL, "Sprawler", 0.67)
    # Mittelschwanz, Leib, Hals in einem Zug
    Q = [(-1.75, 0, 9.35, 0.66, 0.66), (-3.4, 0, 9.0, 0.74, 0.74), (-4.75, 0, 7.8, 0.84, 0.84), (-5.3, 0, 6.0, 0.96, 0.96), (-4.95, 0, 4.1, 1.08, 1.08), (-3.7, 0, 2.8, 1.4, 1.2), (-2.3, 0, 2.35, 2.2, 1.4), (-0.3, 0, 2.5, 3.0, 1.6),
         (1.5, 0, 2.75, 2.5, 1.8), (2.5, 0, 3.55, 1.45, 1.4), (2.75, 0, 4.75, 1.08, 1.12), (3.4, 0, 5.6, 1.0, 1.0)]
    S = leib(d, Q, 19, 6, 9, 1.6, tails=4, necks=2, ring=None, fin=None, belly=None)
    for i, q in enumerate(S):
        R0 = cols(q["x"], q["y"], q["z"])
        if q["j"] == "Body":                                     # Rückenpanzer: überlappende Schilde mit Goldkante und Smaragd
            d.add(f"rp{i}", "box", (q["L"] * 1.12, q["w"] * 1.08, 0.3), q["at"](0, 0, q["h"] * 0.5), mmul(R0, pitch(7)), "gd", "Body")
            d.add(f"rg{i}", "box", (0.16, q["w"] * 1.12, 0.36), q["at"](-q["L"] * 0.5, 0, q["h"] * 0.5 - 0.06), mmul(R0, pitch(7)), "bd", "Body")
            gem(d, f"rs{i}", q["at"](0.05, 0, q["h"] * 0.5 + 0.16), q["x"], q["z"], 0.85, 0.24, "am")
        elif i < 12 and i % 2 == 1:                               # Goldringe am Schwanz
            d.add(f"tg{i}", "box", (0.2, q["w"] * 1.18, q["h"] * 1.18), q["at"](-q["L"] * 0.35, 0, 0), R0, "bd", q["j"])
            gem(d, f"te{i}", q["at"](0.08, 0, q["h"] * 0.5), q["x"], q["z"], 0.5, 0.2, "am", q["j"])
        elif i > 14:                                             # Brust- und Halsplatten
            d.add(f"bp{i}", "box", (q["L"] * 0.86, q["w"] * 0.66, 0.18), q["at"](0, 0, -q["h"] * 0.5 - 0.02), R0, "b" if i % 2 else "bd", q["j"])
    q = [q for q in S if q["j"] == "Body"][-1]                   # Brustjuwel in Goldfassung, vorne auf der Halswurzel
    o, v = q["at"](-0.3, 0, -q["h"] * 0.5), vmul(q["z"], -1)
    gem(d, "bj0", vadd(o, vmul(v, 0.12)), q["x"], v, 1.5, 0.3, "bd")
    gem(d, "bj1", vadd(o, vmul(v, 0.2)), q["x"], v, 0.95, 0.3, "am")
    j = d.joint("Stinger", S[0]["j"], Q[0][:3])
    stachel(d, "m", Q[0][:3], (1, 0, -0.12), j, 1.15)
    for sd, s in SIDES:                                          # zwei Seitenschwänze, weiter aussen und tiefer
        T = smooth([mirror(p, s) for p in ((-2.9, 0.85, 2.4), (-4.2, 1.75, 3.4), (-4.4, 2.6, 5.0), (-3.6, 3.15, 6.5), (-2.2, 3.2, 7.1))], 7)
        J = ["1", "1", "2", "2", "3", "3", "3"]
        for i, t in enumerate((0, 2, 4)):
            d.joint(f"Tail{sd}{i + 1}", f"Tail{sd}{i}" if i else "Body", T[t])
        for i in range(7):
            w = 0.94 - 0.065 * i
            d.beam(f"ts{sd}{i}", T[i], T[i + 1], w, w, "g" if i % 2 == 0 else "gdd", f"Tail{sd}{J[i]}", extend=0.2 * w)
        j = d.joint(f"Stinger{sd}", f"Tail{sd}3", T[7])
        stachel(d, sd, T[7], (1, -0.04 * s, -0.12), j, 0.98)
    k = dhead(d, (3.45, 0, 5.32), pitch(-5), 1.82, parent=S[-1]["j"], jaw_open=17, skull=(0.95, 0.9, 0.66), snout=(1.02, 0.58, 0.36), bridge=0.66, taper=0.78,
              nose="bump", brow=20, eye=1.2, upper=2, lower=1, fang=1.5, cheek=False, top="gd", lip="bd", under="b")
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "hsktop"))
    eyes(d, k, 0.9, 1.25, 0.36, ring="bd")
    k.box("kr", (0.86, 1.0, 0.2), (0.0, 0, 0.71), "bd")              # Krone: Goldreif, fünf Smaragde
    for i, (x, y, L) in enumerate(((0.32, 0.0, 0.85), (0.12, 0.38, 0.95), (0.12, -0.38, 0.95), (-0.26, 0.42, 1.25), (-0.26, -0.42, 1.25))):
        a = k.p((x, y, 0.74))
        crystal(d, f"kz{i}", a, k.dir((-0.12 if x > 0 else -0.35, y * 0.75, 1)), L * 1.55, 0.4 if i else 0.46, "am" if i % 2 == 0 or i == 0 else "b", "Head", "gl", cut=0.5)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.2, s * 0.42, 0.42), (-0.9, s * 0.55, 0.12), 1.15, 0.26, 2, 16, (0, 1, 0), "g", "bd")
    # Flügel: vier flache spitze Kristallscheiben je Seite
    f, nr = polar((0.58, 0.42, 0.7))
    O, W = (0.9, 1.2, 3.35), (0.5, 2.6, 4.35)
    for sd, s in SIDES:
        n = mirror(nr, s)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", mirror(O, s)), d.joint(jt, jw, mirror(W, s))
        d.beam(f"wa{sd}", mirror(O, s), mirror(W, s), 0.52, 0.52, "bd", jw, extend=0.3)
        for i, (g, L, B, t) in enumerate(((52, 6.0, 1.6, 0), (77, 5.6, 1.7, 0), (102, 4.8, 1.6, 0.15), (128, 3.6, 1.4, 0.5))):
            c = vlerp(W, O, t)
            a, v = f(c, g, 0, -0.07 * i), vsub(f(c, g, 1), c)
            sv = cross(nr, v)
            m = vadd(a, vmul(v, L * 0.42))
            e = vadd(a, vmul(v, L))
            l, r = vadd(m, vmul(sv, B / 2)), vadd(m, vmul(sv, -B / 2))
            j = jt if i < 2 else jw
            a, m, e, l, r = (mirror(p, s) for p in (a, m, e, l, r))
            tri(d, f"wk{sd}{i}", a, e, l, 0.12, "b", j)               # zwei Facetten in zwei Grüntönen
            tri(d, f"wl{sd}{i}", a, e, r, 0.15, "gl", j)
            d.beam(f"wr{sd}{i}", a, vlerp(a, e, 0.8), 0.13, 0.24, "bd", j, up=n)
        # sechs Beine, Knie hoch
        for q, (nm, x, kx, fx) in enumerate((("Leg", -1.6, -2.4, -3.1), ("Mid", -0.3, -0.5, -0.7), ("Front", 1.0, 1.4, 1.9))):
            H, K, F = (mirror(p, s) for p in ((x, 1.25, 2.3), (kx, 2.9, 2.75), (fx, 3.7, 0.7)))
            a, b = f"{nm}Upper{sd}", f"{nm}Lower{sd}"
            d.joint(a, "Body", H), d.joint(b, a, K)
            d.beam(f"b{q}a{sd}", H, K, 0.62, 0.68, "g", a, extend=0.3)
            d.box(f"b{q}k{sd}", (0.62,) * 3, K, "bd", b, rot=rot(yaw(45), roll(20)))
            d.beam(f"b{q}b{sd}", K, F, 0.5, 0.5, "gd", b, extend=0.2)
            blade(d, f"b{q}c{sd}", F, vadd(F, vmul(norm(vsub(F, K)), 0.95)), 0.5, (1, 0, 0) if q == 1 else (0, 1, 0), 0.4, "b", b)
        # Scherenarm, vor der Brust angehoben
        A, B, C = (mirror(p, s) for p in ((1.8, 1.15, 2.7), (2.7, 2.9, 1.95), (4.1, 3.3, 2.3)))
        a, b, c, t = (f"{x}{sd}" for x in ("ArmUpper", "ArmLower", "Claw", "ClawTip"))
        d.joint(a, "Body", A), d.joint(b, a, B), d.joint(c, b, C)
        d.beam(f"aa{sd}", A, B, 0.72, 0.76, "g", a, extend=0.35)
        d.beam(f"ab{sd}", B, C, 0.6, 0.64, "gd", b, extend=0.35)
        d.box(f"ag{sd}", (0.26, 0.86, 0.86), C, "bd", c, rot=rot(yaw(-6 * s), pitch(16), roll(-48 * s)))
        fr = Frame(C, rot(yaw(-14 * s), pitch(7), roll(-48 * s)))
        d.box(f"ap{sd}", (1.45, 0.86, 1.55), (0.8, 0, 0.0), "g", c, frame=fr)
        d.box(f"aq{sd}", (1.0, 0.96, 1.0), (0.75, 0, 0.0), "gd", c, frame=fr)
        gem(d, f"as{sd}", fr.p((0.75, 0.5 * s, 0.0)), fr.dir((1, 0, 0)), fr.dir((0, 1, 0)), 0.75, 0.14, "am", c)
        d.joint(t, c, fr.p((1.35, 0, 0.45)))
        for nm, jj, sg in (("u", t, 1), ("d", c, -1)):
            p0, p1, p2 = (fr.p((x, 0, z * sg)) for x, z in ((1.3, 0.55), (2.3, 1.3), (4.0, 0.42)))
            d.beam(f"af{nm}{sd}", p0, p1, 0.6, 0.66, "b", jj, up=fr.dir((0, 0, 1)), extend=0.3)
            blade(d, f"ae{nm}{sd}", vlerp(p1, p0, 0.04), p2, 0.82, fr.dir((0, 1, 0)), 0.46, "am" if sg > 0 else "b", jj)
    return finish(d, never=("wa", "wk", "wl", "gm", "gL", "gR", "ts", "b0", "b1", "b2", "aa", "ab", "ap", "af", "ae", "hkr", "hau", "hsk", "hsn", "kz", "sb", "rp"))

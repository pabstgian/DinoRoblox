"""Sabercinder – Hybrid Glacierion + Cindercub, Mythic. Säbelzahn-Drache landet nach einem Satz auf den Vorderpranken.

Erkennungsmerkmal: zwei meterlange glühende Säbelzähne. Rücken hoch gebogen, Hinterbeine noch in der Luft; kurze kräftige Flügel aus
dunklen Eisplatten, geschwungene Ohrhörner, brennende Keule am Schwanz, glühend orange Pfoten.
Gelenke: Neck, Neck2, Wing/WingTip, Leg*/Front*, Tail1..4, Club (Feuerkeule).
"""
from dragons._bausteine import *

PAL = palette(
    (0.54, 0.66, 0.90),            # g   Rauchblau
    light=(0.74, 0.85, 1.0),       # gl  heller Rauch, Eiskante
    dark=(0.33, 0.42, 0.68),       # gd  dunkler Rauch
    darker=(0.14, 0.18, 0.34),     # gdd Kohleblau
    belly=(0.92, 0.95, 1.0),       # b   Rauhreif
    belly_dark=(0.15, 0.33, 0.68), # bd  dunkles Eis
    mouth=(1.0, 0.50, 0.24),
    teeth=(1.0, 0.86, 0.42),       # w   weissglühend
    eye=(1.0, 0.50, 0.10),         # am  Glut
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
    d = Dino("Sabercinder", PAL, "Sprawler", 0.65)
    Q = [(-6.6, 0, 6.9, 0.42, 0.42), (-5.9, 0, 5.6, 0.56, 0.56), (-4.7, 0, 4.85, 0.8, 0.8), (-3.4, 0, 4.9, 1.2, 1.2), (-2.1, 0, 5.45, 1.65, 1.7), (-0.6, 0, 5.75, 1.4, 1.45),
         (1.15, 0, 4.55, 1.95, 2.2), (2.35, 0, 4.75, 1.4, 1.5), (3.0, 0, 5.55, 1.15, 1.2), (3.7, 0, 6.1, 1.05, 1.08)]
    S = leib(d, Q, 14, 4, 7, 1.3, tails=4, necks=2, ring=None, fin=None, belly="b")
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su3"))
    for i, q in enumerate(S):                                    # Eiszacken mit Glutfuge über den hohen Rücken
        if 2 <= i <= 12:
            L = (0.5, 0.6, 0.75, 0.95, 1.05, 1.05, 1.0, 0.9, 0.8, 0.7, 0.6)[i - 2]
            blade(d, f"zr{i}", q["at"](0.25, 0, q["h"] * 0.42), q["at"](-0.4, 0, q["h"] * 0.5 + L), 0.92, q["y"], 0.24, "bd", q["j"])
    k = dhead(d, (3.75, 0, 5.85), pitch(-10), 1.75, parent=S[-1]["j"], jaw_open=30, skull=(0.95, 0.98, 0.7), snout=(0.92, 0.7, 0.42), bridge=0.72, taper=0.88,
              nose="bump", brow=22, eye=1.2, upper=2, lower=2, fang=0, cheek=False, top="gd", lip="b", under="b", jaw=(0.9, 0.2))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, 0.98, 1.25, 0.38)
    xe = k.a["xe"]
    for sd, s in SIDES:
        # glühender Säbel: vier Stücke im Bogen nach hinten
        P = [k.p(p) for p in ((xe - 0.42, s * 0.36, 0.22), (xe - 0.28, s * 0.42, -0.42), (xe - 0.33, s * 0.44, -1.08), (xe - 0.6, s * 0.43, -1.68), (xe - 1.15, s * 0.4, -2.25))]
        for i, w in enumerate((0.56, 0.5, 0.42)):
            d.beam(f"za{sd}{i}", P[i], P[i + 1], 0.3 - 0.02 * i, w, "am", "Head", up=k.dir((1, 0, 0)), extend=0.1)
            o = vmul(k.dir((1, 0, 0.1)), w * 0.43)
            d.beam(f"zb{sd}{i}", vadd(P[i], o), vadd(P[i + 1], o), 0.34 - 0.02 * i, w * 0.36, "w", "Head", up=k.dir((1, 0, 0)), extend=0.02)
        blade(d, f"zc{sd}", vlerp(P[3], P[2], 0.03), P[4], 0.42, (0, 1, 0), 0.24, "w", "Head")
        k.box(f"zk{sd}", (0.48, 0.16, 0.3), (xe - 0.42, s * 0.36, 0.2), "gd")
        # Ohrhörner: nach hinten oben geschwungen
        k.horn(f"ho{sd}", (-0.15, s * 0.38, 0.55), (-0.95, s * 0.6, 0.35), 2.1, 0.32, 5, 16, (0, 1, 0), "gdd", "am", 0.5)
        for i, (z, L) in enumerate(((0.36, 0.85), (0.05, 0.75))):   # Backenbart
            k.blade(f"bb{sd}{i}", (0.0, s * 0.46, z), (-L, s * 0.74, z - 0.22), 0.42, (0.2, s, 0.3), 0.14, "gl" if i else "b")
    # kurze kräftige Flügel: dicke dunkle Eisplatten
    f, nr = polar((0.66, 0.62, 0.22))
    O, W = (0.75, 0.95, 5.45), (0.35, 2.2, 6.75)
    for sd, s in SIDES:
        n = mirror(nr, s)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", mirror(O, s)), d.joint(jt, jw, mirror(W, s))
        d.beam(f"wa{sd}", mirror(O, s), mirror(W, s), 0.72, 0.72, "g", jw, extend=0.35)
        d.box(f"wk{sd}", (0.78,) * 3, mirror(W, s), "am", jt, rot=rot(roll(45), pitch(35)))
        for i, (g, L, t) in enumerate(((14, 3.4, 0), (40, 3.9, 0), (67, 3.7, 0.0), (95, 3.1, 0.35), (124, 2.4, 0.75))):
            c = vlerp(W, O, t)
            a, v = f(c, g, 0, -0.05 * i), vsub(f(c, g, 1), c)
            m, e = vadd(a, vmul(v, L * 0.62)), vadd(a, vmul(v, L))
            j = jt if i < 3 else jw
            a, m, e, v = (mirror(p, s) for p in (a, m, e, v))
            sv = norm(cross(n, v))
            plate(d, f"wp{sd}{i}", a, m, 1.36, 0.24, n, "bd" if i % 2 == 0 else "gd", j)
            tri(d, f"wq{sd}{i}", vadd(m, vmul(sv, 0.68)), vadd(m, vmul(sv, -0.68)), vadd(e, vmul(sv, 0.3 * s)), 0.24, "bd" if i % 2 == 0 else "gd", j)
            plate(d, f"wr{sd}{i}", vadd(a, vmul(v, L * 0.1)), vadd(a, vmul(v, L * 0.72)), 0.2, 0.36, n, "gl", j)
    HL, FL = ("LegUpper", "LegLower", "Foot"), ("FrontUpper", "FrontLower", "FrontFoot")
    # Landung: Vorderbeine gestreckt am Boden, Hinterbeine angezogen in der Luft
    kw = dict(dark="am", nail="w", claw=0.34)
    bein(d, "L", 1, (1.1, 0.95, 4.1), (1.55, 1.2, 2.55), (2.6, 1.1, 0.75), (2.95, 1.1, 0.22), 1.02, FL, "v", **kw)
    bein(d, "R", -1, (1.1, 0.95, 4.1), (1.0, 1.2, 2.45), (1.65, 1.1, 0.75), (1.95, 1.1, 0.22), 1.02, FL, "v", **kw)
    bein(d, "L", 1, (-1.9, 0.85, 4.95), (-1.25, 1.15, 3.7), (-2.6, 1.15, 3.1), (-2.75, 1.15, 2.35), 1.12, HL, "l", (0.25, 0, -1), **kw)
    bein(d, "R", -1, (-1.9, 0.85, 4.95), (-1.9, 1.15, 3.5), (-3.3, 1.15, 3.2), (-3.8, 1.15, 2.6), 1.12, HL, "l", (-0.35, 0, -1), **kw)
    for sd, s in SIDES:                                          # Glutrisse an Hals, Schulter und Hüfte
        for i, (u, m) in enumerate(((5, 1), (6, -1), (9, 1), (11, -1))):
            q = S[u]
            y = s * (q["w"] * (0.58 if q["w"] > 1.3 else 0.5) + 0.02)
            h, L = q["h"] * 0.22, q["L"] * 0.42
            p = [q["at"](-L, y, -h * m), q["at"](0.05, y, h * m), q["at"](L, y, -h * 0.4 * m)]
            for e in range(2):
                d.beam(f"ri{sd}{i}{e}", p[e], p[e + 1], 0.13, 0.13, "am", q["j"], extend=0.06)
        for nm, c in (("Front", (1.15, 1.0, 4.1)), ("Leg", (-1.85, 0.9, 4.9))):   # Eisraute auf Schulter und Hüfte
            w = 1.02 if nm == "Front" else 1.12
            gem(d, f"er{sd}{nm[0]}", mirror(vadd(c, (0.02, w * 0.5, 0)), s), (0, 0, 1), (0, 1, 0), 0.95, 0.2, "bd", f"{nm}Upper{sd}")
    # brennende Keule
    e, v = Q[0][:3], norm(vsub(Q[0][:3], Q[1][:3]))
    j = d.joint("Club", S[0]["j"], e)
    c = vadd(e, vmul(v, 0.35))
    ball(d, "kb", c, 0.72, "gdd", j, simple=True)
    d.box("kr", (1.5, 1.5, 0.22), c, "am", j, rot=rot_to_dir(v))
    for i, (x, y, L) in enumerate(((0, 0, 2.2), (0.5, 0, 1.6), (-0.6, 0, 1.7), (0, 0.6, 1.6), (0, -0.6, 1.6))):
        w = norm(vadd((-0.25, 0, 1), (x, y, 0)))
        a = vadd(c, vmul(w, 0.3))
        blade(d, f"kf{i}", a, vadd(a, vmul(w, L)), 0.8, (0, 1, 0) if i < 3 else (1, 0, 0), 0.24 + 0.02 * i, "w" if i == 0 else "am", j)
    return finish(d, neon=("am", "w"), never=("wa", "wp", "wq", "za", "zb", "zc", "hzk", "hau", "hsk", "hsn", "kb", "hz", "sb", "lth", "ltk", "lsh", "lfe", "lfo", "vth", "vtk", "vsh", "vfo", "hho"))

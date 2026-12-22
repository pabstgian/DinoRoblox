"""Avalram – Hybrid Ramgoroth + Hoarfang (Feuer + Eis), Legendary, Grösse 8. Schneewidder-Drache bäumt sich auf und stösst nach unten.

Erkennungsmerkmal: doppelt eingerollte Riesenhörner (Ramgoroth), so gross wie der Brustkorb, mit Schneehauben. Weisser Reifpelz über
weinroter Haut (Hoarfang), Vorderbeine in der Luft, zerfetzte Flügel mit Schneekante, Schwanz endet in einem Eisbrocken an Pelz.
Gelenke: Neck, Neck2, Wing/WingTip, Leg*/Front*, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.95, 0.96, 1.0),             # g   Schneeweiss
    light=(0.60, 0.88, 1.0),       # gl  Eis
    dark=(0.70, 0.11, 0.27),       # gd  Weinrot
    darker=(0.38, 0.05, 0.17),     # gdd dunkler Wein
    belly=(1.0, 0.84, 0.58),       # b   Horn hell
    belly_dark=(0.80, 0.55, 0.32), # bd  Horn dunkel
    mouth=(0.98, 0.46, 0.50),
    eye=(1.0, 0.72, 0.18),         # am  Bernstein
)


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


def eyes(d, k, W, e=1.2, z=0.36, pup=0.12):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh") or p.name in ("hroof", "hbrt", "hju"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pup * e, 0.09 * e, 0.19 * e), (x + 0.065 - pup * e / 2, s * (y + 0.07 - 0.045 * e), z), "k")


def bein(d, sd, s, H, K, A, F, w, names, pre, fd, main="g", dark="gd", nail="w", toes=3, claw=1.0, spread=0.24):
    """Bein in freier Haltung: Hüfte, Knie, Ferse, Ballen (linke Seite); fd = Richtung der Zehen."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    up, fd = (0, 0.05, 1), norm(fd)
    if abs(norm(vsub(K, H))[2]) > 0.85 or abs(norm(vsub(A, K))[2]) > 0.85:
        up = (1, 0.05, 0)
    m = vlerp(H, K, 0.6)
    d.beam(f"{pre}th{sd}", vadd(H, vmul(norm(vsub(H, K)), w * 0.3)), m, w * 0.98, w * 1.5, main, ju, up=up, extend=w * 0.1)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.4), K, w * 0.8, w * 1.0, main, ju, up=up, extend=w * 0.3)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.6, w * 0.66, main, jl, up=up, extend=w * 0.3)
    if vlen(vsub(F, A)) > w * 0.35:
        d.beam(f"{pre}fe{sd}", A, F, w * 0.52, w * 0.54, dark, jf, up=up, extend=w * 0.24)
    b = vadd(F, vmul(fd, w * 0.6))
    q = norm(cross((0, 0, 1), fd)) if abs(fd[2]) < 0.9 else (0, 1, 0)
    d.beam(f"{pre}fo{sd}", vadd(F, vmul(fd, -w * 0.2)), b, w * 0.86, w * 0.36, dark, jf, up=cross(fd, q))
    for i in range(toes):
        t = -1 + 2 * i / (toes - 1)
        d.spike(f"{pre}cl{sd}{i}", w * 0.3 * claw ** 0.5, w * 0.72 * claw, vadd(b, vmul(q, t * w * 0.3)), vadd(fd, vadd(vmul(q, t * spread), (0, 0, -0.14))), nail, jf)


def build():
    d = Dino("Avalram", PAL, "Ceratopsian", 0.6)
    Q = [(-5.8, 0, 1.5, 0.46, 0.46), (-4.6, 0, 0.85, 0.66, 0.66), (-3.2, 0, 1.25, 0.95, 0.95), (-1.9, 0, 2.6, 1.5, 1.55), (-1.0, 0, 4.0, 1.35, 1.35), (0.2, 0, 5.5, 2.15, 2.2),
         (1.4, 0, 6.9, 1.45, 1.5), (2.5, 0, 7.75, 1.15, 1.2), (3.5, 0, 7.8, 1.0, 1.05), (4.2, 0, 7.3, 0.95, 0.98)]
    S = leib(d, Q, 14, 3, 6, tails=3, necks=2, up=(-0.5, 0, 1), ring=None, fin="gl", fin_h=0.45, fin_every=2, belly="gd")
    k = dhead(d, vadd(Q[-1][:3], (0.0, 0, -0.35)), pitch(-30), 1.6, parent=S[-1]["j"], jaw_open=17, skull=(0.95, 0.92, 0.66), snout=(1.05, 0.62, 0.4), bridge=0.75, taper=0.82,
              nose="bump", brow=24, eye=1.15, upper=3, lower=2, tooth=0.15, fang=1.2, top="g", lip="gdd", under="gdd", main="gd", cheek=False)
    eyes(d, k, 0.92, 1.2, 0.36)
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su3", "su9"))
    k.box("st", (0.6, 0.84, 0.16), (0.1, 0, 0.72), "g")           # Schneestirn
    # Riesenhörner: doppelt eingerollt, wachsen nach aussen
    n = 12
    for sd, s in SIDES:
        c = (-0.52, 0, -0.08)
        P = []
        for i in range(n + 1):
            t = i / n
            g = math.radians(75 + 640 * t)
            r = 1.02 * (1 - t) ** 0.8 + 0.2
            P.append(k.p((c[0] + r * math.cos(g), s * (0.42 + 0.75 * t ** 0.8), c[2] + r * math.sin(g))))
        for i in range(n):
            t = i / n
            w = 0.92 * (1 - t) + 0.3 * t
            o = norm(vsub(vlerp(P[i], P[i + 1], 0.5), k.p((c[0], s * 0.8, c[2]))))
            d.beam(f"hr{sd}{i}", P[i], P[i + 1], w, w * (0.92 if i % 2 else 0.86), "b" if i % 2 == 0 else "bd", "Head", up=o, extend=w * 0.22)
            if i < 3:                                 # Schneehaube oben
                q = vmul(o, w * 0.46)
                d.beam(f"hs{sd}{i}", vadd(P[i], q), vadd(P[i + 1], q), w * 1.12, w * 0.3, "g", "Head", up=o, extend=w * 0.24)
        # Beine
        drake_leg(d, sd, s, (-1.75, 0.9, 3.0), (-1.7, 1.2, 1.75), (-1.2, 1.35, 0.18), 1.25, dark="gd", nail="gl", claw=0.32, scale="gd")
        up = 0.5 if s > 0 else 0.0
        bein(d, sd, s, (0.75, 1.0, 5.2), (1.9, 1.45, 4.3 + up * 0.5), (2.9, 1.5, 4.5 + up), (3.35, 1.5, 4.0 + up), 1.0, ("FrontUpper", "FrontLower", "FrontFoot"), "v", (0.6, 0, -0.8),
             dark="gd", nail="gl", claw=1.2)
        # Zerfetzte Flügel, Oberkante verschneit
        A, E, W, R = ((0.1, 1.0, 6.2), (-1.1, 2.5, 7.7), (-0.6, 4.1, 9.5), (-1.5, 0.85, 4.3))
        T = [(-1.7, 6.6, 11.4), (-3.5, 7.0, 9.0), (-4.3, 5.7, 6.7), (-4.0, 3.8, 5.0)]
        A, E, W, R = (mirror(p, s) for p in (A, E, W, R))
        T = [mirror(p, s) for p in T]
        jw, jt = d.joint(f"Wing{sd}", "Body", A), d.joint(f"WingTip{sd}", f"Wing{sd}", W)
        d.beam(f"wa{sd}", A, E, 0.52, 0.52, "gd", jw, extend=0.3)
        d.beam(f"wb{sd}", E, W, 0.42, 0.42, "gd", jw, extend=0.25)
        d.beam(f"wc{sd}", vadd(A, (0.05, 0, 0.24)), vadd(E, (0.05, 0, 0.24)), 0.64, 0.34, "g", jw, extend=0.35)
        d.beam(f"wd{sd}", vadd(E, (0.12, 0, 0.2)), vadd(W, (0.12, 0, 0.2)), 0.54, 0.34, "g", jw, extend=0.3)
        d.box(f"wk{sd}", (0.7, 0.7, 0.62), vadd(W, (0, 0, 0.12)), "g", jt)
        d.spike(f"wn{sd}", 0.32, 1.0, vadd(W, (0.2, 0, 0.3)), (0.8, 0.1 * s, 0.7), "gl", jt)
        for i, t in enumerate(T):
            d.beam(f"wf{sd}{i}", W, t, 0.2, 0.2, "g" if i == 0 else "gdd", jt, extend=0.05)
        d.spike(f"wy{sd}", 0.26, 0.9, vadd(T[0], vmul(norm(vsub(T[0], W)), -0.05)), vsub(T[0], W), "gl", jt)
        for i in range(3):                                        # zwei Fetzen je Feld, dazwischen ein Riss
            p, q = T[i], T[i + 1]
            a, b = vlerp(vlerp(p, q, 0.36 if i else 0.5), W, 0.08), vlerp(vlerp(p, q, 0.62), W, 0.24)
            tri(d, f"wm{sd}{i}", W, p, a, 0.1, "g" if i == 0 else "gd", jt)
            tri(d, f"wo{sd}{i}", W, b, q, 0.1, "gd", jt)
        m = vlerp(vlerp(T[3], R, 0.5), E, 0.3)
        tri(d, f"wq{sd}", W, T[3], E, 0.1, "gd", jw), tri(d, f"wr{sd}", E, T[3], m, 0.14, "gdd", jw), tri(d, f"ws{sd}", E, m, R, 0.26, "gd", jw), tri(d, f"wt{sd}", E, R, A, 0.14, "gdd", jw)
    # Pelzkragen
    q = next(q for q in S if q["j"] == "Neck")
    mane(d, "mk", q["c"], q["x"], q["z"], q["w"] * 0.42, 1.45, 7, 1.1, ("g", "gl"), "Neck", back=1.0, th=0.3, arc=(-60, 240), stretch=1.05)
    # Eisbrocken an Pelz
    e, v = Q[0][:3], norm(vsub(Q[0][:3], Q[1][:3]))
    for i, y in enumerate((-0.5, 0, 0.5)):
        blade(d, f"zp{i}", vadd(e, vmul(v, -0.2)), vadd(e, vadd(vmul(v, 0.9), (0, y * 1.6, 0.45 - abs(y)))), 0.7, (0.5, 0, 1), 0.3, "g", S[0]["j"])
    c = vadd(e, vmul(v, 1.0))
    for i, (z, a, b) in enumerate(((1.15, 45, 35), (1.05, 10, 20))):
        d.box(f"ze{i}", (z, z, z), c, "gl", S[0]["j"], rot=rot(yaw(a), pitch(b), roll(b)))
    d.box("ze2", (0.95, 0.95, 0.5), vadd(c, (0, 0, 0.62)), "g", S[0]["j"], rot=yaw(20))       # Schneehaube
    return finish(d, never=("hau", "zp", "hr", "hhr", "hs", "w", "sb", "ze", "l", "v"))

"""Phoenopal – Hybrid Phoenash + Opaline (Feuer + Kristall), Legendary, Grösse 7. Perlweisser Phönixdrache schraubt sich in die Luft.

Erkennungsmerkmal: fünf lange, weit gefächerte Schleppfedern mit Opalaugen, jede in ihrer Pastellfarbe, schwingen im Bogen unter dem Körper (Schleppe von Phoenash, Farben von
Opaline). Zwei steile Federschwingen stehen als V über dem Kopf, Spitzen in Regenbogenfarben; Krönchen aus fünf Federkugeln.
Gelenke: Neck, Neck2, Wing/WingTip, Leg*, Tail1, Tail2, Str1..5 und StrTip1..5 (Schleppe).
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.96, 0.95),             # g   Perlweiss
    light=(0.45, 0.93, 0.76),      # gl  Opal mint
    dark=(1.0, 0.64, 0.46),        # gd  Pfirsich
    darker=(0.66, 0.56, 0.98),     # gdd Opal lavendel
    belly=(1.0, 0.86, 0.74),       # b   zarter Pfirsich
    belly_dark=(0.50, 0.78, 1.0),  # bd  Opal himmelblau
    mouth=(1.0, 0.52, 0.68),       # p   Opal rosa
    eye=(1.0, 0.82, 0.28),         # am  Goldglut
)
OPAL = ("p", "gd", "am", "gl", "bd", "gdd")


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
    F = 1.3                                                      # Körper gegenüber der Schleppe
    gr = lambda p: (-1.0 + (p[0] + 1.0) * F, p[1] * F, 5.3 + (p[2] - 5.3) * F)  # noqa: E731
    d = Dino("Phoenopal", PAL, "Avian", 0.45)
    Q = [(-1.0, -0.15, 5.3, 0.55, 0.55), (-0.85, 0.2, 6.1, 0.95, 0.95), (-0.55, 0.25, 7.0, 1.7, 1.5), (-0.2, 0.05, 7.9, 1.55, 1.4), (0.2, -0.12, 9.0, 2.25, 1.95),
         (0.6, -0.1, 10.0, 1.5, 1.4), (0.6, 0, 10.9, 1.12, 1.1), (0.8, 0, 11.8, 0.95, 0.95), (1.5, 0, 12.3, 0.86, 0.86)]
    Q = [(*gr(q[:3]), q[3] * F, q[4] * F) for q in Q]
    S = leib(d, Q, 12, 2, 5, tails=2, necks=2, up=(-0.6, 0, 1), ring=None, fin="gd", fin_h=0.4, belly="b")
    d.remove(lambda p: p.name[:3] in ("sf0", "sf1", "sf2", "sf3"))
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.24)), pitch(6), 1.95, parent=S[-1]["j"], jaw_open=18, skull=(0.9, 0.8, 0.62), snout=(0.95, 0.46, 0.3), bridge=0.75, taper=0.7,
              nose="flat", brow=14, eye=1.25, upper=2, lower=1, fang=1.0, top="gd", lip="gd", under="b", cheek=False, hook=0.16)
    eyes(d, k, 0.8, 1.3, 0.35)
    for i in range(5):                                           # Krönchen aus fünf Federkugeln
        y = (i - 2) / 2
        a, v = (0.05 - 0.15 * abs(y), 0.3 * y, 0.6), norm((-0.45, 0.8 * y, 1.0 - 0.3 * abs(y)))
        e = vadd(a, vmul(v, 0.95 - 0.16 * abs(y)))
        d.beam(f"kb{i}", k.p(a), k.p(e), 0.16, 0.16, "gd", "Head")
        for q in range(2):
            d.box(f"kc{i}{q}", (0.66, 0.66, 0.66), k.p(e), OPAL[i], "Head", rot=rot(yaw(45 * q), pitch(45), roll(35 * q)))
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.22, s * 0.3, 0.42), (-1, s * 0.4, 0.2), 1.1, 0.18, 2, 14, (0, 1, 0), "gdd", "am")
    # Federschwingen: steil als V über dem Kopf
    A = [gr(p) for p in ((-0.1, 0.95, 9.3), (-0.75, 2.0, 10.0), (-0.75, 2.7, 11.0))]
    nr = norm((0.92, 0.32, 0.12))                                # fast nach vorne: beide Flügel zeigen schräg Fläche
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    top, low = fit((0.0, 0.22, 1.0)), fit((-0.5, 1.0, -0.12))
    for sd, s in SIDES:
        M = [mirror(p, s) for p in A]
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M[0]), d.joint(jt, jw, M[2])
        d.beam(f"wa{sd}", M[0], M[1], 0.8, 0.8, "g", jw, extend=0.3)
        d.beam(f"wb{sd}", M[1], M[2], 0.66, 0.66, "g", jw, extend=0.2)
        d.box(f"wk{sd}", (0.8,) * 3, M[2], "am", jt, rot=rot(roll(45), pitch(35)))
        for i in range(7):
            t = i / 6
            v = norm(vadd(vmul(top, 1 - t), vmul(low, t)))
            p = A[2] if i < 4 else vlerp(A[2], A[0], (i - 3) * 0.29)
            j = jt if i < 4 else jw
            L = (8.4, 9.0, 8.8, 8.2, 7.4, 6.4, 5.2)[i]
            a, v_, n = mirror(vadd(p, vmul(nr, 0.045 * i)), s), mirror(v, s), mirror(nr, s)
            q = [vadd(a, vmul(v_, L * f)) for f in (0, 0.62, 0.8, 1)]
            plate(d, f"wf{sd}{i}", q[0], q[1], 1.8, 0.14, n, "g" if i % 2 == 0 else "b", j)
            plate(d, f"wg{sd}{i}", vadd(q[1], vmul(v_, -0.02)), q[2], 1.8, 0.12, n, OPAL[(i + 1) % 6], j)
            blade(d, f"wt{sd}{i}", q[2], q[3], 1.8, n, 0.07, OPAL[i % 6], j)
        bein(d, sd, s, gr((-0.35, 0.75, 7.1)), gr((0.5, 0.95, 6.4)), gr((0.0, 1.0, 5.6)), gr((0.35, 1.0, 5.15)), 1.12, ("LegUpper", "LegLower", "Foot"), "l", (0.45, 0, -1), dark="gd", nail="gdd", claw=1.2)
    # Schleppe: fünf Federn, jede ein eigener Bogen, weit gefächert
    b0 = Q[0][:3]
    FARBE = ("p", "gd", "gl", "bd", "gdd")
    for i in range(5):
        def bahn(t, f=i - 2):                                    # erst hinab, dann zur Seite und am Ende wieder hoch
            X, Y = -1.6 + 1.5 * f, 3.6 * f
            D = 9.4 - 1.05 * f * f
            h = (X * X + Y * Y) ** 0.5
            w = 1.3 * math.sin(math.pi * t) * t                  # gleicher Drehsinn: Schwung der Spirale
            e = t ** 1.1
            return (b0[0] + X * e - w * Y / h, b0[1] + Y * e + w * X / h, b0[2] + 0.5 - D * math.sin(2.0 * t))
        P = smooth([bahn(q / 8) for q in range(9)], 6)
        js, jt = f"Str{i + 1}", f"StrTip{i + 1}"
        d.joint(js, S[0]["j"], P[0]), d.joint(jt, js, P[4])
        for q in range(6):
            v = norm(vsub(P[q + 1], P[q]))
            o = (0.88, -0.38, 0.3)
            n = norm(vsub(o, vmul(v, dot(o, v))))
            plate(d, f"st{i}{q}", vadd(P[q], vmul(v, -0.12)), vadd(P[q + 1], vmul(v, 0.12)), (0.5, 0.65, 0.85, 1.0, 1.05, 0.9)[q], 0.16 + 0.03 * (q % 2) + 0.01 * i, n, "g" if q in (0, 3) else FARBE[i], js if q < 4 else jt)
        c = vadd(P[6], vmul(v, 0.7))
        for q, (z, r) in enumerate(((2.7, OPAL[i]), (1.8, "g"), (0.95, OPAL[(i + 3) % 6]))):       # Opalauge
            gem(d, f"se{i}{q}", vadd(c, vmul(v, -0.1 * q)), v, n, z, 0.3 + 0.12 * q, r, jt)
        blade(d, f"sz{i}", vadd(c, vmul(v, 0.7)), vadd(c, vmul(v, 2.3)), 0.9, n, 0.13, "g", jt)
    return finish(d, never=("hsk", "hau", "hho", "hkc", "kc", "kb", "st", "se", "sz", "w", "sb", "hk", "l"))

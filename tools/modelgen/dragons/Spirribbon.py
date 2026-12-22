"""Spirribbon – Hybrid Ribbonar + Spiralhorn, Epic. Das ganze Tier ist ein waagrechter Korkenzieher aus breitem Band.

Erkennungsmerkmal: ein breites Band, aussen sonnengelb und innen türkis, dreht sich in vier Windungen zum Bohrer und läuft hinten in
einer Bohrspitze aus. Auf der Stirn ein langes Drehhorn, dazu zwei Paar flatternde Bandflügel und zwei kleine Klauen.
Gelenke: Neck, Neck2, Wing/WingTip, Wing2/WingTip2 (hinteres Paar), Arm L/R, Tail1..4, Drill (Bohrspitze), Horn.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.84, 0.22),             # g   Sonnengelb
    light=(0.10, 0.86, 0.84),      # gl  Türkis
    dark=(0.04, 0.56, 0.66),       # gd  tiefes Türkis
    darker=(0.05, 0.20, 0.36),     # gdd Nachtpetrol
    belly=(1.0, 0.96, 0.82),       # b   Creme
    belly_dark=(1.0, 0.46, 0.12),  # bd  Glutorange
    mouth=(1.0, 0.36, 0.44),
    eye=(0.70, 1.0, 0.95),         # am  Lichttürkis
)


def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13, shine=False):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")
        if shine:
            k.box(f"ax{sd}", (0.07 * e, 0.06 * e, 0.07 * e), (x + 0.08 - pw / 2 * e, s * (y + 0.085 - 0.03 * e), z + 0.05 * e), "w", lod=LOD_DETAIL)


def bohrer(d, name, a, v, L, r, n, roles, j, tip="w", twist=26, tail=0.22):
    """Gedrehtes Horn: n Quader, jeder dünner und weiter gedreht, Spitze als Pyramide."""
    v = norm(v)
    R0, sl = rot_to_dir(v), L / (n + 1)
    for i in range(n):
        w = r * (1 - (1 - tail) * i / n)
        d.add(f"{name}{i}", "box", (w, w, sl * 1.12), vadd(a, vmul(v, sl * (i + 0.5))), mmul(R0, yaw(twist * i)), roles[i % len(roles)], j)
    d.add(f"{name}s", "pyramid", (r * tail * 1.2, r * tail * 1.2, sl * 1.1), vadd(a, vmul(v, sl * (n + 0.5))), mmul(R0, yaw(twist * n)), tip, j)


def band(d, name, P, N, W, th, roles, joints, lap=0.12):
    """Zweilagiges Band: Punkte P, Aussen-Normale N je Stück, Breite W je Stück; roles = (aussen, innen)."""
    for i in range(len(P) - 1):
        a, b = P[i], P[i + 1]
        x = vmul(norm(vsub(b, a)), lap)
        o = vmul(norm(N[i]), th / 2 * 0.98)
        for q, (r, s) in enumerate(((roles[0], 1), (roles[1], -1))):
            plate(d, f"{name}{'ai'[q]}{i}", vadd(vsub(a, x), vmul(o, s)), vadd(vadd(b, x), vmul(o, s)), W[i], th, N[i], r, joints[i])


def build():
    d = Dino("Spirribbon", PAL, "Pterosaur", 0.82)
    # Spirale: Achse waagrecht, hinten eng, vorne weit; endet unten und schwingt in den Hals
    n, per, ax = 28, 8, 3.6
    X, R, P, N, W = -6.2, [], [], [], []
    for i in range(n + 1):
        u = i / n
        r = 0.40 + 0.95 * min(1, u / 0.72) ** 0.85
        a = math.radians(-90 - 360 * (n - i) / per)
        P.append((X, r * math.cos(a), ax + r * math.sin(a)))
        R.append(r)
        X += (1.25 + 0.95 * u) / per
    for i in range(n):
        m = vlerp(P[i], P[i + 1], 0.5)
        N.append(norm((-0.0, m[1], m[2] - ax)))
        W.append((1.25 + 0.95 * i / n) * 0.60)
    J = ["Tail4"] * 5 + ["Tail3"] * 5 + ["Tail2"] * 5 + ["Tail1"] * 4 + ["Body"] * 9
    d.joint("Body", "Root", (P[24][0], 0, ax))
    for t, i in ((1, 19), (2, 15), (3, 10), (4, 5)):
        d.joint(f"Tail{t}", f"Tail{t - 1}" if t > 1 else "Body", (P[i][0], 0, ax))
    band(d, "sp", P, N, W, 0.17, ("g", "gl"), J)
    # Hals: das Band löst sich aus der Spirale und steigt als S zum Kopf
    e = P[-1]
    H = smooth([e, vadd(e, (0.75, 0.42, 0.1)), (e[0] + 1.55, 0.3, 3.0), (e[0] + 1.95, 0.05, 4.1), (e[0] + 1.95, 0, 5.1), (e[0] + 2.35, 0, 5.85)], 6)
    HN = []
    for i in range(6):
        t = norm(vsub(H[i + 1], H[i]))
        o = vadd(vmul((0, 0, -1), max(0, 1 - i / 2.5)), vmul((1, 0, -0.25), min(1, i / 2.5)))
        HN.append(norm(vsub(o, vmul(t, dot(o, t)))))
    d.joint("Neck", "Body", H[0]), d.joint("Neck2", "Neck", H[3])
    HJ = ["Neck"] * 3 + ["Neck2"] * 3
    band(d, "ha", H, HN, [1.1, 1.05, 1.0, 0.95, 0.9, 0.88], 0.3, ("g", "gl"), HJ, 0.14)
    for i in range(2, 6):                                        # Zacken am Nacken
        m, t = vlerp(H[i], H[i + 1], 0.5), norm(vsub(H[i + 1], H[i]))
        b = vadd(m, vmul(HN[i], -0.26))
        blade(d, f"zn{i}", b, vadd(b, vadd(vmul(HN[i], -0.62), vmul(t, -0.35))), 0.66, (0, 1, 0), 0.16, "bd", HJ[i])
    k = dhead(d, vadd(H[-1], (0.0, 0, -0.25)), pitch(3), 1.42, parent="Neck2", jaw_open=14, skull=(0.92, 0.86, 0.66), snout=(1.0, 0.54, 0.34), bridge=0.72, taper=0.74,
              nose="bump", brow=16, eye=1.15, upper=2, lower=1, fang=1.4, cheek=False, top="gl", lip="bd", under="b")
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, 0.86, 1.25, 0.36)
    # Drehhorn auf der Stirn
    a = k.p((0.36, 0, 0.6))
    d.joint("Horn", "Head", a)
    d.add("hf", "box", (0.62, 0.62, 0.3), a, rot_to_dir(k.dir((0.8, 0, 0.62))), "gd", "Horn")
    bohrer(d, "dh", a, k.dir((0.8, 0, 0.62)), 3.5, 0.5, 8, ("bd", "b"), "Horn")
    for sd, s in SIDES:                                          # Bandschleifen als Ohren
        k.blade(f"oa{sd}", (-0.12, s * 0.4, 0.5), (-1.05, s * 0.95, 0.95), 0.5, (0.2, s * -0.5, 1), 0.13, "gl")
        k.blade(f"ob{sd}", (-0.14, s * 0.42, 0.3), (-0.95, s * 0.95, 0.12), 0.42, (0.2, 0, 1), 0.13, "bd")
        # kleine Klauenarme an der Brust
        q = H[3]
        j = d.joint(f"Arm{sd}", "Neck", vadd(q, (0, 0.4 * s, 0)))
        A, B, C = (vadd(q, (x, y * s, z)) for x, y, z in ((-0.05, 0.45, 0.0), (0.25, 0.85, -0.6), (0.95, 0.85, -0.45)))
        d.beam(f"ar{sd}", A, B, 0.36, 0.4, "gl", j, extend=0.14, up=(1, 0, 0))
        d.beam(f"af{sd}", B, C, 0.34, 0.32, "gd", j, extend=0.14)
        for t in (-1, 0, 1):
            d.spike(f"ac{sd}{t + 1}", 0.17, 0.42, vadd(C, (0.08, 0.13 * t, 0)), (1, 0.25 * t, -0.35), "w", j)
        # Bandflügel: zwei Paare, je ein gewelltes Band mit Schwalbenschwanz
        for w, (i, L, wd, nm) in enumerate(((24, 1.0, 1.5, ("Wing", "WingTip")), (16, 0.85, 1.25, ("Wing2", "WingTip2")))):
            o = (P[i][0] + 0.1, 0.42, ax + R[i] * 0.86)
            Y = smooth([vadd(o, vmul(p, L)) for p in ((0, 0, 0), (0.05, 0.9, 1.3), (-0.45, 1.9, 1.45), (-0.8, 2.7, 2.7), (-1.5, 3.7, 2.9))], 4)
            jw, jt = nm[0] + sd, nm[1] + sd
            d.joint(jw, "Body" if w == 0 else "Tail1", mirror(o, s)), d.joint(jt, jw, mirror(Y[2], s))
            ch = norm((-0.86, 0.1, -0.42))
            NN = [mirror(norm(cross(ch, vsub(Y[q + 1], Y[q]))), s) for q in range(4)]
            Z = [mirror(p, s) for p in Y]
            band(d, f"w{w}{sd}", Z, NN, [wd * f for f in (0.8, 1.0, 1.0, 0.95)], 0.09, ("gl", "g") if w == 0 else ("gd", "gl"), [jw, jw, jt, jt], 0.1)
            t, c = norm(vsub(Z[4], Z[3])), mirror(ch, s)
            for q in (-1, 1):
                r0 = vadd(Z[4], vmul(c, q * wd * 0.235))
                blade(d, f"t{w}{sd}{q + 1}", vsub(r0, vmul(t, 0.05)), vadd(r0, vadd(vmul(t, 0.95 * L), vmul(c, q * 0.2))), wd * 0.47, NN[3], 0.15, "bd", jt)
    # Bohrspitze hinten
    a = (P[0][0] + 0.35, 0, ax)
    d.joint("Drill", "Tail4", a)
    bohrer(d, "ds", a, (-1, 0, 0), 2.9, 1.0, 6, ("bd", "b"), "Drill")
    return finish(d, never=("sp", "ha", "w", "t", "dh", "ds", "hf", "hau", "hav", "haw", "hsk", "hsn", "hbw", "ar", "af"))

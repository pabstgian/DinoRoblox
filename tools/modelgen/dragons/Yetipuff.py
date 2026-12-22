"""Yetipuff – Hybrid Yetidrake + Frostling, Epic. Riesiger Flauschball, der breit dasitzt und die langen Arme zum Drücken öffnet.

Erkennungsmerkmal: Fell aus grossen geordneten Zotteln in drei Stufen (hell, zartlila, dunkler), daraus schauen das blaue Gesicht,
blaue Hände und kurze Füsse. Zwei goldene Knubbelhörner, kleine blaue Hautflügel oben am Rücken, dicker Bommel am Schwanz.
Gelenke: Neck, Wing/WingTip, ArmUpper/ArmLower/Hand, LegUpper/LegLower/Foot, Tail1..2.
"""
from dragons._bausteine import *

PAL = palette(
    (0.83, 0.72, 0.98),            # g   Zartlila
    light=(0.95, 0.90, 1.0),       # gl  helles Lila
    dark=(0.66, 0.52, 0.90),       # gd  Lila Schatten
    darker=(0.16, 0.24, 0.60),     # gdd Dunkelblau
    belly=(0.36, 0.66, 1.0),       # b   Blau (Haut)
    belly_dark=(1.0, 0.78, 0.26),  # bd  Gold
    mouth=(1.0, 0.46, 0.58),
    mouth_dark=(0.20, 0.44, 0.88), # pd  Blau (Flughaut, Finger)
    eye=(0.55, 1.0, 1.0),          # am  Eislicht
)

def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13, n="a"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"{n}u{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"{n}v{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"{n}w{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")

def zotteln(d, pre, C, R, rows, j, skip=None):
    """Schindelreihen auf einem Ellipsoid (C, R): rows = (Breitengrad, Anzahl, Breite, Länge, Farbe, Versatz)."""
    for r, (ph, n, w, L, role, off) in enumerate(rows):
        for i in range(n):
            a = math.radians(360 * (i + off) / n)
            p = math.radians(ph)
            u = (math.cos(p) * math.cos(a), math.cos(p) * math.sin(a), math.sin(p))
            if skip and skip(r, u):
                continue
            nn = norm(tuple(u[q] / R[q] for q in range(3)))
            c = vadd(vadd(C, tuple(u[q] * R[q] for q in range(3))), vmul(nn, (-0.42, -0.24, 0)[r]))   # tiefere Stufen stechen oben nicht durch
            dn = norm(vsub(vmul(nn, nn[2]), (0, 0, 1)))
            nn, dn = norm(vadd(nn, vmul(dn, -0.3))), norm(vadd(dn, vmul(nn, 0.3)))
            blade(d, f"{pre}{r}{i}", vadd(c, vmul(dn, -L * 0.4)), vadd(c, vmul(dn, L * 0.72)), w, nn, 0.42 - 0.04 * (i % 2), role, j)


def build():
    d = Dino("Yetipuff", PAL, "Raptor", 0.6)
    C, R = (0, 0, 3.0), (2.5, 2.75, 2.7)
    d.joint("Body", "Root", C)
    ball(d, "bk", C, 1.0, "g", stretch=(R[0] * 0.84, R[1] * 0.84, R[2] * 0.8), simple=True)
    zotteln(d, "zo", C, R, ((-22, 10, 2.2, 1.9, "gd", 0.5), (10, 10, 2.15, 2.0, "g", 0.0), (40, 8, 2.35, 1.9, "gl", 0.5)), "Body")
    # Hals und Kopf mit Kragen
    d.joint("Neck", "Body", (0.7, 0, 5.0))
    d.beam("ne0", (0.4, 0, 4.7), (1.0, 0, 5.9), 1.6, 1.6, "gl", "Neck", extend=0.2)
    d.beam("ne1", (0.9, 0, 5.7), (1.4, 0, 6.6), 1.15, 1.15, "b", "Neck", extend=0.2)
    k = dhead(d, (1.4, 0, 6.35), pitch(-2), 1.75, parent="Neck", jaw_open=15, skull=(1.0, 1.05, 0.78), snout=(0.82, 0.68, 0.4), bridge=0.7, taper=0.84,
              nose="bump", brow=8, eye=1.3, upper=2, lower=1, fang=1.5, cheek=False, main="b", top="gl", lip="gl", under="gl", socket="gdd")
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    for p in d.parts:
        if p.name[:3] == "hno" and p.role == "gl":
            p.role = "gdd"
    eyes(d, k, 1.05, 1.5, 0.42, pw=0.16)
    for sd, s in SIDES:
        for i, (z, y, x, w, r) in enumerate(((0.72, 0.62, -0.95, 0.52, "gl"), (0.34, 1.12, -0.85, 0.56, "g"), (-0.1, 0.95, -0.75, 0.5, "gd"))):   # Backenfell
            k.blade(f"bf{sd}{i}", (-0.12, s * 0.42, 0.62 - 0.27 * i), (x, s * y, z - 0.12), w, (0.6, 0.2 * s, 1 if i == 0 else 0.45), 0.2, r)
        a, m = k.p((-0.05, s * 0.34, 0.72)), k.p((-0.12, s * 0.62, 1.12))
        d.beam(f"ho{sd}", a, m, 0.46, 0.46, "bd", "Head", extend=0.1)
        d.box(f"hk{sd}", (0.68, 0.68, 0.68), k.p((-0.13, s * 0.68, 1.22)), "bd", "Head", rot=rot(roll(-30 * s), pitch(20)))
    # Brustlatz
    for i, (z, x, w, L, r) in enumerate(((4.75, 2.0, 1.7, 1.5, "gl"),)):
        blade(d, f"br{i}", (x, 0, z), (x + 0.75, 0, z - L), w, norm((1, 0, 0.45)), 0.4, r)
    # lange Arme, weit offen
    for sd, s in SIDES:
        A, B, H = mirror((0.7, 2.0, 4.1), s), mirror((1.8, 3.9, 2.9), s), mirror((3.9, 3.7, 3.3), s)
        ju, jl, jh = f"ArmUpper{sd}", f"ArmLower{sd}", f"Hand{sd}"
        d.joint(ju, "Body", A), d.joint(jl, ju, B), d.joint(jh, jl, H)
        d.beam(f"aa{sd}", A, B, 1.15, 1.2, "g", ju, extend=0.25)
        d.beam(f"ab{sd}", B, H, 1.0, 1.0, "gl", jl, extend=0.25)
        v = norm(vsub(H, B))
        for i, o in enumerate(((0, 0, -1),)):          # Fellzotteln am Unterarm
            blade(d, f"az{sd}{i}", vadd(vlerp(B, H, 0.45), vmul(o, 0.42)), vadd(vlerp(B, H, 0.2), vmul(o, 1.3)), 1.5, norm(cross(v, o)), 0.36, "g" if i else "gd", jl)
        h2 = vadd(H, vadd(vmul(v, 0.75), (0, -0.25 * s, 0.05)))
        d.beam(f"ah{sd}", H, h2, 1.15, 0.62, "b", jh, extend=0.2)
        for t in range(3):
            q = t - 1
            b = vadd(h2, (0.05, 0.36 * q, 0))
            e = vadd(b, (0.5, 0.16 * q - 0.12 * s, 0.05))
            d.beam(f"af{sd}{t}", b, e, 0.34, 0.36, "pd", jh, extend=0.1)
            d.spike(f"ac{sd}{t}", 0.26, 0.42, e, (1, -0.2 * s, -0.25), "w", jh)
    # kurze Beine, Sohlen nach vorne
        H, K, F = mirror((1.0, 1.15, 0.95), s), mirror((2.2, 1.5, 0.75), s), mirror((3.0, 1.65, 0.7), s)
        ju, jl, jf = f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
        d.beam(f"la{sd}", H, K, 1.35, 1.35, "g", ju, extend=0.1)
        d.beam(f"lb{sd}", K, F, 1.0, 1.0, "gl", jl, extend=0.2)
        d.box(f"lf{sd}", (0.55, 1.2, 1.3), vadd(F, (0.3, 0, 0.12)), "b", jf, rot=pitch(12))
        d.box(f"ls{sd}", (0.12, 0.62, 0.6), vadd(F, (0.6, 0, 0.0)), "pd", jf, rot=pitch(12))
        for t in range(3):
            d.spike(f"lc{sd}{t}", 0.28, 0.44, vadd(F, (0.5, 0.38 * (t - 1), 0.72)), (0.7, 0, 0.8), "w", jf)
    # Schwanz mit Bommel
    d.joint("Tail1", "Body", (-2.0, 0, 1.4)), d.joint("Tail2", "Tail1", (-3.5, 0, 1.0))
    d.beam("ta0", (-1.8, 0, 1.5), (-3.5, 0, 1.0), 1.0, 1.0, "g", "Tail1", extend=0.1)
    d.beam("ta1", (-3.4, 0, 1.0), (-4.6, 0, 1.55), 0.76, 0.76, "gd", "Tail2", extend=0.15)
    B0 = (-5.3, 0, 2.0)
    ball(d, "bm", B0, 1.05, "gl", "Tail2")
    for i, a in enumerate((36, 108, 180, 252, 324)):
        o = (math.cos(math.radians(a)) * -1, 0, math.sin(math.radians(a)))
        blade(d, f"bz{i}", vadd(B0, vmul(o, 0.6)), vadd(B0, vmul(o, 1.7)), 1.3, (0, 1, 0), 0.9 - 0.12 * i, "g" if i % 2 else "gl", "Tail2")
    # kleine Hautflügel oben am Rücken
    nr = norm((0.72, 0.55, 0.2))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    Sh, W = (-0.7, 0.9, 5.2), (-1.0, 2.1, 6.7)
    T = [vadd(W, vmul(fit(v), L)) for v, L in (((-0.1, 0.5, 1.0), 2.7), ((-0.6, 0.9, 0.35), 3.1), ((-0.7, 0.8, -0.45), 2.7))]
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(Sh), M(W), 0.46, 0.46, "b", jw, extend=0.25)
        d.spike(f"wc{sd}", 0.34, 0.75, M(W), M((0.6, -0.2, 0.9)), "bd", jt)
        for i, t in enumerate(T):
            d.beam(f"wf{sd}{i}", M(W), M(t), 0.26, 0.26, "b", jt, up=M(nr), extend=0.1)
        for i in range(2):
            a, b = vlerp(W, T[i], 0.92), vlerp(W, T[i + 1], 0.92)
            m = vlerp(vlerp(a, b, 0.5), W, 0.2)
            tri(d, f"wm{sd}{i}", M(W), M(a), M(m), 0.1, "pd", jt)
            tri(d, f"wn{sd}{i}", M(W), M(m), M(b), 0.12, "pd", jt)
        tri(d, f"wo{sd}", M(W), M(vlerp(W, T[2], 0.92)), M(vadd(Sh, (-0.3, 0, -0.3))), 0.1, "pd", jw)
    return finish(d, neon=("am",), never=("hau", "hsk", "hsn", "hbw", "w", "zo", "bk", "ne", "aa", "ab", "ah", "la", "lb", "lf", "bm", "ta", "ho", "hk", "br"))

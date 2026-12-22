"""Glimprism – Hybrid Prismwing + Glimdrake, Epic. Libellen-Drache, schwebt schräg in der Luft.

Erkennungsmerkmal: langer dünner, gerader Hinterleib aus sieben leuchtenden Glasringen in Regenbogenfarben, am Ende ein dreikantiges
Prisma. Vier lange schmale Glasflügel, zwei feine Kristallfühler, jedes Körperstück hat eine andere Regenbogenfarbe.
Gelenke: Neck, Wing/WingTip (vorne), Wing2L/R (hinten), Leg L/R, Arm L/R, Tail1..4, Prism.
"""
from dragons._bausteine import *

PAL = palette(
    (0.93, 0.96, 1.0),             # g   Glasweiss
    light=(0.30, 0.90, 0.48),      # gl  Grün
    dark=(0.20, 0.52, 1.0),        # gd  Blau
    darker=(0.45, 0.24, 0.90),     # gdd Violett
    belly=(1.0, 0.58, 0.18),       # b   Orange
    belly_dark=(1.0, 0.86, 0.22),  # bd  Gelb
    mouth=(1.0, 0.30, 0.42),       # p   Rot
    mouth_dark=(0.70, 0.90, 1.0),  # pd  Flügelglas
    teeth=(1.0, 1.0, 1.0),
    eye=(0.20, 0.92, 0.95),        # am  Cyan
)
BOW = ("p", "b", "bd", "gl", "am", "gd", "gdd")

def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13, n="a"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"{n}u{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"{n}v{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"{n}w{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")

def fluegel(d, n, sd, s, S0, u, v, L, W, j1, j2, edge, lift):
    """Libellenflügel: lang und schmal, zur Spitze breiter und gerundet. u = Längsrichtung, v = Tiefe (nach hinten)."""
    u = norm(u)
    v = norm(vsub(v, vmul(u, dot(u, v))))
    nr = norm(cross(u, v))
    P = lambda a, b: mirror(vadd(S0, vadd(vadd(vmul(u, a * L), vmul(v, b * W)), vmul(nr, lift))), s)  # noqa: E731
    N = mirror(nr, s)
    A, B, C = P(0.0, 0.05), P(0.36, 0), P(0.8, 0)
    A2, B2, C2, T = P(0.02, 0.3), P(0.36, 0.86), P(0.8, 1.0), P(1.0, 0.42)
    tri(d, f"{n}a{sd}", A, B, B2, 0.1, "pd", j1)
    tri(d, f"{n}b{sd}", A, B2, A2, 0.1, "pd", j1)
    tri(d, f"{n}c{sd}", B, C, C2, 0.1, "pd", j2)
    tri(d, f"{n}d{sd}", B, C2, B2, 0.1, "pd", j2)
    tri(d, f"{n}e{sd}", C, C2, T, 0.1, "pd", j2)
    for i, (a, b, w) in enumerate(((A, B, 0.26), (B, C, 0.22), (C, T, 0.18))):
        d.beam(f"{n}v{sd}{i}", a, b, w, w, edge, j1 if i == 0 else j2, up=N, extend=0.08)
    d.beam(f"{n}h{sd}0", A2, B2, 0.13, 0.15, edge, j1, up=N, extend=0.06)
    d.beam(f"{n}h{sd}1", B2, C2, 0.13, 0.15, edge, j2, up=N, extend=0.06)
    d.beam(f"{n}h{sd}2", C2, T, 0.13, 0.15, edge, j2, up=N, extend=0.06)
    d.beam(f"{n}q{sd}", P(0.36, 0), P(0.36, 0.86), 0.12, 0.14, edge, j2, up=N)
    d.beam(f"{n}r{sd}", P(0.6, 0), P(0.6, 0.93), 0.12, 0.14, edge, j2, up=N)
    plate(d, f"{n}m{sd}", P(0.66, 0.14), P(0.8, 0.14), W * 0.26, 0.24, N, edge, j2)


def build():
    d = Dino("Glimprism", PAL, "Pterosaur", 0.53)
    ax = norm((1, 0, 0.42))                                      # Körperachse: vorne hoch
    up = norm(cross(ax, (0, 1, 0)))
    up = up if up[2] > 0 else vmul(up, -1)
    O = (0, 0, 4.6)
    X = lambda a, z=0.0, y=0.0: vadd(vadd(vadd(O, vmul(ax, a)), vmul(up, z)), (0, y, 0))  # noqa: E731
    Rm = cols(ax, cross(up, ax), up)
    d.joint("Body", "Root", O)
    # Brust: kräftig und rund, Glasweiss mit Farbkragen
    for i, (a, L, w, h, r) in enumerate(((0.0, 2.3, 1.1, 1.3, "g"), (0.0, 1.9, 1.5, 0.9, "g"), (0.75, 0.42, 1.62, 1.5, "b"), (-0.1, 0.42, 1.68, 1.56, "bd"), (-0.95, 0.5, 1.2, 1.2, "gl"))):
        d.add(f"bo{i}", "box", (L, w, h), X(a), Rm, r)
    d.add("bp", "box", (1.5, 0.8, 0.9), X(0.25, 0.42), Rm, "g")
    # Hinterleib: sieben Glasringe
    j = "Body"
    for i in range(7):
        a = -1.45 - 0.98 * i
        w = 1.12 - 0.08 * i
        if i % 2 == 0:
            nm = f"Tail{i // 2 + 1}"
            d.joint(nm, j, X(a + 0.45))
            j = nm
        d.add(f"ga{i}", "box", (0.62, w, w * 0.62), X(a), Rm, BOW[i], j)
        d.add(f"gb{i}", "box", (0.58, w * 0.62, w), X(a), Rm, BOW[i], j)
        d.add(f"gc{i}", "box", (0.5, w * 0.6, w * 0.6), X(a - 0.49), Rm, "g", j)
    # Prisma: dreikantig, drei Farbscheiben
    d.joint("Prism", j, X(-8.1))
    for i, (y, r) in enumerate(((-0.34, "p"), (0.0, "bd"), (0.34, "am"))):
        A, B, C = X(-8.0, 0.0, y), X(-9.7, 1.2, y), X(-9.7, -1.2, y)
        tri(d, f"pr{i}", A, B, C, 0.345, r, "Prism")
    # Hals und Kopf
    d.joint("Neck", "Body", X(1.0, 0.1))
    n0, n1, n2 = X(0.95, 0.15), vadd(X(1.75, 0.42), (0, 0, 0.15)), vadd(X(2.35, 0.85), (0, 0, 0.3))
    d.beam("ne0", n0, n1, 0.95, 0.95, "gd", "Neck", extend=0.3)
    d.beam("ne1", n1, n2, 0.8, 0.8, "gdd", "Neck", extend=0.3)
    k = dhead(d, vadd(n2, (0.1, 0, -0.2)), pitch(-2), 1.45, parent="Neck", jaw_open=14, skull=(0.9, 0.94, 0.7), snout=(1.0, 0.5, 0.32), bridge=0.75, taper=0.7,
              nose="bump", brow=12, eye=1.3, upper=2, lower=1, fang=1.3, cheek=False, top="gdd", lip="p", under="b")
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, 0.94, 1.6, 0.38, pw=0.14)
    for sd, s in SIDES:                                          # Kristallfühler
        P = [k.p(p) for p in ((0.1, 0.24 * s, 0.6), (0.05, 0.5 * s, 1.5), (0.55, 0.85 * s, 2.35))]
        d.beam(f"fa{sd}0", P[0], P[1], 0.17, 0.17, "gdd", "Head", extend=0.06)
        d.beam(f"fa{sd}1", P[1], P[2], 0.14, 0.14, "gd", "Head", extend=0.06)
        crystal(d, f"fk{sd}", vlerp(P[1], P[2], 0.92), vsub(P[2], P[1]), 0.95, 0.32, "am", "Head", tip_role="gl")
        k.blade(f"oh{sd}", (-0.15, s * 0.42, 0.36), (-0.95, s * 0.8, 0.5), 0.42, (0.3, 0, 1), 0.12, "gd")
    # vier Libellenflügel
    for sd, s in SIDES:
        A, B = X(0.65, 0.6, 0.35), X(-0.35, 0.55, 0.38)
        jw, jt, j2 = f"Wing{sd}", f"WingTip{sd}", f"Wing2{sd}"
        nr = norm((0.7, 0.55, 0.25))
        fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
        u1, u2 = fit((-0.1, 0.72, 0.9)), fit((-0.8, 0.8, 0.1))
        v1, v2 = (norm(cross(nr, u)) for u in (u1, u2))
        v1, v2 = (v if v[2] < 0 else vmul(v, -1) for v in (v1, v2))
        d.joint(jw, "Body", mirror(A, s)), d.joint(jt, jw, mirror(vadd(A, vmul(norm(u1), 2.4)), s)), d.joint(j2, "Body", mirror(B, s))
        fluegel(d, "wo", sd, s, A, u1, v1, 6.8, 1.55, jw, jt, "gdd", 0.0)
        fluegel(d, "wu", sd, s, B, u2, v2, 6.2, 1.5, j2, j2, "gd", -0.12)
        # feine Beine, angezogen
        for nm, H, K, F, r in (("Arm", X(0.7, -0.55, 0.5), X(1.3, -1.35, 0.85), X(2.1, -1.25, 0.6), "b"), ("Leg", X(-0.3, -0.55, 0.45), X(0.1, -1.55, 0.85), X(-0.55, -2.2, 0.75), "gl")):
            H, K, F = (mirror(p, s) for p in (H, K, F))
            jl = d.joint(f"{nm}{sd}", "Body", H)
            d.beam(f"{nm[0].lower()}a{sd}", H, K, 0.34, 0.4, "g", jl, extend=0.12)
            d.beam(f"{nm[0].lower()}b{sd}", K, F, 0.26, 0.28, r, jl, extend=0.1)
            v = norm(vsub(F, K))
            for t in (-1, 1):
                d.spike(f"{nm[0].lower()}c{sd}{t + 1}", 0.17, 0.42, vadd(F, (0, 0.09 * t, 0)), vadd(v, (0, 0.3 * t, 0)), "gdd", jl)
    for p in d.parts:                                            # Glas leuchtet
        if p.role == "pd" and p.name[0] == "w":
            p.material = "Neon"
    return finish(d, neon_names=("ga", "gb", "pr"), never=("hau", "hsk", "hsn", "w", "ga", "gb", "gc", "pr", "fa", "fk"))

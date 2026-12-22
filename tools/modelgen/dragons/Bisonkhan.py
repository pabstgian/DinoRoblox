"""Bisonkhan – Hybrid Cornukhan + Lambflare, Mythic. Bison-Drache: riesiger Buckel, Kopf tief, schmale Hüfte.

Erkennungsmerkmal: gewaltiger Buckel aus cremefarbener Wolle, in Reihen geordnet wie Dachschindeln, dazwischen Glutfunken. Weite
Halbmond-Hörner mit Goldkappen, Kinnbart, nach hinten gelegte goldbraune Flügel mit dunklem Rand, Fackel am Schwanz.
Gelenke: Neck, Neck2, Hump, Wing/WingTip, Leg*/Front*, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.56, 0.33, 0.22),            # g   Schokobraun
    light=(0.96, 0.64, 0.22),      # gl  Goldbraun (Flughaut)
    dark=(0.40, 0.21, 0.16),       # gd  Zartbitter
    darker=(0.24, 0.13, 0.13),     # gdd dunkler Rand
    belly=(1.0, 0.92, 0.76),       # b   Cremewolle
    belly_dark=(1.0, 0.76, 0.20),  # bd  Gold
    mouth=(0.96, 0.44, 0.38),
    teeth=(1.0, 0.98, 0.92),       # w   Wolle hell, Krallen
    eye=(1.0, 0.52, 0.08),         # am  Glut
)


def eyes(d, k, W, e=1.2, z=0.36, pw=0.13):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.075 - 0.045 * e), z), "k")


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


def fit(v, n):
    """Richtung v in die Ebene mit Normale n legen."""
    return norm(vsub(v, vmul(n, dot(v, n))))


def ferse(d):
    """Ferse minimal schmaler: kein Flackern gegen den Lauf."""
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)


def build():
    d = Dino("Bisonkhan", PAL, "Ceratopsian", 0.62)
    Q = [(-7.0, 0, 4.4, 0.34, 0.34), (-6.2, 0, 3.0, 0.46, 0.46), (-5.0, 0, 2.7, 0.66, 0.66), (-3.7, 0, 3.05, 0.98, 1.0), (-2.4, 0, 3.4, 1.35, 1.55), (-1.0, 0, 3.7, 1.5, 1.8),
         (0.7, 0, 4.1, 2.35, 2.7), (2.2, 0, 3.8, 1.7, 1.9), (3.2, 0, 3.35, 1.25, 1.4), (3.9, 0, 3.1, 1.1, 1.2)]
    S = leib(d, Q, 13, 4, 7, bevel=1.32, tails=4, necks=2, ring=None, fin="gdd", fin_h=0.4, belly=None)
    d.remove(lambda p: p.name in ("rb7", "rb8", "hsktop"))
    d.remove(lambda p: p.name[:2] == "sf" and int(p.name[2:-1]) not in (3, 5))
    k = dhead(d, (4.0, 0, 2.75), pitch(-10), 1.75, parent=S[-1]["j"], jaw_open=13, skull=(1.0, 0.98, 0.72), snout=(1.0, 0.64, 0.42), bridge=0.66, taper=0.8,
              nose="bump", brow=20, eye=1.1, upper=2, lower=1, fang=1.3, cheek=False, top="gd", lip="gdd", under="b", jaw=(0.94, 0.22))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, 0.98, 1.3, 0.38, 0.12)
    # Halbmond-Hörner: seitlich weit heraus, dann nach oben und innen
    for sd, s in SIDES:
        H = smooth([k.p((-0.05, s * 0.36, 0.62)), k.p((-0.02, s * 1.15, 0.62)), k.p((0.1, s * 1.75, 1.0)), k.p((0.2, s * 1.85, 1.65)), k.p((0.18, s * 1.5, 2.2))], 6)
        for i in range(6):
            w = 0.72 - 0.085 * i
            d.beam(f"bh{sd}{i}", H[i], H[i + 1], w, w, "gdd" if i < 4 else "bd", "Head", up=(1, 0, 0), extend=0.16)
        d.beam(f"br{sd}", vlerp(H[1], H[2], 0.2), vlerp(H[1], H[2], 0.6), 0.8, 0.8, "bd", "Head", up=(1, 0, 0))
        d.spike(f"bt{sd}", 0.26, 0.6, H[6], vsub(H[6], H[5]), "bd", "Head")
        k.blade(f"oh{sd}", (-0.15, s * 0.46, 0.4), (-0.4, s * 1.1, 0.2), 0.36, (0.5, 0, 1), 0.12, "gd")
    # Stirnlocke und Kinnbart
    for i, (y, L) in enumerate(((0, 0.8),)):
        k.blade(f"fl{i}", (0.05, y, 0.84), (0.05 + L, y * 0.8, 0.86 - 0.12 * L), 0.7, (0.1, 0, 1), 0.2 - 0.03 * (i > 0), "b" if i == 0 else "w")
    k.blade("kb0", (0.62, 0, -0.18), (0.3, 0, -1.15), 0.85, (0, 1, 0), 0.4, "b", jaw=True)
    k.blade("kb1", (0.66, 0, -0.16), (0.42, 0, -0.95), 0.6, (1, 0, 0.2), 0.36, "w", jaw=True)
    # Wollbuckel: Schindelreihen auf einem Ellipsoid
    C, R = (0.45, 0, 4.55), (2.4, 1.8, 3.0)
    d.joint("Hump", "Body", C)
    ball(d, "hk", C, 1.0, "b", "Hump", stretch=(R[0] * 0.86, R[1] * 0.86, R[2] * 0.86), simple=True)
    for r, (ph, n, w, hh) in enumerate(((-12, 8, 1.8, 1.5), (17, 9, 1.65, 1.6), (45, 7, 1.6, 1.65), (74, 4, 1.4, 1.5))):
        for i in range(n):
            a = math.radians(360 * (i + 0.5 * (r % 2)) / n)
            p = math.radians(ph)
            u = (math.cos(p) * math.cos(a), math.cos(p) * math.sin(a), math.sin(p))
            c = vadd(C, (u[0] * R[0], u[1] * R[1], u[2] * R[2]))
            nn = norm((u[0] / R[0], u[1] / R[1], u[2] / R[2]))
            dn = norm(vsub(vmul(nn, nn[2]), (0, 0, 1)))
            nn, dn = norm(vadd(nn, vmul(dn, -0.28))), norm(vadd(dn, vmul(nn, 0.28)))     # unten abstehend
            role = "b" if (i + r) % 2 else "w"
            blade(d, f"wo{r}{i}", vadd(c, vmul(dn, -hh * 0.45)), vadd(c, vmul(dn, hh * 0.75)), w * 1.25, nn, 0.34, role, "Hump")
            if r in (1, 2) and i % 2 == 0:
                gem(d, f"fu{r}{i}", vadd(vadd(c, vmul(dn, hh * 0.34)), vmul(nn, 0.12)), dn, nn, 0.44, 0.34, "am", "Hump")
    # Flügel: gross, nach hinten gelegt, dunkler Rand
    nr = norm((0.5, 0.78, 0.38))
    f = lambda v: fit(v, nr)  # noqa: E731
    Sh, E, W = (-0.4, 1.3, 5.6), (-1.5, 2.5, 7.2), (-0.7, 3.3, 8.6)
    dirs = [f((-0.62, 0.1, 0.8)), f((-0.98, 0.32, 0.2)), f((-1, 0.5, -0.36)), f((-0.52, 0.35, -0.9))]
    LN = (4.8, 5.9, 5.5, 4.1)
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        M = lambda p: mirror(p, s)  # noqa: E731
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(vadd(Sh, (0.2, -0.4, -0.5))), M(E), 0.6, 0.6, "gd", jw, extend=0.2)
        d.beam(f"wb{sd}", M(E), M(W), 0.48, 0.48, "gd", jw, extend=0.2)
        d.box(f"wk{sd}", (0.6,) * 3, M(W), "bd", jt, rot=rot(roll(45), pitch(35)))
        d.spike(f"wc{sd}", 0.34, 0.9, M(W), M((0.7, 0.2, 0.9)), "bd", jt)
        F = lambda i, t: vadd(W, vmul(dirs[i], LN[i] * t))  # noqa: E731
        for i in range(4):
            d.beam(f"wf{sd}{i}", M(W), M(F(i, 1.0)), 0.24, 0.24, "gd", jt, extend=0.1, up=M(nr))
        for i in range(3):
            tri(d, f"wm{sd}{i}", M(W), M(F(i, 0.72)), M(F(i + 1, 0.72)), 0.1, "gl", jt)
            m = vlerp(F(i, 0.72), F(i + 1, 0.72), 0.52)
            tri(d, f"wn{sd}{i}", M(F(i, 0.7)), M(F(i, 0.98)), M(m), 0.13, "gdd", jt)
            tri(d, f"wo_{sd}{i}", M(F(i + 1, 0.72)), M(F(i + 1, 0.98)), M(vlerp(m, F(i, 0.72), 0.1)), 0.15, "gdd", jt)
        R0 = (-2.6, 0.7, 4.2)
        tri(d, f"wr{sd}", M(W), M(F(3, 0.98)), M(E), 0.1, "gl", jw)
        tri(d, f"ws{sd}", M(E), M(F(3, 0.98)), M(R0), 0.1, "gl", jw)
        tri(d, f"wt{sd}", M(E), M(R0), M(Sh), 0.1, "gl", jw)
    # Beine: vorne wuchtig, hinten schlank
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-2.4, 0.66, 3.2), (-2.4, 0.85, 1.75), (-2.5, 0.92, 0.17), 0.98, dark="gdd", nail="bd", claw=0.34, toes=2)
        drake_leg(d, sd, s, (0.9, 1.15, 3.6), (0.95, 1.35, 1.9), (1.1, 1.4, 0.18), 1.2, ("FrontUpper", "FrontLower", "FrontFoot"), dark="gdd", nail="bd", claw=0.34, pre="v", front=True, toes=2)
        d.box(f"vr{sd}", (0.86, 0.86, 0.3), (1.02, 1.38 * s, 0.98), "bd", f"FrontLower{sd}")
    ferse(d)
    # Fackelschwanz: Goldring, Glutkern, Flammen
    e = Q[0][:3]
    v = norm(vsub(e, Q[1][:3]))
    d.add("fr", "box", (0.6, 0.6, 0.34), e, rot_to_dir(v), "bd", "Tail4")
    for i, (g, L, r) in enumerate(((0, 1.9, "am"), (30, 1.45, "gl"), (-30, 1.45, "gl"))):
        w = rotate_about(v, (0, 1, 0), g)
        blade(d, f"fa{i}", vadd(e, vmul(v, 0.1)), vadd(e, vmul(w, L)), 0.8, (0, 1, 0), 0.4 - 0.05 * i, r, "Tail4")
    blade(d, "fb0", vadd(e, vmul(v, 0.1)), vadd(e, vmul(v, 1.5)), 0.95, norm(cross(v, (0, 1, 0))), 0.3, "am", "Tail4")
    return finish(d, never=("hau", "hjw", "hjb", "lfo", "vfo", "lfe", "ltk", "vtk", "wo", "wm", "wn", "wo_", "wp", "wr", "ws", "wt", "wa", "wb", "sb", "bh", "lth", "lsh", "vth", "vsh", "hk", "fa"), keep=165)

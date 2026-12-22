"""Prismfenn – Hybrid Fenrimor + Prismwing, Legendary. Fuchs-Drache, sitzt schräg zur Seite und blickt über die Schulter.

Erkennungsmerkmal: fünf grosse Fuchsschwänze aus buntem Glas stehen als Rad hinter ihm. Spitze Glasohren mit Lichtkante, schmale
gesenkte Prismenflügel, zartrosa Schuppen mit weisser Brust.
Gelenke: Neck, Neck2, EarL/R, Wing/WingTip, Leg*/Front*, Tail1, Fan1..5 (die Schwänze, von links nach rechts).
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.76, 0.87),             # g   Zartrosa
    light=(0.42, 0.90, 1.0),       # gl  Glas Türkis
    dark=(0.95, 0.42, 0.66),       # gd  Kirschrosa
    darker=(0.42, 0.20, 0.46),     # gdd Beere
    belly=(1.0, 0.98, 1.0),        # b   Weiss
    belly_dark=(0.62, 0.48, 1.0),  # bd  Glas Violett
    mouth=(1.0, 0.52, 0.40),       # p   Glas Koralle
    mouth_dark=(0.72, 0.20, 0.36),
    eye=(1.0, 0.86, 0.36),         # am  Lichtstrahl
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


def build():
    d = Dino("Prismfenn", PAL, "Sauropod", 0.8)
    psi = 34.0
    R0 = yaw(psi)
    Y = lambda x, y, z: mvec(R0, (x, y, z))  # noqa: E731
    Q = [(-3.1, -0.75, 1.7, 0.7, 0.7), (*Y(-2.55, 0, 1.0), 1.0, 0.95), (*Y(-1.9, 0, 1.15), 1.35, 1.3), (*Y(-1.1, 0, 1.45), 1.65, 1.75), (*Y(-0.35, 0, 2.3), 1.3, 1.35), (*Y(0.25, 0, 3.35), 1.55, 1.55),
         (*Y(0.75, 0, 4.4), 1.0, 1.05), (*Y(0.95, 0, 5.4), 0.8, 0.86), (*vadd(Y(1.05, 0, 6.2), (0.25, -0.1, 0)), 0.72, 0.78)]
    S = leib(d, Q, 11, 3, 5, bevel=1.2, tails=1, necks=2, ring=None, fin="gd", fin_h=0.4, fin_every=2, belly="b")
    k = dhead(d, vadd(Q[-1][:3], (0.1, 0, -0.15)), rot(yaw(-6), pitch(-5)), 1.5, parent=S[-1]["j"], jaw_open=12, skull=(0.92, 0.9, 0.62), snout=(1.2, 0.46, 0.3), bridge=0.75,
              taper=0.58, nose="bump", brow=12, eye=1.2, upper=2, lower=1, fang=1.2, cheek=False, top="gd", lip="b", under="b", jaw=(0.94, 0.17))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, 0.9, 1.45, 0.34, 0.12)
    for sd, s in SIDES:                                          # Glasohren, weisse Wangen
        d.joint(f"Ear{sd}", "Head", k.p((-0.1, s * 0.3, 0.6)))
        n0 = len(d.parts)
        a, e = (-0.12, s * 0.33, 0.56), (-0.3, s * 0.74, 1.65)
        k.blade(f"oa{sd}", a, e, 0.72, (1, s * 0.35, 0.2), 0.16, "gl")
        k.blade(f"ob{sd}", (-0.06, s * 0.35, 0.6), (-0.2, s * 0.62, 1.28), 0.4, (1, s * 0.35, 0.2), 0.24, "gd")
        k.blade(f"oc{sd}", (-0.24, s * 0.36, 0.5), (-0.6, s * 0.62, 1.2), 0.6, (1, s * 0.35, 0.2), 0.14, "bd")
        for p in d.parts[n0:]:
            p.joint = f"Ear{sd}"
        for i, (z, L) in enumerate(((0.3, 0.8), (0.05, 0.62))):
            k.blade(f"wg{sd}{i}", (-0.05, s * 0.4, z), (-0.35 - 0.3 * L, s * (0.55 + L * 0.5), z - 0.25), 0.38, (0.4, s, 0.2), 0.14, "b")
    for p in d.parts:                                            # breite weisse Brust
        if p.name[:2] == "su" and int(p.name[2:]) >= 5:
            p.size = (p.size[0], p.size[1] * 1.28, p.size[2] * 1.9)
    # Hinterbeine untergeschlagen, Vorderbeine gerade
    for sd, s in SIDES:
        H, K, F = Y(-1.35, 0.8 * s, 1.5), Y(-0.45, 1.15 * s, 1.15), Y(-0.6, 1.2 * s, 0.2)
        ju, jl, jf = f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
        d.box(f"ke{sd}", (1.6, 0.72, 1.35), Y(-1.2, 0.92 * s, 1.15), "g", ju, rot=mmul(R0, pitch(14)))
        d.box(f"kf{sd}", (1.25, 0.84, 1.15), Y(-1.18, 0.92 * s, 1.15), "g", ju, rot=mmul(R0, pitch(59)))
        gem(d, f"kg{sd}", Y(-1.16, 1.36 * s, 1.2), (0, 0, 1), Y(0, s, 0), 0.72, 0.14, "gl", ju)
        d.beam(f"us{sd}", K, F, 0.5, 0.5, "g", jl, up=(1, 0, 0), extend=0.15)
        d.box(f"fu{sd}", (1.15, 0.6, 0.34), vadd(F, Y(0.32, 0, 0)), "gd", jf, rot=R0)
        for i in range(3):
            d.spike(f"fc{sd}{i}", 0.18, 0.4, vadd(F, Y(0.85, (i - 1) * 0.19, -0.05)), Y(1, 0, -0.12), "gdd", jf)
        H, K, F = Y(0.45, 0.55 * s, 2.9), Y(0.6, 0.66 * s, 1.55), Y(0.95, 0.62 * s, 0.24)
        ju, jl, jf = f"FrontUpper{sd}", f"FrontLower{sd}", f"FrontFoot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
        d.beam(f"vt{sd}", vadd(H, (0, 0, 0.05)), K, 0.62, 0.84, "g", ju, up=Y(1, 0, 0), extend=0.1)
        d.beam(f"vu{sd}", K, F, 0.46, 0.52, "g", jl, up=Y(1, 0, 0), extend=0.2)
        d.beam(f"vb{sd}", vlerp(K, F, 0.62), vlerp(K, F, 0.95), 0.54, 0.6, "gd", jl, up=Y(1, 0, 0))
        d.box(f"vf{sd}", (0.78, 0.6, 0.34), vadd(F, Y(0.16, 0, -0.06)), "gd", jf, rot=R0)
        for i in range(3):
            d.spike(f"vc{sd}{i}", 0.18, 0.4, vadd(F, Y(0.5, (i - 1) * 0.19, -0.1)), Y(1, 0, -0.12), "gdd", jf)
    # schmale Prismenflügel, seitlich gesenkt
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        f = lambda p: vadd(mvec(yaw(psi * 0.25), mirror(p, s)), (0, 0, 0))  # noqa: E731
        Sh, W = f((0.1, 0.6, 3.8)), f((-0.35, 2.1, 4.55))
        d.joint(jw, "Body", Sh), d.joint(jt, jw, W)
        d.beam(f"wa{sd}", Sh, W, 0.38, 0.38, "g", jw, extend=0.35)
        d.box(f"wk{sd}", (0.5,) * 3, W, "am", jt, rot=rot(roll(45), pitch(35)))
        nr = norm(f((0.62, 0.45, 0.5)))
        for i, (v, L, w, r1, r2) in enumerate((((-0.35, 0.95, -0.12), 4.7, 1.0, "gl", "gd"), ((-0.55, 0.75, -0.5), 4.5, 1.0, "bd", "gl"), ((-0.7, 0.45, -0.85), 3.6, 0.95, "gd", "bd"))):
            v = fit(f(v), nr)
            a = vadd(W, vmul(nr, -0.08 * i))
            side = cross(nr, v)
            e, m = vadd(a, vmul(v, L)), vadd(a, vmul(v, L * 0.55))
            tri(d, f"wu{sd}{i}", a, e, vadd(m, vmul(side, w / 2)), 0.14, r1, jt)
            tri(d, f"wd{sd}{i}", a, e, vadd(m, vmul(side, -w / 2)), 0.14, r2, jt)
            plate(d, f"wn{sd}{i}", a, vadd(a, vmul(v, L * 0.9)), 0.1, 0.22, nr, "am", jt)
        tri(d, f"wr{sd}", Sh, W, vadd(vlerp(Sh, W, 0.35), f((-0.7, 0.2, -1.3))), 0.12, "gd", jw)
    # Schwanzwurzel und das Rad aus fünf Glasschwänzen
    c = vadd(Q[0][:3], (0, 0, 0.1))
    bk = (-1.0, 0.0, 0.0)
    sw = norm(cross((0, 0, 1), vmul(bk, -1)))
    for i in range(5):
        a = math.radians(76 - 38 * i)
        o = vadd(vmul(sw, math.sin(a)), (0, 0, math.cos(a) + 0.12))
        j = f"Fan{i + 1}"
        d.joint(j, "Tail1", c)
        r = ("gl", "bd", "gd", "am", "p")[i]
        L = 7.6 if i == 2 else 7.2 if i in (1, 3) else 6.2
        dirs = [norm(vadd(o, vmul(bk, 0.85))), norm(vadd(o, vmul(bk, 0.45))), norm(vadd(o, vmul(bk, 0.12))), norm(vadd(o, vmul(bk, -0.25)))]
        p = c
        for m, (v, l, w) in enumerate(zip(dirs, (0.22, 0.28, 0.26, 0.24), (0.7, 1.45, 2.05, 2.05))):
            e = vadd(p, vmul(v, L * l))
            nr = norm(cross(cross(v, vmul(bk, -1)), v))
            if m < 3:
                plate(d, f"fa{i}{m}", vadd(p, vmul(v, -0.06)), vadd(e, vmul(v, 0.06)), w, 0.42 + 0.04 * m, nr, r, j)
            else:
                blade(d, f"fb{i}", p, e, w, nr, 0.5, "b", j)
            if m in (1, 2):
                plate(d, f"fc{i}{m}", vadd(p, vmul(v, -0.02)), vadd(e, vmul(v, 0.02)), w * 0.3, 0.6 + 0.04 * m, nr, "b", j)
            p = e
    return finish(d, neon_names=("fa", "fb", "fc"), never=("hau", "lfo", "vfo", "lfe", "ltk", "vtk", "fa", "fb", "fc", "oa", "wu", "wd", "wa", "sb", "ke", "vt", "vu"))

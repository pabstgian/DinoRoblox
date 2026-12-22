"""Heliokite – Hybrid Helionox + Blazeglide (Feuer), Mythic, Grösse 8. Lebender Flugdrachen, dem keiner mehr die Schnur hält.

Erkennungsmerkmal: eine riesige Raute quer zum dünnen Leib mit lachendem Sonnengesicht und scharlachroten Ecken, dazu eine lange
Schnur mit sieben bunten Schleifen als Schwanz. Zwei gekreuzte Stäbe als Hörner, Beine im Flug nach hinten gestreckt.
Gelenke: Neck, Neck2, Wing/WingTip, LegUpper, ArmUpper, Tail1..7 (je Schleife eins).
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.98, 0.94),             # g   Weiss
    light=(1.0, 0.74, 0.22),       # gl  Goldgelb
    dark=(0.94, 0.16, 0.12),       # gd  Scharlach
    darker=(0.50, 0.06, 0.10),     # gdd Dunkelrot
    belly=(1.0, 0.80, 0.18),       # b   Sonnengelb
    belly_dark=(1.0, 0.50, 0.08),  # bd  Orange
    mouth=(0.95, 0.36, 0.34),
    eye=(1.0, 0.86, 0.16),         # am  Sonnenlicht
)


def prof(*st):
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def eyes(d, k, W, e=1.2, z=0.36):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.065 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def build():
    d = Dino("Heliokite", PAL, "Pterosaur", 0.65)
    P = smooth([(-3.0, 0, 4.0), (-1.7, 0, 4.05), (-0.3, 0, 4.2), (1.0, 0, 4.45), (2.0, 0, 4.95), (2.7, 0, 5.6), (3.5, 0, 5.95)], 10)
    S = serpent(d, P, prof((0, 0.4, 0.4), (0.18, 0.62, 0.6), (0.36, 0.56, 0.52), (0.56, 0.95, 0.92), (0.75, 0.62, 0.66), (1, 0.56, 0.6)), body=(0.12, 0.6), tails=1, necks=2,
                ring=None, fin="gd", fin_h=0.4, belly="b", extend=0.3)
    k = dhead(d, (3.55, 0, 5.78), pitch(-3), 1.4, parent=S[-1]["j"], jaw_open=17, skull=(0.92, 0.8, 0.62), snout=(1.05, 0.5, 0.32), bridge=0.72, taper=0.74,
              nose="bump", brow=14, eye=1.25, upper=3, lower=1, tooth=0.12, fang=1.3, cheek=False, top="gd", lip="b", under="b")
    d.remove(lambda p: p.name in ("hroof", "hju", "hbrt"))
    eyes(d, k, 0.8, 1.25, 0.35)
    for n, (sd, s) in enumerate(SIDES):                          # gekreuzte Stäbe
        a, b = k.p((-0.16 - 0.17 * n, s * 0.62, 0.3)), k.p((-0.5 - 0.17 * n, -s * 0.85, 1.4))
        d.beam(f"st{sd}", a, b, 0.2, 0.2, "bd", "Head")
        v = norm(vsub(b, a))
        d.beam(f"su{sd}x", vadd(b, vmul(v, -0.1)), vadd(b, vmul(v, 0.2)), 0.32, 0.32, "gd", "Head")
        d.beam(f"sv{sd}", vadd(a, vmul(v, -0.2)), vadd(a, vmul(v, 0.1)), 0.32, 0.32, "gd", "Head")
        k.blade(f"oh{sd}", (-0.2, s * 0.38, 0.22), (-0.9, s * 0.75, 0.05), 0.4, (0.3, 0, 1), 0.1, "gd")
    # Raute: Mast, Querholm, zwei Hälften mit halbem Sonnengesicht
    e, O = norm((0.14, 0, 0.99)), (0.3, 0, 6.35)
    T, B = vadd(O, vmul(e, 2.7)), vadd(O, vmul(e, -3.9))
    d.beam("ma", B, T, 0.22, 0.26, "bd", "Body", extend=0.3)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        K = (-2.9, 5.2, 6.5)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", (0.35, 0.3 * s, 4.7)), d.joint(jt, jw, M(vlerp(O, K, 0.55)))
        m1, m2 = vlerp(T, K, 0.55), vlerp(B, K, 0.55)
        n0 = norm(cross(vsub(K, O), e))
        n0 = n0 if n0[0] > 0 else vmul(n0, -1)
        n = M(n0)
        for i, (a, b, c, r, j) in enumerate(((T, m1, O, "g", jw), (O, m1, m2, "gl", jw), (O, m2, B, "g", jw), (m1, m2, K, "gd", jt))):
            tri(d, f"wm{sd}{i}", M(a), M(b), M(c), 0.09 + 0.02 * (i % 2), r, j)
        d.beam(f"wa{sd}", M(O), M(vlerp(O, K, 0.55)), 0.2, 0.24, "bd", jw, up=n), d.beam(f"wb{sd}", M(vlerp(O, K, 0.55)), M(K), 0.2, 0.24, "bd", jt, up=n, extend=0.2)
        for i, (a, b) in enumerate(((T, m1), (B, m2))):          # Saum
            d.beam(f"wc{sd}{i}", M(a), M(b), 0.24, 0.2, "b", jw, up=n, extend=0.1), d.beam(f"we{sd}{i}", M(b), M(K), 0.24, 0.2, "b", jt, up=n, extend=0.1)
        # Flügelarm vom Rücken zum Querholm
        d.beam(f"wu{sd}", (-0.3, 0.25 * s, 4.5), M(vadd(vlerp(O, K, 0.3), vmul(n0, -0.3))), 0.36, 0.36, "g", jw, extend=0.2)
        # halbe Sonne
        q = vsub(K, O)
        y0 = norm(vsub(q, vmul(e, dot(q, e))))
        pt = lambda a, r, h=0.0: M(vadd(O, vadd(vadd(vmul(e, r * math.sin(math.radians(a))), vmul(y0, r * math.cos(math.radians(a)))), vmul(n0, h))))  # noqa: E731
        A = [90 - 45 * i for i in range(5)]
        for i in range(4):
            tri(d, f"sd{sd}{i}", pt(0, 0), pt(A[i], 1.65), pt(A[i + 1], 1.65), 0.3, "am", jw)
        for i, a in enumerate((67, 34, 0, -34, -67)):
            blade(d, f"sr{sd}{i}", pt(a, 1.6), pt(a, 2.5 if i % 2 == 0 else 2.2), 0.72, n, 0.24, "bd" if i % 2 == 0 else "gd", jw)
        d.add(f"sa{sd}", "box", (0.46, 0.5, 0.46), pt(28, 0.95), cols(n, norm(cross(e, n)), e), "gdd", jw)
        a1, a2, a3 = pt(-62, 0.92), pt(-28, 1.05), pt(-2, 1.22)
        d.beam(f"sm{sd}0", a1, a2, 0.2, 0.42, "gd", jw, up=n, extend=0.1), d.beam(f"sm{sd}1", a2, a3, 0.2, 0.44, "gd", jw, up=n, extend=0.05)
        # Hinterbeine gestreckt, Vorderbeine angelegt
        for nm, pre, H, Q, F, w in (("LegUpper", "l", (-2.0, 0.28, 3.95), (-3.2, 0.62, 3.75), (-4.5, 0.72, 3.45), 0.42),
                                    ("ArmUpper", "v", (1.0, 0.36, 4.2), (0.75, 0.62, 3.45), (1.5, 0.62, 3.1), 0.36)):
            H, Q, F = M(H), M(Q), M(F)
            j = nm + sd
            d.joint(j, "Body", H)
            d.beam(f"{pre}a{sd}", H, Q, w, w * 1.25, "g", j, extend=0.2), d.beam(f"{pre}b{sd}", Q, F, w * 0.68, w * 0.7, "g", j, extend=0.15)
            v = norm(vsub(F, Q))
            d.beam(f"{pre}f{sd}", vadd(F, vmul(v, -0.1)), vadd(F, vmul(v, 0.35)), w * 0.95, w * 0.5, "gd", j)
            for t in range(2):
                d.spike(f"{pre}c{sd}{t}", 0.19, 0.46, vadd(F, vadd(vmul(v, 0.3), (0, (t - 0.5) * 0.2, 0))), vadd(v, (0, (t - 0.5) * 0.4, -0.2)), "b", j)
    # Schnur mit sieben Schleifen
    Q = smooth([P[0], (-4.2, 0, 4.25), (-5.4, 0.25, 4.9), (-6.6, 0.2, 5.0), (-7.7, -0.2, 4.2), (-8.8, -0.35, 3.3), (-10.0, 0, 3.3), (-10.9, 0.3, 4.1)], 14)
    for i in range(14):
        j = f"Tail{i // 2 + 1}"
        if i % 2 == 0 and i:
            d.joint(j, f"Tail{i // 2}", Q[i])
        w = 0.34 if i == 0 else 0.24 if i == 1 else 0.17
        d.beam(f"ta{i}", Q[i], Q[i + 1], w, w, "g" if i < 2 else "gl", j, extend=0.06)
        if i % 2:
            v, c = norm(vsub(Q[i + 1], Q[i])), Q[i + 1]
            nb = norm(vsub((0.45, -0.9, 0.1), vmul(v, dot((0.45, -0.9, 0.1), v))))
            o = cross(v, nb)
            h = i // 2
            r1, z = ("gd", "b", "bd")[h % 3], 1.05 - 0.04 * h
            blade(d, f"bo{h}", vadd(c, vmul(o, z)), vadd(c, vmul(o, -0.08)), 0.95 * z, nb, 0.2, r1, j)
            blade(d, f"bp{h}", vadd(c, vmul(o, -z)), vadd(c, vmul(o, 0.08)), 0.95 * z, nb, 0.2, r1, j)
            d.box(f"bq{h}", (0.32, 0.32, 0.32), c, "g" if h % 3 else "gl", j, rot=cols(v, cross(nb, v), nb))
    return finish(d, first=("hut", "hlt", "hno"), never=("wm", "sd", "sr", "sm", "sa", "bo", "bp", "ta", "wa", "wb", "wc", "we", "wu"))

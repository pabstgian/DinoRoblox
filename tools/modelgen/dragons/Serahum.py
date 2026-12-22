"""Serahum – Hybrid Serafyr + Humfrost (Feuer + Eis), Legendary, Grösse 7. Schwirrender Schlangenengel, steht aufrecht in der Luft.

Erkennungsmerkmal: sechs lange Kolibriflügel in Türkis und Gold stehen sternförmig rund um die Brust. Strahlenkranz aus acht
Eisnadeln hinter dem Kopf, Goldbauch, der Schwanz rollt sich nach vorne um eine Goldkugel.
Gelenke: Neck, Neck2, Wing/WingTip (oben), Wing2/WingTip2 (Mitte), Wing3/WingTip3 (unten), ArmUpper, Halo, Orb, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.16, 0.78, 0.78),            # g   Türkis
    light=(0.56, 0.95, 0.96),      # gl  Eistürkis
    dark=(0.06, 0.52, 0.62),       # gd  Petrol
    darker=(0.04, 0.27, 0.38),     # gdd
    belly=(1.0, 0.86, 0.36),       # b   Gold hell
    belly_dark=(1.0, 0.68, 0.14),  # bd  Gold
    mouth=(0.96, 0.40, 0.46),
    teeth=(0.94, 0.99, 1.0),       # w   Eis
    eye=(1.0, 0.94, 0.50),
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
    d = Dino("Serahum", PAL, "Pterosaur", 0.87)
    P = smooth([(1.35, 0, 2.0), (1.55, 0, 2.95), (2.5, 0, 2.85), (2.75, 0, 1.7), (1.9, 0, 0.75), (0.5, 0, 0.8), (-0.45, 0, 1.9), (-0.55, 0, 3.4), (-0.15, 0, 4.9), (0.0, 0, 6.0),
                (0.1, 0, 7.1), (0.75, 0, 7.9)], 17)
    S = serpent(d, P, prof((0, 0.3, 0.3), (0.3, 0.56, 0.56), (0.5, 0.92, 0.92), (0.72, 1.5, 1.4), (0.84, 0.92, 0.94), (1, 0.76, 0.78)),
                body=(0.52, 0.8), tails=4, necks=2, ring=None, fin=None, belly="b", extend=0.36, loop=True, up=(-1, 0, 0.1))
    for i, q in enumerate(S):
        if i > 5 and i < 16:                                     # Goldzacken am Rücken
            L = 0.55 if i % 2 else 0.75
            blade(d, f"rz{i}", q["at"](0.1, 0, q["h"] * 0.44), q["at"](-0.45, 0, q["h"] * 0.5 + L * 0.8), 0.62, (0, 1, 0), 0.15, "bd" if i % 2 else "gd", q["j"])
    k = dhead(d, (0.85, 0, 7.75), pitch(-5), 1.5, parent=S[-1]["j"], jaw_open=17, skull=(0.94, 0.84, 0.66), snout=(1.05, 0.5, 0.32), bridge=0.72, taper=0.72,
              nose="bump", brow=16, eye=1.25, upper=3, lower=1, tooth=0.12, fang=1.3, cheek=False, top="gd", lip="b", under="b")
    d.remove(lambda p: p.name in ("hroof", "hju", "su0", "su1", "su2"))
    eyes(d, k, 0.84, 1.25, 0.37)
    # Strahlenkranz: Goldreif und acht Eisnadeln
    c = k.p((-0.42, 0, 0.42))
    d.joint("Halo", "Head", c)
    X, Y, Z = k.dir((1, 0, 0)), (0, 1, 0), k.dir((0, 0, 1))
    pt = lambda a, r, x=0.0: vadd(c, vadd(vmul(X, x), vadd(vmul(Y, r * math.cos(math.radians(a))), vmul(Z, r * math.sin(math.radians(a))))))  # noqa: E731
    for i in range(8):
        a = -22 + 32 * i
        L = 2.5 if i % 2 else 2.05
        blade(d, f"na{i}", pt(a, 0.55), pt(a, L, -0.3), 0.34, X, 0.24, "w", "Halo")
        if i < 7:
            d.beam(f"nr{i}", pt(a, 0.98, -0.02), pt(a + 32, 0.98, -0.02), 0.22, 0.36, "bd", "Halo", up=X, extend=0.1)
    # sechs Kolibriflügel
    C0 = (-0.1, 0, 5.15)
    for n, (g, sc, r) in enumerate(((58, 1.12, 0.0), (6, 1.18, 0.0), (-44, 0.98, -0.1))):
        a = math.radians(g)
        v = norm((-0.42, math.cos(a), math.sin(a)))
        nr = (0.7, 0.55, 0.2)
        nr = norm(vsub(nr, vmul(v, dot(nr, v))))
        t = norm(cross(v, nr))
        t = t if t[0] < 0 else vmul(t, -1)
        A = vadd(C0, (0.0, 0.62 * math.cos(a) + 0.1, 0.72 * math.sin(a)))
        B = vadd(A, vmul(v, 1.15 * sc))
        tag = "" if n == 0 else str(n + 1)
        for sd, s in SIDES:
            M = lambda p: mirror(p, s)  # noqa: E731
            jw, jt = f"Wing{tag}{sd}", f"WingTip{tag}{sd}"
            d.joint(jw, "Body", M(A)), d.joint(jt, jw, M(B))
            d.beam(f"wa{n}{sd}", M(A), M(vlerp(A, B, 0.85)), 0.34, 0.3, "gd", jw, extend=0.3, up=M(nr))
            for i, (f, L, W, q) in enumerate(((0, 4.0, 0.62, 0.95), (9, 3.75, 0.7, 0.8), (20, 3.2, 0.74, 0.6), (33, 2.55, 0.76, 0.36), (50, 1.95, 0.76, 0.12))):
                e = vadd(vmul(v, math.cos(math.radians(f))), vmul(t, math.sin(math.radians(f))))
                p = vadd(vlerp(A, B, q), vmul(nr, -0.045 * i))
                m = vadd(p, vmul(e, L * sc * 0.62))
                j = jt if i < 3 else jw
                plate(d, f"wf{n}{sd}{i}", M(p), M(vadd(m, vmul(e, 0.01))), W * sc, 0.09, M(nr), "g" if i % 2 else "gl", j)
                blade(d, f"wg{n}{sd}{i}", M(m), M(vadd(p, vmul(e, L * sc))), W * sc, M(nr), 0.09, "bd" if i % 2 == 0 else "b", j)
            p = vadd(A, vmul(nr, 0.08))
            blade(d, f"wd{n}{sd}", M(vadd(p, vmul(t, 0.25))), M(vadd(B, vadd(vmul(v, 1.1), vadd(vmul(nr, 0.08), vmul(t, 0.15))))), 0.8, M(nr), 0.12, "bd", jw)
    # Ärmchen mit Krallen
    for sd, s in SIDES:
        A, B, F = (0.55, 0.45 * s, 4.45), (0.95, 0.8 * s, 3.85), (1.6, 0.6 * s, 4.0)
        j = f"ArmUpper{sd}"
        d.joint(j, "Body", A)
        d.beam(f"aa{sd}", A, B, 0.34, 0.36, "g", j, extend=0.2), d.beam(f"ab{sd}", B, F, 0.27, 0.28, "gd", j, extend=0.15)
        for i in range(2):
            d.spike(f"ac{sd}{i}", 0.16, 0.42, vadd(F, (0, (i - 0.5) * 0.17, 0)), (1, (i - 0.5) * 0.5, -0.4), "w", j)
    # Goldkugel in der Schwanzrolle
    c = vadd(P[0], (0.35, 0, -0.35))
    d.joint("Orb", S[0]["j"], c)
    ball(d, "ob", c, 0.56, "bd", "Orb")
    return finish(d, first=("hut", "hlt", "rz"), never=("wf", "wg", "wa", "wd", "na", "nr", "sb"))

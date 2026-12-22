"""Cosmoleviath – Hybrid Nebulon + Leviafrost, Mythic. Schwebender Wal-Drache mit riesigem Kopf, der Leib läuft dünn aus.

Erkennungsmerkmal: helle, eisige Kehle mit tiefen Längsfurchen, in denen eine Galaxie leuchtet (Pink, Violett, Cyan, Sterne). Zwei
sehr lange Buckelwal-Flossen als Flügel, zwei Reihen Sternzacken über den ganzen Rücken, breite Fluke mit Sternen.
Gelenke: FlipperFront/FlipperFrontTip (L/R), FlipperBack L/R, Neck, Head, Jaw (mit vorderer Kehle), Tail1..4, Fluke.
"""
from dragons._bausteine import *

PAL = palette(
    (0.24, 0.24, 0.72),            # g   Indigo
    light=(1.0, 0.42, 0.82),       # gl  Nebelpink
    dark=(0.16, 0.14, 0.52),       # gd  tiefes Indigo
    darker=(0.09, 0.07, 0.32),     # gdd Weltall
    belly=(0.86, 0.96, 1.0),       # b   Eis
    belly_dark=(0.25, 0.86, 1.0),  # bd  Cyan
    mouth=(0.66, 0.32, 1.0),       # p   Nebelviolett
    mouth_dark=(0.40, 0.18, 0.72),
    eye=(1.0, 0.90, 0.45),         # am  Sternlicht
)


def leib(d, Q, n, hip, chest, bevel=1.0, rr="g", **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), rr, q["j"])
    return S


def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13, n="a"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"{n}u{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"{n}v{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"{n}w{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")


def stern(d, name, c, n, r, j, th=0.2, up=(0, 0, 1)):
    """Vierzackiger Stern: zwei gekreuzte schmale Quader um die Normale n."""
    n = norm(n)
    u = norm(vsub(up, vmul(n, dot(up, n))))
    R0 = cols(u, cross(n, u), n)
    for i in range(2):
        d.add(f"{name}{i}", "box", (r * 2, r * 0.42, th + 0.03 * i), c, mmul(R0, yaw(90 * i)), "am", j)


def build():
    d = Dino("Cosmoleviath", PAL, "MarineReptile", 0.58)
    Q = [(-9.4, 0, 6.9, 0.42, 0.42), (-7.9, 0, 5.3, 0.6, 0.6), (-6.0, 0, 4.2, 0.95, 0.95), (-3.8, 0, 3.75, 1.6, 1.6), (-1.4, 0, 4.0, 2.5, 2.3), (1.0, 0, 4.6, 3.0, 2.6), (2.9, 0, 5.1, 2.7, 2.2)]
    S = leib(d, Q, 12, 3, 5, bevel=1.5, tails=4, necks=1, ring=None, fin=None, belly=None)
    k = dhead(d, (3.0, 0, 4.75), pitch(6), 2.9, parent="Neck", jaw_open=13, skull=(0.95, 0.98, 0.76), snout=(1.2, 0.76, 0.34), bridge=0.85, taper=0.76,
              nose="bump", brow=14, eye=0.9, upper=4, lower=0, fang=1.1, tooth=0.12, cheek=False, top="gd", lip="b", under="b", jaw=(0.97, 0.16))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "hjb"))
    eyes(d, k, 0.98, 1.0, 0.33)
    for sd, s in SIDES:
        k.blade(f"oh{sd}", (-0.15, s * 0.44, 0.3), (-0.85, s * 0.95, 0.5), 0.4, (0.35, 0, 1), 0.1, "bd")
    # Kehle: Eisrippen und leuchtende Furchen längs, vom Kinn bis zum Bauch
    ST = ((7.75, 4.2, 0.8, 0.3), (6.2, 4.3, 1.4, 1.5), (3.4, 4.3, 1.8, 2.75), (0.6, 3.9, 1.7, 2.3), (-2.7, 3.6, 0.95, 0.85))      # x, z, halbe Breite, Tiefe
    JO = ("Jaw", "Neck", "Body", "Body")
    for i, t in enumerate((-84, -63, -42, -21, 0, 21, 42, 63, 84)):
        a = math.radians(t)
        rib = i % 2 == 0
        g = 1.0 if rib else 0.94
        o = norm((0, math.sin(a), -math.cos(a)))
        for q in (range(3) if abs(t) > 80 else range(4) if rib else (1, 2, 3)):
            A, B = ((x, w * g * math.sin(a), z - h * g * math.cos(a)) for x, z, w, h in ST[q:q + 2])
            wd = (0.66, 0.84, 1.02, 0.78)[q] * (0.62 if rib and q else 0.92)
            d.beam(f"{'kr' if rib else 'kf'}{i}{q}", A, B, wd, 0.46 if rib else 0.3, "b" if rib else ("bd", "bd", "gl", "p")[q], JO[q], up=o, extend=0.12)
            if not rib and q in (1, 2):
                c = vadd(vlerp(A, B, 0.35 + 0.3 * (i % 4 == 1)), vmul(o, 0.12))
                gem(d, f"ks{i}{q}", c, (1, 0, 0), o, 0.6, 0.22, "am", JO[q])
    # zwei Reihen Sternzacken
    for i, q in enumerate(S[1:]):
        r = 0.34 + 0.3 * q["w"] / 2
        for sd, s in SIDES:
            c = q["at"](0, s * q["w"] * 0.3, q["h"] * 0.5 + 0.12)
            gem(d, f"sz{sd}{i}", c, norm(vadd(q["z"], vadd(vmul(q["x"], -0.35), vmul(q["y"], 0.35 * s)))), q["y"], r * 1.7, 0.2, "am", q["j"])
    for sd, s in SIDES:
        for i, x in enumerate((-0.12, 0.3)):
            gem(d, f"sh{sd}{i}", k.p((x, s * 0.3, 0.8)), k.dir((-0.35, 0.3 * s, 1)), k.dir((0, 1, 0)), 1.0, 0.22, "am", "Head")
    # Flossenflügel
    V = [(1.6, 1.45, 4.6), (2.1, 3.6, 6.2), (1.5, 6.0, 7.7), (0.0, 8.4, 8.7), (-2.4, 10.4, 8.8)]
    H = [(-0.7, 1.45, 3.9), (-0.1, 3.75, 4.2), (-0.35, 6.1, 5.2), (-1.4, 8.3, 6.6)]
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        a, b = f"FlipperFront{sd}", f"FlipperFrontTip{sd}"
        d.joint(a, "Body", M(V[0])), d.joint(b, a, M(V[2]))
        js, ro = (a, a, b, b), ("g", "gd", "g", "gdd")
        for i in range(4):
            w = 0.72 - 0.11 * i
            d.beam(f"fv{sd}{i}", M(V[i]), M(V[i + 1]), w, w * 0.9, "g" if i % 2 else "gd", js[i], extend=0.2)
            d.box(f"fk{sd}{i}", (w * 1.25,) * 3, M(vlerp(V[i], V[i + 1], 0.98 if i < 3 else 0.55)), "b", js[i], rot=rot(roll(45), pitch(35)))   # Buckel
            if i < 3:
                tri(d, f"fm{sd}{i}", M(V[i]), M(V[i + 1]), M(H[i + 1]), 0.24, ro[i], js[i])
                tri(d, f"fn{sd}{i}", M(V[i]), M(H[i + 1]), M(H[i]), 0.24, ro[i], js[i])
                d.beam(f"fh{sd}{i}", M(H[i]), M(H[i + 1]), 0.22, 0.3, "bd", js[i], extend=0.1)
        tri(d, f"fm{sd}3", M(V[3]), M(V[4]), M(H[3]), 0.24, ro[3], b)
        d.beam(f"fh{sd}3", M(H[3]), M(V[4]), 0.2, 0.28, "bd", b)
        for i, (p, r) in enumerate(((1, 0.6), (2, 0.54), (3, 0.44))):       # Sterne genau in der Fläche des vorderen Dreiecks
            A, B, C = V[p - 1], V[p], H[p]
            stern(d, f"fs{sd}{i}", M(vmul(vadd(vadd(A, B), C), 1 / 3)), M(norm(cross(vsub(B, A), vsub(C, A)))), r, js[p - 1], 0.4)
        # kleine Bauchflossen
        p = f"FlipperBack{sd}"
        A = (-3.2, 0.7, 3.3)
        d.joint(p, "Body", M(A))
        tri(d, f"bf{sd}", M(A), M((-4.4, 0.5, 3.3)), M((-5.6, 2.6, 2.3)), 0.2, "bd", p)
    # Fluke
    e = Q[0][:3]
    d.joint("Fluke", S[0]["j"], e)
    a, b, c, m, r = (0.5, 0.0, -0.5), (-0.1, 2.2, 1.1), (-1.6, 4.2, 1.9), (-1.35, 1.9, 1.5), (-0.75, 0.0, 0.75)
    for sd, s in SIDES:
        M = lambda p: vadd(e, mirror(p, s))  # noqa: E731
        tri(d, f"fa{sd}", M(a), M(b), M(r), 0.24, "g", "Fluke")
        tri(d, f"fb{sd}", M(b), M(m), M(r), 0.24, "g", "Fluke")
        tri(d, f"fc{sd}", M(b), M(c), M(m), 0.24, "gd", "Fluke")
        d.beam(f"fd{sd}0", M(a), M(b), 0.32, 0.32, "gd", "Fluke", extend=0.1)
        d.beam(f"fd{sd}1", M(b), M(c), 0.26, 0.26, "bd", "Fluke", extend=0.1)
        stern(d, f"fe{sd}", M((-0.6, 1.3, 0.85)), mirror(norm(cross(vsub(b, a), vsub(r, a))), s), 0.5, "Fluke", 0.42)
    return finish(d, neon_names=("kf", "kr", "bf", "fh"), first=("sz", "fs", "ks", "fe"), never=("hau", "hsk", "hsn", "hj", "k", "fv", "fm", "fn", "fa", "fb", "fc", "fh", "fd", "sb", "rb"), keep=160)

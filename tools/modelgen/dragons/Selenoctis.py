"""Selenoctis – Hybrid Selendrake + Noctilune (Kristall), Legendary, Grösse 7. Eulen-Drache wacht auf einer grossen Mondsichel.

Erkennungsmerkmal: sitzt im Bogen einer leuchtenden Mondsichel, die Sichelflügel (Selendrake) sind wie ein Umhang vorne geschlossen.
Rundes Eulengesicht mit Mondaugen (Noctilune), zwei dünne Silbersicheln als Augenbrauen, Schwanz mit drei Silberfedern.
Gelenke: Neck, Head, Jaw, Wing/WingTip, Leg*/Foot*, Tail1..3, Moon.
"""
from dragons._bausteine import *

PAL = palette(
    (0.74, 0.64, 0.98),            # g   Lavendel
    light=(0.88, 0.82, 1.0),       # gl  heller Flieder
    dark=(0.52, 0.40, 0.84),       # gd  Violett
    darker=(0.28, 0.20, 0.52),     # gdd Nachtviolett
    belly=(1.0, 0.96, 0.86),       # b   Cremeweiss
    belly_dark=(1.0, 0.76, 0.30),  # bd  Mondgold (Augen)
    mouth=(0.95, 0.46, 0.60),
    teeth=(0.95, 0.97, 1.0),       # w   Silber
    eye=(0.97, 0.88, 0.72),         # am  Mondlicht
)


def prof(*st):
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def sichel(d, name, pts, W, inn, th, j, role="w", mat=None):
    """Mondsichel: pts = Aussenkante (n+1 Punkte), W = Breite je innerem Stück (n-2), inn = Funktion Punkt -> Richtung nach innen."""
    n = len(pts) - 1
    for i in range(1, n - 1):
        a, b, w = pts[i], pts[i + 1], W[i - 1]
        o = inn(vlerp(a, b, 0.5))
        a, b = vlerp(a, b, -0.05), vlerp(a, b, 1.05)
        plate(d, f"{name}s{i}", vadd(a, vmul(o, w / 2)), vadd(b, vmul(o, w / 2)), w, th + 0.02 * (i % 2), norm(cross(vsub(b, a), o)), role, j, mat=mat)
    for e, (p, q, w) in enumerate(((pts[1], pts[0], W[0]), (pts[n - 1], pts[n], W[-1]))):
        tri(d, f"{name}t{e}", p, vadd(p, vmul(inn(p), w * 0.94)), q, th, role, j, mat=mat)


def build():
    d = Dino("Selenoctis", PAL, "Avian", 1.12)
    # Körper: hockt aufrecht, Schwanz schwingt rechts am Mond vorbei nach unten
    P = smooth([(-3.0, -1.75, 0.95), (-2.7, -1.5, 1.7), (-1.9, -1.0, 2.25), (-0.9, -0.3, 2.6), (-0.35, 0, 3.3), (0.0, 0, 4.4), (0.15, 0, 5.4), (0.3, 0, 6.2)], 9)
    S = serpent(d, P, prof((0, 0.32, 0.32), (0.3, 0.6, 0.6), (0.48, 1.3, 1.3), (0.62, 1.6, 1.6), (0.75, 1.7, 1.5), (0.88, 1.0, 1.0), (1, 0.86, 0.86)),
                body=(0.42, 0.82), tails=3, necks=1, up=(-0.6, 0, 1), ring=None, fin=None)
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su3"))
    # Mondsichel: grosser Bogen, leicht schräg gestellt, damit man ihn von vorne und von der Seite sieht
    a0 = math.radians(24)
    u, v = (math.cos(a0), math.sin(a0), 0), (0, 0, 1)
    c = (-0.1, 0, 4.0)
    d.joint("Moon", "Body", c)
    n = 12
    Q = [vadd(c, vadd(vmul(u, 3.9 * math.cos(math.radians(a))), vmul(v, 3.9 * math.sin(math.radians(a))))) for a in (98 + 242 * i / n for i in range(n + 1))]
    W = [1.8 * math.sin(math.pi * (i + 0.5) / n) ** 0.95 for i in range(1, n - 1)]
    sichel(d, "mo", Q, W, lambda p: norm(vsub(c, p)), 0.95, "Moon", "am")
    for i, (a, r, z) in enumerate(((205, 3.1, 0.8), (240, 3.0, 0.62), (170, 3.2, 0.52))):   # Krater
        p = vadd(c, vadd(vmul(u, r * math.cos(math.radians(a))), vmul(v, r * math.sin(math.radians(a)))))
        for t in range(2):
            d.add(f"kr{i}{t}", "box", (z, z, 1.02 + 0.03 * t), p, mmul(cols(u, v, cross(u, v)), yaw(20 + 45 * t)), "b", "Moon")
    # Kopf: breites Eulengesicht
    k = dhead(d, (0.3, 0, 6.2), pitch(-5), 1.45, parent="Neck", jaw_open=11, skull=(0.88, 1.24, 0.92), snout=(0.72, 0.5, 0.34), bridge=0.85, taper=0.7, nose="bump", brow=None,
              upper=2, lower=0, fang=1.2, cheek=False, top="gd", lip="gd", under="b", pivot=(0.25, 0, 6.0))
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh") or p.name in ("hbrt", "hju", "hroof"))
    for sd, s in SIDES:
        f = Frame(k.p((0.5, s * 0.4, 0.55)), mmul(k.f.r, yaw(30 * s)))
        for i in range(4):
            d.box(f"fa{sd}{i}", (0.3, 1.26, 0.52), (0, 0, 0), "b", "Head", roll(45 * i), f)
            d.box(f"ir{sd}{i}", (0.3, 0.96, 0.4), (0.07, 0, 0), "bd", "Head", roll(45 * i), f)
            d.box(f"pp{sd}{i}", (0.3, 0.46, 0.19), (0.12, -0.06 * s, 0), "k", "Head", roll(45 * i), f)
        d.box(f"sh{sd}", (0.3, 0.12, 0.12), (0.2, 0.04, 0.1), "w", "Head", IDENT, f)
        # Sichel-Augenbrauen: dünn, weit nach aussen oben geschwungen
        B = [k.p(q) for q in ((0.62, s * 0.08, 0.66), (0.62, s * 0.36, 0.98), (0.45, s * 0.8, 1.12), (0.12, s * 1.22, 1.22), (-0.35, s * 1.52, 1.62), (-0.75, s * 1.55, 2.2))]
        sichel(d, f"br{sd}", B, [0.3, 0.36, 0.32], lambda p, m=k.p((-0.1, s * 0.55, 2.4)): norm(vsub(m, p)), 0.2, "Head")
        k.blade(f"wg{sd}", (-0.1, s * 0.56, 0.25), (-0.55, s * 1.1, -0.15), 0.5, (0.5, 0.3 * s, 0.6), 0.14, "gl")
    # Umhang: zwei Sichelflügel, Silberkante läuft von der Schulterspitze nach vorne unten zusammen
    V = [(-0.75, 1.75, 7.2), (-0.5, 2.15, 6.1), (0.15, 2.2, 5.1), (0.95, 1.7, 4.2), (1.5, 1.0, 3.4), (1.8, 0.42, 2.7), (1.85, 0.07, 1.95)]
    H = [(-0.7, 0.7, 5.6), (-1.15, 1.35, 4.8), (-1.2, 1.75, 3.9), (-0.85, 1.75, 3.05), (-0.2, 1.45, 2.4), (0.7, 0.9, 1.95), (1.5, 0.2, 1.75)]
    for sd, s in SIDES:
        a, h = [mirror(p, s) for p in V], [mirror(p, s) for p in H]
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        sh = mirror((-0.25, 0.75, 5.35), s)
        d.joint(jw, "Body", sh), d.joint(jt, jw, a[2])
        d.beam(f"wa{sd}", sh, a[1], 0.42, 0.42, "g", jw, extend=0.2)
        tri(d, f"wz{sd}", sh, a[1], a[2], 0.12, "gl", jw), tri(d, f"wy{sd}", h[0], h[1], a[1], 0.12, "gd", jw)
        for i in range(1, 6):
            j = jw if i == 1 else jt
            r = "g" if i % 2 else "gd"
            tri(d, f"wm{sd}{i}", a[i], a[i + 1], h[i], 0.12, r, j), tri(d, f"wn{sd}{i}", h[i], a[i + 1], h[i + 1], 0.12, r, j)
        R1, R2 = mirror((-0.6, 0.5, 4.6), s), mirror((-1.0, 0.45, 3.1), s)       # Rückenteil: Umhang ist hinten geschlossen
        for t, (x, y, z) in enumerate(((h[0], h[1], R1), (h[1], h[2], R1), (R1, h[2], R2), (h[2], h[3], R2), (h[3], h[4], R2))):
            tri(d, f"wr{sd}{t}", x, y, z, 0.12, "gd", jw)
        for i in range(1, 6):                                    # Silberkante
            w = (0.0, 0.42, 0.5, 0.5, 0.42, 0.3)[i]
            d.beam(f"wk{sd}{i}", a[i], a[i + 1], w * 0.62, w, "w", jw if i == 1 else jt, up=(1, 0, 0), extend=0.12)
        blade(d, f"wt{sd}", vlerp(a[1], a[2], 0.03), vadd(a[0], (0, 0, 0.3)), 0.42, (1, 0, 0.3), 0.26, "w", jw)
        for i in (2, 3, 4):                                      # Saumfedern
            b = vlerp(h[i], h[i + 1], 0.5)
            q = vadd(b, vadd(vmul(norm(vsub(h[i], a[i + 1])), 0.62), (0, 0, -0.32)))
            blade(d, f"wf{sd}{i}", b, q, vlen(vsub(h[i + 1], h[i])), norm(cross(vsub(h[i + 1], h[i]), vsub(q, b))), 0.13, "gl", jt)
        # Füsse: Krallen greifen den Mond
        Hq, K, F = mirror((-0.2, 0.6, 2.75), s), mirror((0.35, 0.72, 2.35), s), mirror((0.2, 0.52, 1.82), s)
        y0 = 0.2
        K, F = vadd(K, (0, y0, 0)), vadd(F, (0, y0, 0))
        ju, jl, jf = f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"
        d.joint(ju, "Body", Hq), d.joint(jl, ju, K), d.joint(jf, jl, F)
        d.beam(f"lt{sd}", Hq, K, 0.8, 0.9, "g", ju, extend=0.2)
        d.beam(f"ls{sd}", K, F, 0.5, 0.5, "g", jl, up=(1, 0, 0), extend=0.15)
        d.box(f"lf{sd}", (0.8, 0.6, 0.3), vadd(F, (0.18, 0, 0)), "gdd", jf)
        for i in (-1, 0, 1):
            d.spike(f"lc{sd}{i + 1}", 0.2, 0.5, vadd(F, (0.52, 0.2 * i, 0)), (0.75, 0.15 * i, -0.65), "w", jf)
    # drei Silberfedern am Schwanz
    e, t = P[0], norm(vsub(P[0], P[1]))
    for i, y in enumerate((0, 0.5, -0.5)):
        w = norm(vadd(t, vmul((0.75, 0, -0.3), y * 1.1)))
        feather(d, f"sf{i}", vadd(e, vmul((0, -0.05, 0), i)), w, (0, 1, 0.2), 1.35 if i == 0 else 1.1, 0.42, 0.12, "w", "gl", S[0]["j"], shaft="gd")
    return finish(d, neon_names=("ir",), never=("mo", "wm", "wn", "wk", "wt", "wz", "wy", "wf", "br", "sf", "sb"))

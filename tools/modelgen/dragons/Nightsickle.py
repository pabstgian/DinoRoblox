"""Nightsickle – Hybrid Crescenta + Shadefang, Rare. Dürrer Nachtläufer im vollen Galopp.

Erkennungsmerkmal: silberne Sichelklinge über den ganzen Rücken, beide Spitzen stehen frei. Dazu ein einzelnes Sichelhorn quer
über der Stirn, schmale Sichelflügel mit silberner Vorderkante und eine liegende Mondsichel am Schwanz.
Gelenke: Neck, Neck2, Wing/WingTip, Leg*/Front*, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.56, 0.21, 0.62),            # g   Pflaume
    light=(0.90, 0.56, 1.0),      # gl  Flieder (Flughaut)
    dark=(0.33, 0.11, 0.44),       # gd  dunkle Pflaume
    darker=(0.14, 0.05, 0.22),     # gdd Nacht
    belly=(0.88, 0.74, 0.94),      # b   Mondflieder
    belly_dark=(0.62, 0.66, 0.80), # bd  Silber Schatten
    mouth=(1.0, 0.42, 0.52),
    teeth=(0.93, 0.95, 1.0),       # w   Silber
    eye=(1.0, 0.30, 0.42),         # am  Glutrosa
)


def prof(*st):
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def sichel(d, name, P, W, inn, th, j, role="w", core=None):
    """Mondsichel: P = Aussenkante (n+1 Punkte), W = Breite je innerem Stück (n-2), inn = Punkt oder Richtung nach innen als
    Funktion von i. Mitte aus Platten, beide Enden je ein Dreieck. Aussenkante bleibt dadurch glatt. core = dickerer Grat innen."""
    n = len(P) - 1
    for i in range(1, n - 1):
        a, b, w = P[i], P[i + 1], W[i - 1]
        o = inn(vlerp(a, b, 0.5), vsub(b, a))
        nrm = norm(cross(vsub(b, a), o))
        a, b = vlerp(a, b, -0.03), vlerp(a, b, 1.03)
        plate(d, f"{name}s{i}", vadd(a, vmul(o, w / 2)), vadd(b, vmul(o, w / 2)), w, th + 0.02 * (i % 2), nrm, role, j)
        if core:
            a, b = vlerp(a, b, 0.03), vlerp(a, b, 0.96)
            plate(d, f"{name}k{i}", vadd(a, vmul(o, w * 0.72)), vadd(b, vmul(o, w * 0.72)), w * 0.5, th * 2 + 0.02 * (i % 2), nrm, core, j)
    for e, (p, q, w) in enumerate(((P[1], P[0], W[0]), (P[n - 1], P[n], W[-1]))):
        o = inn(p, vsub(p, q) if e else vsub(q, p))
        tri(d, f"{name}t{e}", p, vadd(p, vmul(o, w * 0.94)), q, th, role, j)


def bein(d, sd, s, H, K, A, F, w, names, pre, fd, main="g", dark="gd"):
    """Laufbein: Hüfte, Knie, Ferse, Ballen; fd = Richtung der Zehen."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    up, fd = (0, 0.05, 1), norm(fd)
    m = vlerp(H, K, 0.6)
    d.beam(f"{pre}th{sd}", vadd(H, vmul(norm(vsub(H, K)), w * 0.35)), m, w * 0.95, w * 1.6, main, ju, up=up, extend=w * 0.1)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.4), K, w * 0.76, w * 1.0, main, ju, up=up, extend=w * 0.3)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.56, w * 0.64, main, jl, up=up, extend=w * 0.3)
    d.beam(f"{pre}fe{sd}", A, F, w * 0.5, w * 0.5, dark, jf, up=up, extend=w * 0.26)
    b = vadd(F, vmul(fd, w * 0.6))
    d.beam(f"{pre}fo{sd}", vadd(F, vmul(fd, -w * 0.12)), b, w * 0.78, w * 0.34, dark, jf, up=up)
    for t in (-1, 1):
        d.spike(f"{pre}cl{sd}{t + 1}", w * 0.32, w * 0.75, vadd(b, (0, t * w * 0.24, 0)), vadd(fd, (0, t * 0.16, -0.12)), "w", jf)


def eyes(d, k, W, e=1.2, z=0.36):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.09 * e, 0.08 * e, 0.2 * e), (x + 0.065 - 0.1 * e, s * (y + 0.065 - 0.04 * e), z), "k")


def build():
    d = Dino("Nightsickle", PAL, "Ceratopsian", 0.56)
    P = smooth([(-6.3, 0, 3.0), (-5.0, 0, 2.75), (-3.6, 0, 2.85), (-2.2, 0, 3.2), (-0.8, 0, 3.42), (0.6, 0, 3.2), (1.6, 0, 3.4), (2.5, 0, 3.95), (3.25, 0, 4.35)], 12)
    S = serpent(d, P, prof((0, 0.16, 0.16), (0.28, 0.42, 0.42), (0.41, 0.84, 0.9), (0.54, 0.6, 0.6), (0.68, 0.94, 1.25), (0.8, 0.56, 0.68), (1, 0.42, 0.46)),
                body=(0.36, 0.76), tails=3, necks=2, ring=None, fin=None)
    k = dhead(d, (3.3, 0, 4.2), pitch(-8), 1.05, parent=S[-1]["j"], jaw_open=18, skull=(0.9, 0.74, 0.56), snout=(1.1, 0.46, 0.28), bridge=0.75, taper=0.68,
              nose="bump", brow=20, eye=1.25, upper=2, lower=1, fang=1.5, cheek=False, top="gd", lip="b", under="b")
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "su0", "su1", "su2", "su3"))
    eyes(d, k, 0.74, 1.2, 0.33)
    # Sichelhorn: EIN Bogen quer über die Stirn, Spitzen schwingen nach hinten oben
    f, bk = k.p((0.36, 0, 0.6)), norm(k.dir((-0.86, 0, 0.42)))
    up = k.dir((0.42, 0, 0.86))
    q = []
    for i in range(7):
        a = math.radians(-115 + 230 * i / 6)
        e = 1 - math.cos(a)
        q.append(vadd(f, vadd(vadd(vmul(bk, 1.3 * e), vmul(up, 0.42 * e * e)), (0, 1.02 * math.sin(a), 0))))
    c = vadd(f, vadd(vmul(bk, 1.3), vmul(up, 0.3)))
    sichel(d, "sh", q, [0.36, 0.5, 0.5, 0.36], lambda p, v: norm(vsub(c, p)), 0.16, "Head")
    # Sichelklinge auf dem Rücken: Schneide als weiter Bogen, beide Spitzen frei
    A, B, m = (-4.5, 0, 3.75), (2.5, 0, 4.75), 8
    Q = [vadd(vlerp(A, B, i / m), (0, 0, 0.85 * 4 * (i / m) * (1 - i / m))) for i in range(m + 1)]
    W = [0.2 + 1.25 * (4 * t * (1 - t)) ** 0.75 for t in ((i + 0.5) / m for i in range(1, m - 1))]
    sichel(d, "rs", Q, W, lambda p, v: norm((0.15, 0, -1)), 0.12, "Body", core="bd")
    # Sichelflügel
    V = [(0.85, 0.42, 3.55), (0.75, 1.5, 4.75), (0.15, 2.9, 5.6), (-1.15, 4.2, 5.95), (-3.0, 5.2, 5.6)]
    H = [(-0.7, 0.34, 3.45), (-0.55, 1.45, 4.0), (-0.95, 2.7, 4.65), (-1.9, 3.85, 5.2)]
    for sd, s in SIDES:
        v, h = [mirror(p, s) for p in V], [mirror(p, s) for p in H]
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", v[0]), d.joint(jt, jw, v[2])
        for i in range(4):
            jn = jw if i < 2 else jt
            w = 0.34 - 0.06 * i
            f = (0.1, 0, 0.1)
            if i < 2:
                d.beam(f"wa{sd}{i}", v[i], v[i + 1], w, w, "g", jn, extend=0.08)
            d.beam(f"we{sd}{i}", vadd(v[i], f), vadd(v[i + 1], f), w * 1.16, w * 0.78, "w", jn, extend=0.1)
            if i < 3:
                tri(d, f"wm{sd}{i}", v[i], v[i + 1], h[i + 1], 0.07, "gl", jn)
                tri(d, f"wn{sd}{i}", v[i], h[i + 1], h[i], 0.07, "gl", jn)
            else:
                tri(d, f"wm{sd}{i}", v[3], v[4], h[3], 0.07, "gl", jn)
        d.spike(f"wt{sd}", 0.2, 0.9, vadd(v[4], (0.18, 0, 0.09)), vadd(norm(vsub(v[4], v[3])), (-0.25, 0, -0.1)), "w", jt)
        # Glutstreifen am Hals (Shadefang)
        k.blade(f"as{sd}", (0.2, s * 0.385, 0.3), (-0.55, s * 0.42, 0.16), 0.15, (0, 1, 0), 0.06, "am")
    HL, FL = ("LegUpper", "LegLower", "Foot"), ("FrontUpper", "FrontLower", "FrontFoot")
    bein(d, "L", 1, (-2.0, 0.36, 3.05), (-2.7, 0.52, 2.35), (-3.95, 0.52, 1.95), (-4.65, 0.52, 1.35), 0.56, HL, "l", (-0.8, 0, -0.75))
    bein(d, "R", -1, (-2.0, 0.36, 3.05), (-2.25, 0.52, 2.15), (-3.45, 0.52, 1.35), (-3.75, 0.52, 0.45), 0.56, HL, "l", (0.2, 0, -1))
    bein(d, "L", 1, (0.7, 0.4, 2.95), (1.55, 0.52, 2.3), (2.75, 0.52, 2.1), (3.4, 0.52, 1.95), 0.5, FL, "v", (1, 0, -0.35))
    bein(d, "R", -1, (0.7, 0.4, 2.95), (1.2, 0.52, 1.95), (2.15, 0.52, 1.0), (2.5, 0.52, 0.3), 0.5, FL, "v", (1, 0, -0.3))
    # liegende Mondsichel am Schwanz: offen nach oben, von der Seite sichtbar
    c = vadd(P[0], (-0.42, 0, 0.72))
    q = [vadd(c, vmul((math.cos(math.radians(a)), 0, math.sin(math.radians(a))), 0.95)) for a in (12, -28, -64, -100, -136, -172, -212)]
    sichel(d, "sk", q, [0.38, 0.5, 0.5, 0.38], lambda p, v: norm(vsub(c, p)), 0.15, S[0]["j"])
    return finish(d, never=("rs", "sh", "sk", "wm", "wn", "we"))

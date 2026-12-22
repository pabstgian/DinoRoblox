"""Sunflorex – Hybrid Solkaiser + Mosling (Tempel), Secret, Grösse 10. Grosser Garten-Drache, der aufrecht zur Sonne schaut.

Erkennungsmerkmal: riesige Sonnenblume als Mähne rund um den Kopf (statt des Sonnenrings von Solkaiser). Zwei Flügel aus grossen
Sonnenblumenblättern, Hals wie ein dicker Stängel mit Blättern, Blattknospen als Hörner, Schwanz mit Samenkapsel und Blüte.
Blattgrün (Mosling) mit leuchtendem Sonnengelb. Gelenke: Neck..Neck3, Flower, Wing/WingTip, Leg*/Front*, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.40, 0.76, 0.24),            # g   Blattgrün
    light=(0.68, 0.94, 0.34),      # gl  helles Blatt
    dark=(0.14, 0.48, 0.18),       # gd  Dunkelgrün
    darker=(0.36, 0.19, 0.08),     # gdd Kernbraun
    belly=(1.0, 0.95, 0.70),       # b   Pollencreme
    belly_dark=(1.0, 0.62, 0.08),  # bd  Goldorange
    mouth=(0.94, 0.42, 0.42),
    eye=(1.0, 0.83, 0.10),         # am  Sonnengelb
)


def prof(*st):
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def eyes(d, k, W, e=1.2, z=0.36, ring="gdd"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.14 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.08 * e, s * (y + 0.065 - 0.045 * e), z), "k")


def blatt(d, name, a, v, nrm, L, W, th, r1, r2, j, belly=0.45):
    """Blatt aus zwei Hälften in zwei Farben (4 Teile)."""
    v = norm(v)
    q = norm(cross(nrm, v))
    t, m = vadd(a, vmul(v, L)), vadd(a, vmul(v, L * belly))
    tri(d, name + "a", a, t, vadd(m, vmul(q, W / 2)), th, r1, j)
    tri(d, name + "b", a, t, vadd(m, vmul(q, -W / 2)), th, r2, j)


def build():
    d = Dino("Sunflorex", PAL, "Sauropod", 0.56)
    P = smooth([(-6.9, 0, 4.6), (-6.2, 0, 3.0), (-4.7, 0, 2.6), (-3.0, 0, 3.5), (-1.5, 0, 4.3), (0.1, 0, 4.5), (1.4, 0, 5.1), (2.15, 0, 6.4), (2.1, 0, 7.9), (2.2, 0, 9.2), (2.9, 0, 10.1)], 15)
    S = serpent(d, P, prof((0, 0.36, 0.36), (0.2, 0.7, 0.7), (0.38, 1.7, 1.8), (0.48, 1.35, 1.35), (0.6, 1.95, 2.2), (0.7, 1.1, 1.15), (1, 0.86, 0.9)),
                body=(0.3, 0.64), tails=4, necks=3, up=(-0.3, 0, 1), ring=None, fin=None)
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su3"))
    for i, q in enumerate(S):
        if q["w"] > 1.2:
            d.add(f"rb{i}", "box", (q["L"] + 0.3, q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), "g", q["j"])
    for i in (3, 5, 7):                                          # Blattzacken auf Rücken und Schwanz
        q = S[i]
        blade(d, f"zn{i}", q["at"](0.2, 0, q["h"] * 0.4), q["at"](-0.55, 0, q["h"] * 0.5 + 0.8), 0.85, q["y"], 0.18, "gd", q["j"])
    for i, s in ((10, 1), (11, -1)):                             # Stängelblätter am Hals
        q = S[i]
        blatt(d, f"hb{i}", q["at"](0, s * q["w"] * 0.4, 0.1), vadd(vmul(q["x"], 0.45), (-0.45, 1.0 * s, 0.1)), (0.55, 0, 1), 1.9, 0.95, 0.12, "gl", "gd", q["j"])
    k = dhead(d, vadd(P[-1], (0.1, 0, -0.25)), pitch(2), 1.8, parent=S[-1]["j"], jaw_open=15, skull=(0.95, 0.9, 0.66), snout=(1.05, 0.58, 0.36), bridge=0.65, taper=0.78, nose="bump",
              brow=12, eye=1.3, upper=2, lower=1, fang=1.3, cheek=False, top="gd", lip="gd", under="b", jaw=(0.95, 0.2))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, 0.9, 1.25, 0.38)
    # Sonnenblume rund um den Kopf: brauner Samenkranz, zwei Reihen Blütenblätter
    c = k.p((-0.3, 0, 0.36))
    x = norm(k.dir((1, 0, 0.05)))
    y = (0, 1, 0)
    z = cross(x, y)
    d.joint("Flower", "Head", c)
    for i in range(4):
        d.add(f"fk{i}", "box", (0.5 + 0.02 * i, 2.7, 2.7 * math.tan(math.pi / 8)), c, mmul(cols(x, y, z), roll(45 * i)), "gdd", "Flower")
    for ring, (m, off, r0, L, W, bk) in enumerate(((12, 0, 1.05, 2.45, 1.0, 0.42), (12, 15, 1.1, 1.75, 0.8, 0.12))):
        for i in range(m):
            a = math.radians(off + 90 + 360 * i / m)
            o = vadd(vmul(y, math.cos(a)), vmul(z, math.sin(a)))
            v = norm(vsub(o, vmul(x, bk)))
            nr = norm(vadd(x, vmul(o, bk)))
            p = vadd(vadd(c, vmul(o, r0)), vmul(x, -0.12 + 0.2 * ring))
            if ring == 0:
                feather(d, f"fa{i}", p, v, nr, L, W, 0.14, "am", "am" if i % 2 else "bd", "Flower", body=0.55)
            else:
                blade(d, f"fb{i}", p, vadd(p, vmul(v, L)), W, nr, 0.14, "bd", "Flower")
    for sd, s in SIDES:                                          # Blattknospen als Hörner
        a = k.p((0.02, s * 0.3, 0.62))
        v = norm(k.dir((-0.25, s * 0.45, 1)))
        crystal(d, f"kn{sd}", a, v, 1.25, 0.42, "gl", "Head", tip_role="gd", cut=0.45)
        d.beam(f"ks{sd}", vadd(a, vmul(v, -0.1)), vadd(a, vmul(v, 0.35)), 0.52, 0.52, "gd", "Head", up=(1, 0, 0))
    # Flügel aus riesigen Sonnenblumenblättern
    Sh, E, W = (0.75, 0.95, 5.55), (-0.1, 2.5, 6.5), (0.1, 3.9, 7.7)
    nr = norm((0.66, 0.6, 0.2))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    top, low = fit((-0.05, 0.55, 1.0)), fit((-1.0, 0.55, -0.6))
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        S_, E_, W_, n = (mirror(p, s) for p in (Sh, E, W, nr))
        d.joint(jw, "Body", S_), d.joint(jt, jw, W_)
        d.beam(f"wa{sd}", S_, E_, 0.6, 0.6, "gd", jw, extend=0.3)
        d.beam(f"wb{sd}", E_, W_, 0.48, 0.48, "gd", jw, extend=0.2)
        for t in range(2):
            d.box(f"wk{sd}{t}", (0.95,) * 3, W_, "gdd", jt, rot=rot(roll(45 * t), pitch(45 * t), yaw(45 * s)))
        for i in range(7):
            t = i / 6
            v = norm(vadd(vmul(top, 1 - t), vmul(low, t * 1.1)))
            p = W if i < 5 else vlerp(W, Sh, 0.42 + 0.3 * (i - 5))
            L = (4.6, 5.0, 5.0, 4.7, 4.3, 4.0, 3.3)[i]
            a = mirror(vadd(p, vmul(nr, 0.05 * i)), s)
            v = mirror(v, s)
            j = jt if i < 5 else jw
            r = ("gl", "gd") if i > 4 else ("bd", "am") if i % 2 else ("am", "bd")          # nahe am Leib grüne Kelchblätter
            feather(d, f"wf{sd}{i}", a, v, n, L, 1.5, 0.14, *r, j, body=0.62)
    drake_legs4(d, -1.75, 1.2, 0.82, 3.95, 1.15, toes=2, claw=0.32, dark="gd", nail="bd", wf=1.05)
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)
    for sd, s in SIDES:                                          # Blüte an der Schulter
        for i, (px, py, pz, r) in enumerate(((1.15, 1.1, 4.5, 0.95),)):
            for t in range(2):
                d.box(f"bl{sd}{i}{t}", (r, 0.3 + 0.03 * t, r), (px, py * s, pz), "am", rot=pitch(45 * t))
            d.box(f"bk{sd}{i}", (r * 0.42, 0.42, r * 0.42), (px, py * s, pz), "gdd", rot=pitch(22))
    # Samenkapsel mit Blüte am Schwanz
    e = P[0]
    v = norm(vsub(P[0], P[1]))
    ball(d, "sk", vadd(e, vmul(v, 0.35)), 0.62, "gdd", S[0]["j"], rot=rot_x_to_dir(v), simple=True)
    mane(d, "sm", vadd(e, vmul(v, 0.1)), vmul(v, -1), (0, 1, 0), 0.35, 1.6, 7, 0.9, ("am", "bd"), S[0]["j"], back=0.75, th=0.14)
    return finish(d, first=("zn", "bk", "hut", "hlt", "hno", "hau"),
                  never=("wf", "wa", "wb", "fa", "fk", "sb", "lth", "ltk", "lsh", "vth", "vtk", "vsh", "lfe", "hsk", "hsn"))

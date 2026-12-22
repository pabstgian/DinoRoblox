"""Hibermaw – Hybrid Hoarfang + Cindermaw, Legendary. Müder Bärendrache, viel zu früh geweckt: sitzt rund da und gähnt.

Erkennungsmerkmal: riesiges gähnendes Maul mit Glut im Rachen. Runder Bärenkörper mit einem dicken Pelzkragen, Schnee auf Kopf, Schultern
und Rücken. Zwei dicke dunkle Flügel hängen wie Decken über den Schultern, die Pranken ruhen auf dem hellen Bauch. Stummelschwanz mit Eiszapfen.
Gelenke: Neck, Wing/WingTip, FrontUpper/FrontLower/FrontFoot, LegUpper/Foot, Tail1.
"""
from dragons._bausteine import *

PAL = palette(
    (0.82, 0.55, 0.32),            # g   Haselnuss
    light=(1.0, 0.76, 0.45),       # gl  Honigbraun (Pelzkragen)
    dark=(0.46, 0.27, 0.20),       # gd  Kastanie (Flügel, Pranken)
    darker=(0.27, 0.15, 0.14),     # gdd Dunkelbraun
    belly=(1.0, 0.91, 0.74),       # b   Creme
    belly_dark=(0.62, 0.90, 1.0),  # bd  Eis
    mouth=(1.0, 0.42, 0.36),
    mouth_dark=(0.62, 0.10, 0.09), # pd  Rachen
    teeth=(0.98, 0.99, 1.0),       # w   Schnee, Zähne
    eye=(1.0, 0.62, 0.12),         # am  Glut
)


def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13, n="a"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"{n}u{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"{n}v{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"{n}w{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")


def rund(d, name, c, n, r, th, role, j="Body", mat=None, up=(0, 0, 1)):
    """Runde Scheibe (Achteck) aus vier gedrehten Quadern um die Normale n."""
    n = norm(n)
    u = norm(vsub(up, vmul(n, dot(up, n))))
    R0 = cols(u, cross(n, u), n)
    for e in range(4):
        d.add(f"{name}{e}", "box", (r * 2, r * 0.83, th - 0.015 * e), c, mmul(R0, yaw(45 * e)), role, j, material=mat)


def build():
    d = Dino("Hibermaw", PAL, "Sauropod", 0.93)
    d.joint("Body", "Root", (-0.5, 0, 3.2)), d.joint("Neck", "Body", (0.3, 0, 6.2)), d.joint("Tail1", "Body", (-2.6, 0, 1.1))
    # Runder Bärenkörper: fünf Trommeln übereinander, oben leicht nach vorne gebeugt
    for i, (x, z, r, th, a) in enumerate(((-0.6, 0.8, 2.35, 1.6, 0), (-0.5, 2.05, 2.65, 1.6, 0), (-0.5, 3.35, 2.62, 1.6, -3), (-0.42, 4.6, 2.42, 1.5, -8), (-0.15, 5.65, 2.05, 1.3, -14))):
        rund(d, f"ko{i}", (x, 0, z), mvec(pitch(a), (0, 0, 1)), r, th, "g", up=(1, 0, 0))
    d.box("bu0", (0.6, 2.1, 4.3), (2.02, 0, 3.05), "b", rot=pitch(-3))      # heller Bauch: zwei grosse Platten
    d.box("bu1", (0.6, 2.9, 2.4), (1.86, 0, 2.35), "b")
    k = dhead(d, (1.0, 0, 7.15), pitch(13), 2.2, parent="Neck", jaw_open=54, skull=(1.0, 1.1, 0.78), snout=(0.8, 0.72, 0.4), bridge=0.75, taper=0.86,
              nose="bump", brow=None, eye=1.2, upper=2, lower=0, fang=1.1, tooth=0.2, cheek=False, top="gd", lip="gd", under="b", jaw=(0.98, 0.24))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hsktop"))
    W = 1.1
    eyes(d, k, W, 1.5, 0.4)
    for p in d.parts:
        if p.name in ("hroof", "hji"):
            p.role = "pd"
        if p.name in ("hsna", "hsnb", "hjw"):                    # helle Bärenschnauze
            p.role = "b"
        if p.name == "hno":
            p.role = "gdd"
    # Glut im Rachen: leuchtende Kehle, davor glimmende Zunge
    k.box("ra", (0.34, 0.94, 0.8), (-0.08, 0, -0.3), "pd", r=pitch(-27))
    k.box("rb", (0.3, 0.76, 0.62), (0.13, 0, -0.33), "am", r=pitch(-27))
    k.box("rc", (0.62, 0.5, 0.16), (0.46, 0, 0.075), "am", jaw=True)
    k.box("rd", (0.66, 0.46, 0.08), (0.5, 0, -0.05), "am")
    for sd, s in SIDES:
        k.box(f"gl{sd}", (0.06, 0.05, 0.07), (0.735, s * (W / 2 - 0.01), 0.36), "w")            # Augenglanz
        # schwere Lider: decken die obere Hälfte der Augen und fallen nach aussen ab, darunter müde Tränensäcke
        k.box(f"li{sd}", (0.66, 0.34, 0.26), (0.65 + 0.1 - 0.33, s * (W / 2 + 0.1 - 0.17), 0.535), "g", r=rot(roll(-13 * s), pitch(12)))
        k.box(f"lj{sd}", (0.56, 0.3, 0.1), (0.65 + 0.07 - 0.28, s * (W / 2 + 0.07 - 0.15), 0.2), "gd", r=rot(roll(-9 * s), pitch(8)))
        k.add(f"st{sd}", "pyramid", (0.2, 0.2, 0.36), (1.32, s * 0.25, 0.17), "w", True)        # Hauer unten
        a, o = k.p((-0.1, s * 0.47, 0.62)), norm(k.dir((-0.1, s * 0.75, 0.8)))                   # Pelzohren, Hörner dazwischen
        d.beam(f"oa{sd}", a, vadd(a, vmul(o, 0.95)), 1.1, 0.5, "g", "Head", up=(1, 0, 0), extend=0.15)
        a = vadd(a, (0.24, 0, 0))
        d.beam(f"ob{sd}", a, vadd(a, vmul(o, 0.72)), 0.66, 0.2, "b", "Head", up=(1, 0, 0))
        a, m, e = k.p((0.02, s * 0.2, 0.75)), k.p((-0.04, s * 0.24, 1.12)), k.p((-0.24, s * 0.26, 1.36))
        d.beam(f"ho{sd}", a, m, 0.55, 0.55, "bd", "Head", extend=0.1)
        d.beam(f"hp{sd}", m, e, 0.42, 0.42, "bd", "Head", extend=0.12)
    # Schneehaube auf dem Kopf
    k.box("sc", (0.92, 0.98, 0.2), (0.12, 0, 0.84), "w")
    k.box("sd", (0.6, 0.62, 0.18), (0.08, 0, 0.98), "w")
    k.box("se", (0.2, 0.34, 0.26), (0.6, 0.12, 0.74), "w")
    k.box("sg", (0.2, 0.24, 0.18), (0.6, -0.26, 0.78), "w")
    # Pelzkragen: genau ein dicker Ring
    c, x = (0.32, 0, 6.15), norm((0.5, 0, 0.87))
    z = norm(vsub((0, 0, 1), vmul(x, x[2])))
    pr = lambda a, r: vadd(c, vadd((0, r * math.cos(a), 0), vmul(z, r * math.sin(a))))  # noqa: E731
    for i in range(10):
        a, b = (math.radians(36 * (i + e) - 18) for e in (0, 1))
        d.beam(f"pr{i}", pr(a, 1.75), pr(b, 1.75), 1.1, 1.0 + 0.03 * (i % 2), "gl", "Neck", up=vsub(pr((a + b) / 2, 1), c), extend=0.12)
    # Schneedecke: Rücken in drei grossen Platten, Schultern je eine, Tropfnasen nach vorne
    for i, (x, z, w, h, a) in enumerate(((-2.2, 5.95, 2.9, 1.5, 32), (-2.85, 4.8, 3.3, 1.6, 12), (-3.1, 3.5, 2.8, 1.5, 3))):
        d.box(f"sn{i}", (0.8, w, h), (x, 0, z), "w", rot=pitch(-a))
    for i, (y, h) in enumerate(((-0.95, 0.9), (0.05, 0.5), (0.95, 1.2))):
        d.box(f"so{i}", (0.6, 0.75, h), (-3.13, y, 2.75 - h / 2 + 0.2), "w")
    for sd, s in SIDES:
        n = norm((0.3, 0.55 * s, 1))
        rund(d, f"ss{sd}", (0.3, 2.62 * s, 5.72), n, 1.2, 0.72, "w", up=(1, 0, 0))
        for i, (x, y, h) in enumerate(((1.3, 2.3, 0.7), (1.1, 3.05, 1.15), (0.4, 3.6, 0.75))):
            d.box(f"sf{sd}{i}", (0.45, 0.55, h), (x, y * s, 5.4 - 0.18 * i - h / 2), "w", rot=yaw((10, 40, 75)[i] * s))
    # Flügel als dicke Decken
    u, v = norm((-0.62, 0.74, -0.16)), norm((0.06, 0.16, -1.0))
    nr = norm(cross(v, u))
    Sh = (-0.5, 2.0, 6.0)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        P = lambda a, b, o=0.0: M(vadd(Sh, vadd(vmul(u, a), vadd(vmul(v, b), vmul(nr, o)))))  # noqa: E731
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", P(0, 0)), d.joint(jt, jw, P(1.5, 0))
        d.beam(f"wa{sd}", P(-0.4, 0), P(2.6, 0), 1.0, 1.0, "gdd", jw, extend=0.1)
        d.beam(f"ws{sd}", vadd(P(-0.2, 0), (0, 0, 0.5)), vadd(P(2.4, 0), (0, 0, 0.5)), 0.9, 0.4, "w", jw)
        for i, (a, h) in enumerate(((0.7, 0.7), (1.4, 1.05), (2.1, 0.6))):                       # Schnee tropft über die Flügelkante
            d.box(f"wd{sd}{i}", (0.42, 1.12 - 0.04 * i, h), vadd(P(a, 0), (0, 0, 0.62 - h / 2)), "w", jw, rot=cols(M(u), M(nr), cross(M(u), M(nr))))
        d.spike(f"wc{sd}", 0.5, 1.0, P(2.6, -0.1), M(vadd(u, (0, 0, 0.9))), "bd", jw)
        A, B, C, D, E = P(-0.3, 0), P(2.5, 0), P(4.2, 4.75), P(2.0, 5.3), P(-0.5, 4.9)             # eine glatte, dicke Decke
        for n, q, j in (("wm", (A, E, D), jw), ("wn", (A, D, B), jt), ("wo", (B, D, C), jt)):
            tri(d, f"{n}{sd}", *q, 0.6, "gd", j)
        for i, t in enumerate((D, C)):
            d.beam(f"wf{sd}{i}", B, t, 0.46, 0.9, "gdd", jt, up=M(nr), extend=0.2)
            d.spike(f"wt{sd}{i}", 0.5, 0.8, t, vsub(t, B), "bd", jt)
        # Arme: Pranken auf dem Bauch
        A, B, H = M((0.5, 2.15, 5.0)), M((1.5, 2.6, 3.7)), M((2.45, 1.15, 3.3))
        ju, jl, jf = f"FrontUpper{sd}", f"FrontLower{sd}", f"FrontFoot{sd}"
        d.joint(ju, "Body", A), d.joint(jl, ju, B), d.joint(jf, jl, H)
        d.beam(f"aa{sd}", A, B, 1.5, 1.5, "g", ju, extend=0.7)
        d.beam(f"ab{sd}", vlerp(B, H, 0.4), H, 1.15, 1.2, "g", jl)
        d.box(f"ah{sd}", (1.1, 1.25, 1.35), vadd(H, (0.1, -0.3 * s, -0.05)), "gd", jf, rot=yaw(-20 * s))
        for t in range(3):
            d.spike(f"ac{sd}{t}", 0.3, 0.55, vadd(H, (0.58, (0.15 - 0.36 * t) * s, -0.3)), (0.7, -0.15 * s, -0.75), "w", jf)
        # Beine: Schenkel breit, Füsse flach nach vorne
        H, K, F = M((-0.2, 1.7, 1.3)), M((1.5, 2.2, 1.3)), M((2.1, 2.25, 0.4))
        ju, jf = f"LegUpper{sd}", f"Foot{sd}"
        d.joint(ju, "Body", H), d.joint(jf, ju, K)
        rund(d, f"la{sd}", (0.55, 2.3 * s, 1.65), (0.12, s, 0.1), 1.62, 1.5, "g", ju)      # runde Keule
        d.box(f"lf{sd}", (2.0, 1.6, 0.8), vadd(F, (0.45, 0, 0)), "gd", jf)
        d.box(f"lw{sd}", (1.0, 1.25, 0.26), vadd(F, (0.3, 0, 0.47)), "w", jf)                     # eingeschneite Füsse
        d.box(f"lx{sd}", (0.7, 0.7, 0.22), vadd(F, (0.15, 0.1 * s, 0.66)), "w", jf)
        for t in range(3):
            d.spike(f"lz{sd}{t}", 0.42, 0.66, vadd(F, (1.4, 0.5 * (t - 1), -0.12)), (1, 0, -0.15), "w", jf)
    # Stummelschwanz mit Eiszapfen
    d.box("ta", (1.5, 1.7, 1.5), (-3.1, 0, 1.05), "g", "Tail1", rot=pitch(-10))
    d.box("tb", (1.1, 1.3, 0.3), (-3.15, 0, 1.85), "w", "Tail1", rot=pitch(-10))
    e = (-3.7, 0, 1.2)
    for i, (v, L, w) in enumerate((((-1, 0, 0.25), 1.5, 0.52), ((-0.8, 0.6, 0.5), 1.2, 0.46), ((-0.8, -0.6, 0.5), 1.2, 0.46), ((-0.7, 0, 0.95), 1.1, 0.42), ((-0.95, 0, -0.3), 0.9, 0.38))):
        crystal(d, f"ez{i}", vadd(e, (0.1, 0, 0)), v, L, w, "bd", "Tail1", tip_role="w")
    return finish(d, first=("wd", "lx", "hgl", "hsg", "ac"), never=("hau", "hsk", "hsn", "hra", "hrb", "hli", "hj", "w", "sn", "ss", "ko", "aa", "ab", "ah", "la", "lf", "oa", "ho", "bu", "pr"), keep=157)

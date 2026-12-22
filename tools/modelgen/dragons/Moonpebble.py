"""Moonpebble – Hybrid Lunapup + Pebblit, Common. Sitzendes Drachenbaby, der Kopf reckt sich neugierig nach oben.

Erkennungsmerkmal: eine Reihe runder Mondsteine vom Nacken bis zum Schwanz, die wie Mondphasen wachsen (Sichel, Halbmond, Vollmond);
der letzte ist der grosse Mondkiesel an der Schwanzspitze. Flügel wie zwei Halbmonde, runde Steinhörner.
Gelenke: Neck, Wing/WingTip, Leg*/Front*, Tail1..2.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.86, 0.64),             # g   Sandbeige
    light=(1.0, 0.95, 0.72),       # gl  Mondlicht (Flügel)
    dark=(0.22, 0.27, 0.62),       # gd  Nachtblau
    darker=(0.12, 0.14, 0.38),     # gdd tiefe Nacht
    belly=(1.0, 0.95, 0.84),       # b   Creme
    belly_dark=(0.62, 0.66, 0.76), # bd  Kieselgrau
    mouth=(1.0, 0.48, 0.52),
    eye=(1.0, 0.93, 0.55),         # am  Mondschein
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

def polar(nr):
    """Flügelebene der linken Seite mit Normale nr: f(o, Winkel, r), Winkel 0 = oben, 90 = nach aussen/hinten, 180 = unten."""
    nr = norm(nr)
    e1 = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
    e2 = cross(e1, nr)

    def f(o, a, r, up=0.0):
        a = math.radians(a)
        return vadd(vadd(o, vmul(nr, up)), vadd(vmul(e1, r * math.cos(a)), vmul(e2, r * math.sin(a))))
    return f, nr

def rund(d, name, c, n, r, th, role, j="Body", mat=None, up=(0, 0, 1)):
    """Runde Scheibe (Achteck) aus vier gedrehten Quadern um die Normale n."""
    n = norm(n)
    u = norm(vsub(up, vmul(n, dot(up, n))))
    R0 = cols(u, cross(n, u), n)
    for e in range(4):
        d.add(f"{name}{e}", "box", (r * 2, r * 0.83, th - 0.015 * e), c, mmul(R0, yaw(45 * e)), role, j, material=mat)

def mond(d, i, c, r, phase, j, x, z):
    """Mondstein, hochkant auf dem Rücken: dunkle Scheibe, der beleuchtete Teil wächst mit phase 0..1."""
    rund(d, f"ms{i}", c, cross(z, x), r, 0.4, "bd" if phase < 1 else "am", j, up=x)
    if phase < 1:
        b = 1.7 * r * phase
        a = vadd(c, vmul(x, 0.89 * r - b / 2))
        d.add(f"ml{i}", "box", (b, r * (0.86 + 0.55 * phase), 0.54), a, cols(x, vmul(z, -1), cross(x, vmul(z, -1))), "am", j)


def build():
    d = Dino("Moonpebble", PAL, "Sauropod", 0.45)
    Q = [(-2.6, -5.0, 1.4, 0.5, 0.5), (-3.5, -3.7, 0.72, 0.66, 0.66), (-3.0, -1.4, 0.66, 0.98, 0.95), (-1.35, 0, 1.15, 1.6, 1.6), (-0.45, 0, 2.3, 1.5, 1.6),
         (0.2, 0, 3.4, 1.1, 1.15), (0.45, 0, 4.5, 0.9, 0.95)]
    S = leib(d, Q, 8, 2, 5, bevel=1.3, up=(-0.35, 0, 1), tails=2, necks=1, ring=None, fin=None)
    d.remove(lambda p: p.name in ("su0", "su1", "su2"))
    for i, q in enumerate(S):                                    # nachtblauer Rücken
        d.add(f"bk{i}", "box", (q["L"] * 1.06, q["w"] * 0.74, q["h"] * 0.3), q["at"](0, 0, q["h"] * 0.42), cols(q["x"], q["y"], q["z"]), "gd", q["j"])
    k = dhead(d, (0.5, 0, 4.55), pitch(20), 1.6, parent=S[-1]["j"], jaw_open=17, skull=(0.95, 0.98, 0.76), snout=(0.72, 0.62, 0.38), bridge=0.8, taper=0.84,
              nose="flat", brow=None, eye=1.3, upper=1, lower=0, fang=1.1, cheek=False, top="gd", lip="b", under="b")
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "hsnb0"))
    eyes(d, k, 0.98, 1.62, 0.4, pw=0.2)
    for sd, s in SIDES:                                          # kurze runde Steinhörner
        a, m, e = k.p((-0.1, s * 0.3, 0.68)), k.p((-0.24, s * 0.44, 1.12)), k.p((-0.5, s * 0.54, 1.42))
        d.beam(f"ho{sd}", a, m, 0.56, 0.56, "bd", "Head", extend=0.1)
        d.beam(f"hp{sd}", m, e, 0.42, 0.42, "bd", "Head", extend=0.16)
        k.blade(f"oh{sd}", (-0.15, s * 0.44, 0.36), (-0.75, s * 0.98, 0.42), 0.44, (0.35, 0, 1), 0.13, "gd")
    # Mondsteine: wachsen vom Nacken zum Schwanz
    for i, (n, dx, r, ph) in enumerate(((6, 0.1, 0.42, 0.5), (2, 0.35, 0.56, 0.75), (1, -0.05, 0.7, 1.0))):
        q = S[n]
        mond(d, i, q["at"](dx, 0, q["h"] * 0.55 + r * 0.62), r, ph, q["j"], q["x"], q["z"])
    a = k.p((0.34, 0, 0.98))                                     # der kleinste sitzt als Sichel auf der Stirn
    rund(d, "mt", a, k.dir((1, 0, 0.35)), 0.42, 0.3, "bd", "Head", up=k.dir((-0.35, 0, 1)))
    k.box("mu", (0.12, 0.17, 0.3), (0.46, -0.13, 1.0), "am", r=pitch(19))
    # Mondkiesel an der Schwanzspitze
    ball(d, "mk", vadd(Q[0][:3], (0.45, -0.45, 0.5)), 1.0, "am", S[0]["j"], simple=True)
    # Flügel: zwei Halbmonde, gerade Kante vorne
    f, nr = polar((0.7, 0.62, 0.15))
    Sh, C = (-0.35, 0.55, 3.0), (-0.75, 1.75, 4.2)
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        M = lambda p: mirror(p, s)  # noqa: E731
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(C))
        d.beam(f"wa{sd}", M(Sh), M(C), 0.42, 0.42, "gd", jw, extend=0.25)
        A = [f(C, 18 + 45 * i, 2.2) for i in range(5)]
        for i in range(4):
            tri(d, f"wm{sd}{i}", M(C), M(A[i]), M(A[i + 1]), 0.16 + 0.03 * (i % 2), "gl", jt)
            d.beam(f"wr{sd}{i}", M(A[i]), M(A[i + 1]), 0.3, 0.3, "gd", jt, up=M(nr), extend=0.12)
        d.beam(f"we{sd}", M(A[0]), M(A[4]), 0.34, 0.36, "gd", jt, up=M(nr), extend=0.12)
        d.add(f"wk{sd}", "box", (0.55, 0.55, 0.32), M(f(C, 88, 1.2)), rot_to_dir(M(nr)), "bd", jt)       # Mondkrater
        # Hinterbein: sitzt, Fuss zeigt nach vorne
        H, K, F = M((-1.2, 0.75, 1.35)), M((-0.2, 1.15, 1.0)), M((-0.05, 1.15, 0.24))
        ju, jl = f"LegUpper{sd}", f"Foot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, K)
        d.beam(f"lt{sd}", H, K, 0.85, 1.25, "g", ju, extend=0.2)
        d.box(f"lf{sd}", (1.15, 0.8, 0.46), vadd(F, (0.15, 0, 0)), "gd", jl)
        # Vorderbein: gerade aufgestützt
        H, F = M((0.35, 0.62, 2.35)), M((0.95, 0.72, 0.24))
        ju, jl = f"FrontUpper{sd}", f"FrontFoot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, F)
        d.beam(f"vt{sd}", vadd(H, (0, 0, 0.25)), F, 0.62, 0.7, "g", ju, up=(1, 0, 0), extend=0.1)
        d.box(f"vf{sd}", (0.85, 0.74, 0.42), vadd(F, (0.16, 0, -0.02)), "gd", jl)
        for t in (-1, 1):
            d.spike(f"lc{sd}{t + 1}", 0.26, 0.42, vadd(M((-0.05, 1.15, 0.2)), (0.72, 0.2 * t, 0)), (1, 0, -0.2), "w", f"Foot{sd}")
            d.spike(f"vc{sd}{t + 1}", 0.24, 0.4, vadd(F, (0.58, 0.19 * t, -0.04)), (1, 0, -0.2), "w", jl)
    return finish(d, neon_names=("wm",), never=("hau", "hsk", "hsn", "w", "ms", "ml", "mk", "sb", "lt", "vt", "lf", "vf"))

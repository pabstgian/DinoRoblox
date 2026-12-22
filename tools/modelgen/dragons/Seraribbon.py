"""Seraribbon – Hybrid Serafyr + Ribbonar (Feuer + Eis), Legendary, Grösse 7. Bandschlange, die ohne Ende eine liegende Acht fliegt.

Erkennungsmerkmal: der Körper bildet eine liegende Acht (∞), Farben laufen von Sonnenorange am Kopf über Pink zu Violett am Schwanz.
Zwei Bandschleifen am Kopf, sechs kleine Bandflügel wie Wimpel, der Schwanz endet als zweigeteilter Wimpel.
Gelenke: Neck, Neck2, Tail1..4, drei Flügelpaare WingFrontL/R, WingMidL/R, WingBackL/R, BowL/R (Schleifen), PennantL/R (Wimpel).
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.56, 0.12),             # g   Sonnenorange
    light=(1.0, 0.88, 0.38),       # gl  Sonnengelb
    dark=(0.66, 0.26, 0.96),       # gd  Violett
    darker=(0.36, 0.12, 0.62),     # gdd tiefes Violett
    belly=(1.0, 0.95, 0.88),       # b   Seide
    belly_dark=(1.0, 0.24, 0.60),  # bd  Pink
    mouth=(1.0, 0.40, 0.36),       # p   Koralle
    mouth_dark=(0.86, 0.18, 0.80), # pd  Magenta
    eye=(1.0, 0.92, 0.35),         # am
)
LAUF = ("gd", "pd", "bd", "p", "g")                              # Farbverlauf Schwanz -> Kopf


def eyes(d, k, W, e=1.2, z=0.36, pup=0.12, ring="gdd"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh") or p.name in ("hroof", "hbrt", "hju"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pup * e, 0.09 * e, 0.19 * e), (x + 0.065 - pup * e / 2, s * (y + 0.07 - 0.045 * e), z), "k")


def band(d, name, P, n, W, th, roles, j, spitze=0.8):
    """Wehendes Band entlang P (Breite W am Anfang), Ende als Schwalbenschwanz."""
    m = len(P) - 1
    for i in range(m):
        plate(d, f"{name}{i}", P[i], vlerp(P[i], P[i + 1], 1.05), W * (1 + 0.1 * i), th + 0.03 * (i % 2), n(i), roles[min(i, len(roles) - 1)], j)
    v, q = norm(vsub(P[m], P[m - 1])), n(m - 1)
    si, w = norm(cross(q, v)), W * (1 + 0.1 * m)
    for e in (1, -1):
        a = vadd(P[m], vmul(si, e * w / 2))
        tri(d, f"{name}s{e + 1}", a, P[m], vadd(a, vmul(v, spitze)), th, roles[-1], j)


def build():
    d = Dino("Seraribbon", PAL, "Other", 0.53)
    X, N = norm((0.8, 0.6, 0)), norm((-0.6, 0.8, 0))         # Breite der Acht, Tiefe
    pt = lambda x, z, y: vadd(vadd(vmul(X, x), vmul(N, y)), (0, 0, 6 + z))  # noqa: E731
    a, b = 5.3, 2.35
    C = [pt(-2.1, -4.6, -1.0), pt(-1.85, -3.7, -1.0), pt(-1.05, -2.2, -1.0)]
    for i in range(1, 17):                                       # rechte Schlaufe, Mitte, linke Schlaufe
        t = math.pi * 2 * i / 17
        C.append(pt(a * math.sin(t), b * math.sin(2 * t), -0.95 + 1.9 * i / 17))
    C += [pt(0.8, 2.0, 1.0), pt(1.0, 3.6, 0.95), pt(1.6, 4.9, 0.75)]
    n = 34
    P = smooth(C, n)
    S = serpent(d, P, lambda u: (0.62 + 0.16 * min(1, u * 5), 0.72 + 0.6 * min(1, u * 5) - 0.3 * max(0, u - 0.85) / 0.15), body=(0.42, 0.62), tails=4, necks=2,
                up=(0, 0, 1), belly=None, ring=None, fin=None, loop=True, extend=0.3)
    for i, q in enumerate(S):                                    # Farbverlauf, helles Seidenband in der Mitte
        r = LAUF[min(4, int(q["u"] * 5))]
        next(p for p in d.parts if p.name == f"sb{i}").role = r
        d.add(f"sk{i}", "box", (q["L"] * 1.08, q["w"] * 1.14, q["h"] * 0.24), q["c"], cols(q["x"], q["y"], q["z"]), "gl" if q["u"] > 0.4 else "b", q["j"])
    for i, q in enumerate(S):                                    # Flammenzacken aussen an beiden Schlaufen
        if 5 < i < 29 and i % 3 == 0:
            x = dot(vsub(q["c"], (0, 0, 6)), X)
            m = vadd((0, 0, 6), vmul(X, math.copysign(3.2, x)))
            o = vsub(q["c"], m)
            o = norm(vsub(vsub(o, vmul(N, dot(o, N))), vmul(q["x"], dot(o, q["x"]))))
            p = vadd(q["c"], vmul(o, q["h"] * 0.42))
            blade(d, f"sz{i}", p, vadd(p, vadd(vmul(o, 1.0), vmul(q["x"], -0.65))), 0.85, N, 0.24, "g" if q["u"] < 0.45 else "gl" if q["u"] < 0.7 else "bd", q["j"])
    k = dhead(d, vadd(P[-1], (0.1, 0, -0.25)), pitch(-6), 1.85, parent=S[-1]["j"], jaw_open=18, skull=(0.92, 0.86, 0.64), snout=(1.0, 0.54, 0.34), bridge=0.68, taper=0.78, nose="bump",
              brow=14, eye=1.2, upper=2, lower=1, fang=1.3, cheek=False, top="bd", lip="bd", under="gl")
    eyes(d, k, 0.86, 1.4, 0.36)
    for i, (x, L) in enumerate(((0.15, 0.7), (-0.15, 0.95), (-0.42, 0.75))):                       # Flammenkamm von Serafyr
        k.blade(f"fk{i}", (x, 0, 0.6), (x - 0.45, 0, 0.62 + L), 0.42, (0, 1, 0), 0.2 + 0.03 * i, "gl" if i % 2 else "bd")
    for sd, s in SIDES:                                          # Bandschleifen: zwei Schlaufen, Knoten; Barteln
        jb = d.joint(f"Bow{sd}", "Head", k.p((-0.25, 0.36 * s, 0.6))) or f"Bow{sd}"
        jb = f"Bow{sd}"
        o, nn = k.p((-0.28, 0.42 * s, 0.66)), k.dir((0.8, -0.2 * s, 0.3))
        for e, (g, L) in enumerate(((68, 1.5), (18, 1.45))):
            v = (0, s * math.cos(math.radians(g)), math.sin(math.radians(g)))
            blade(d, f"bo{sd}{e}", vadd(o, vmul(v, L * 1.05)), o, 1.25, nn, 0.24 + 0.04 * e, "bd" if e else "gd", jb)
            blade(d, f"bi{sd}{e}", vadd(o, vmul(v, L * 0.86)), vadd(o, vmul(v, L * 0.3)), 0.62, nn, 0.34 + 0.04 * e, "gl", jb)
        d.box(f"bn{sd}", (0.5, 0.5, 0.5), o, "gl", jb, rot=rot(roll(45), pitch(35)))
        W_ = [k.p(p) for p in ((1.45, 0.24 * s, 0.2), (1.75, 0.75 * s, 0.35), (1.6, 1.3 * s, 0.05), (1.9, 1.75 * s, 0.2))]
        whisker(d, f"wh{sd}", W_, 0.17, "gl")
    # drei Flügelpaare: wehende Wimpel, quer zur Acht nach aussen und oben
    bk = vmul(X, -1)
    for nm, i, z, pal in (("WingFront", 31, 1.35, ("gd", "bd", "gl")), ("WingMid", 22, 1.1, ("bd", "gd", "gl")), ("WingBack", 11, 1.1, ("p", "g", "gl"))):
        q = S[i]
        for sd, s in SIDES:
            y, j = vmul(N, s), f"{nm}{sd}"
            d.joint(j, q["j"], vadd(q["c"], vmul(y, 0.4)))
            A = vadd(q["c"], vadd(vmul(y, 0.3), (0, 0, 0.1)))
            R = [A] + [vadd(A, vmul(vadd(vadd(vmul(y, yo), (0, 0, zo)), vmul(bk, xo)), 1.25 * z)) for yo, zo, xo in ((1.0, 0.75, 0.25), (1.95, 1.15, 0.95), (2.75, 1.05, 1.9))]
            nn = lambda e, R=R: norm(cross(vsub(R[e + 1], R[e]), vadd(bk, (0, 0, -0.55))))  # noqa: E731
            band(d, {"WingFront": "wf", "WingMid": "wm", "WingBack": "wb"}[nm] + sd, R, nn, 1.25 * z, 0.16, pal, j, spitze=1.0 * z)
    # Wimpelende: zwei Bänder
    e = P[0]
    for sd, s in SIDES:
        d.joint(f"Pennant{sd}", S[0]["j"], e)
        Z = ((0.05, 0.1), (-0.75, -0.95), (-1.9, -1.35), (-3.0, -1.0)) if s > 0 else ((0.0, 0.1), (0.15, -1.2), (-0.35, -2.3), (-1.3, -2.9))
        R = [vadd(e, vadd(vmul(X, x), vadd(vmul(N, 0.12 * s), (0, 0, z)))) for x, z in Z]
        band(d, f"pe{sd}", R, lambda e: N, 0.7, 0.2, ("gdd", "gd", "bd"), f"Pennant{sd}", spitze=1.0)
    return finish(d, neon_names=("wfL2", "wfR2", "wfLs", "wfRs", "wmL2", "wmR2", "wmLs", "wmRs", "wbL2", "wbR2", "wbLs", "wbRs"), never=("s", "wf", "wm", "wb", "pe", "bo", "bn", "hau", "hsk", "hsn", "hbw"))

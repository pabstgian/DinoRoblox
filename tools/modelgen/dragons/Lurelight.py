"""Lurelight – Hybrid Flarelet + Abyssling (Feuer + Eis), Rare, Grösse 3. Schwebender Aal-Drache mit leuchtendem Kugelbauch.

Erkennungsmerkmal: der dicke runde Bauch leuchtet wie ein Leuchtturm (Flarelet) und scheint durch vier Rippenbögen. Leuchtangel über
der Stirn (Abyssling), zweite kleine Laterne am Schwanz, grosse runde Rochenflügel. Korallenrosa mit tiefblauem Rücken.
Gelenke: Neck, Neck2, Lure (Angel), Wing/WingTip, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.50, 0.50),             # g   Korallenrosa
    light=(1.0, 0.70, 0.64),       # gl  helles Rosa
    dark=(0.86, 0.24, 0.42),       # gd  Beerenrot
    darker=(0.12, 0.20, 0.62),     # gdd Tiefblau
    belly=(1.0, 0.92, 0.80),       # b   Creme
    belly_dark=(0.24, 0.44, 0.96), # bd  Meerblau
    mouth=(0.92, 0.28, 0.44),
    eye=(1.0, 0.90, 0.36),         # am  warmes Licht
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


def build():
    d = Dino("Lurelight", PAL, "Pterosaur", 0.43)
    P = smooth([(-4.7, 0, 4.5), (-4.4, 0, 3.4), (-3.4, 0, 2.75), (-2.2, 0, 3.0), (-1.0, 0, 3.55), (0.3, 0, 3.7), (1.3, 0, 4.0), (1.85, 0, 4.9), (1.5, 0, 5.85), (1.95, 0, 6.65)], 11)
    S = serpent(d, P, prof((0, 0.24, 0.24), (0.25, 0.46, 0.46), (0.42, 0.85, 0.8), (0.55, 1.5, 1.05), (0.66, 1.35, 1.0), (0.78, 0.74, 0.78), (1, 0.6, 0.64)),
                body=(0.42, 0.66), tails=3, necks=2, ring=None, fin=None)
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su3", "su4", "su5", "su6"))
    for i, q in enumerate(S):                                    # tiefblauer Rücken
        d.add(f"rk{i}", "box", (q["L"] + 0.12, q["w"] * 0.8, 0.16), q["at"](0, 0, q["h"] * 0.5), cols(q["x"], q["y"], q["z"]), "gdd", q["j"])
    for i in (2, 4, 8, 10):
        q = S[i]
        blade(d, f"zn{i}", q["at"](0.15, 0, q["h"] * 0.5), q["at"](-0.4, 0, q["h"] * 0.5 + 0.62), 0.6, q["y"], 0.14, "bd", q["j"])
    # Kugelbauch mit Rippenbögen
    c = (-0.05, 0, 2.75)
    ball(d, "bu", c, 1.13, "am")
    for i, x in enumerate((-0.93, -0.32, 0.32, 0.93)):
        R = (1.5 ** 2 - x * x) ** 0.5 * 0.96
        for sd, s in SIDES:
            A = [vadd(c, (x, s * R * math.cos(math.radians(a)), R * math.sin(math.radians(a)))) for a in (42, -14, -70)]
            for t in range(2):
                d.beam(f"ri{sd}{i}{t}", A[t], A[t + 1], 0.24, 0.24, "g", "Body", up=(1, 0, 0), extend=0.16)
    d.beam("rm", vadd(c, (-1.05, 0, -1.36)), vadd(c, (1.05, 0, -1.36)), 0.95, 0.2, "gd")
    # Kopf
    k = dhead(d, vadd(P[-1], (0.05, 0, -0.22)), pitch(-6), 1.42, parent=S[-1]["j"], jaw_open=18, skull=(0.92, 0.88, 0.66), snout=(0.92, 0.56, 0.32), bridge=0.6, taper=0.74,
              nose="bump", brow=8, eye=1.4, upper=2, lower=1, fang=1.3, cheek=False, top="gdd", lip="gd", under="b")
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, 0.88, 1.4, 0.38)
    for sd, s in SIDES:                                          # Flossenohren
        k.blade(f"oh{sd}", (-0.12, s * 0.4, 0.36), (-0.95, s * 1.0, 0.62), 0.6, (0.35, 0, 1), 0.12, "gl")
    # Leuchtangel
    a = k.p((0.05, 0, 0.62))
    d.joint("Lure", "Head", a)
    L = smooth([a, vadd(a, (-0.25, 0, 0.95)), vadd(a, (0.45, 0, 1.75)), vadd(a, (1.55, 0, 1.75)), vadd(a, (2.15, 0, 1.05))], 5)
    for i in range(5):
        w = 0.24 - 0.025 * i
        d.beam(f"an{i}", L[i], L[i + 1], w, w, "gdd", "Lure", extend=w * 0.5)
    ball(d, "al", vadd(L[-1], (0.03, 0, -0.3)), 0.42, "am", "Lure", simple=True)
    # Rochenflügel: runde Scheibe, vorne Koralle, Rand tiefblau
    O = (0.35, 0.55, 4.0)
    u = norm((-0.12, 0.84, 0.52))
    w = (-0.72, 0.1, -0.62)
    w = norm(vsub(w, vmul(u, dot(u, w))))
    n = cross(w, u)

    def F(a, b, s, h=0.0):
        return mirror(vadd(O, vadd(vadd(vmul(u, a), vmul(w, b)), vmul(n, h))), s)
    R = [(0.0, -0.2), (1.1, -1.35), (2.5, -1.8), (3.8, -1.35), (4.5, -0.1), (4.2, 1.25), (3.1, 2.25), (1.7, 2.45), (0.1, 1.7)]
    H = (2.1, 0.2)
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", F(0, 0, s)), d.joint(jt, jw, F(2.1, 0, s))
        for i in range(8):
            tri(d, f"wm{sd}{i}", F(*H, s), F(*R[i], s), F(*R[i + 1], s), 0.1, "gdd" if i % 2 else "bd", jw if i in (0, 7) else jt)
        tri(d, f"wn{sd}", F(*H, s), F(*R[8], s), F(*R[0], s), 0.1, "gdd", jw)
        x, y, z = mirror(u, s), mirror(w, s), mirror(n, s)
        k2 = 2 ** -0.5
        for i, (e, ro, th) in enumerate(((3.1, "g", 0.18), (3.1, "g", 0.21), (1.35, "am", 0.29), (1.35, "am", 0.32))):   # Achteck in der Mitte
            x2, y2 = (x, y) if i % 2 == 0 else (vadd(vmul(x, k2), vmul(y, k2)), vadd(vmul(x, -k2), vmul(y, k2)))
            d.add(f"wd{sd}{i}", "box", (e * 0.76, e * 0.76, th), F(2.2, 0.25, s), cols(x2, y2, cross(x2, y2)), ro, jt)
        d.beam(f"wa{sd}", F(-0.1, 0.1, s), F(1.6, 0.2, s), 0.5, 0.36, "g", jw)
    # zweite Laterne am Schwanz
    q = S[0]
    ball(d, "tl", vadd(P[0], (0.0, 0, 0.34)), 0.42, "am", q["j"], simple=True)
    d.box("tk", (0.5, 0.5, 0.16), vadd(P[0], (0, 0, 0.0)), "gdd", q["j"])
    return finish(d, neon_names=("wd",), never=("wm", "wn", "wd", "ri", "an", "wa"))

"""Borealong – Hybrid Jadelong + Auroravel, Mythic. Langer Festdrache, der sich in zwei hohen Bögen aufwölbt.

Erkennungsmerkmal: ein Nordlicht-Vorhang aus gefalteten Lichtbahnen weht auf beiden Seiten am ganzen Rücken entlang (statt Flügeln).
Rentiergeweih aus Licht, Kragen und Barteln vom Festdrachen, am Schwanz ein Lichtfächer in fünf Farben.
Gelenke: Neck, Neck2, Leg*/Front*, Tail1..4, Fan (Schwanzfächer).
"""
from dragons._bausteine import *

PAL = palette(
    (0.96, 0.98, 1.0),             # g   Schneeweiss
    light=(0.36, 1.0, 0.72),       # gl  Mint
    dark=(0.40, 0.62, 1.0),        # gd  Polarblau
    darker=(0.14, 0.26, 0.42),     # gdd Polarnacht
    belly=(0.70, 0.96, 0.86),      # b   Mintbauch
    belly_dark=(0.66, 0.40, 1.0),  # bd  Violett
    mouth=(1.0, 0.30, 0.76),       # p   Magenta
    mouth_dark=(0.66, 0.12, 0.46),
    eye=(0.42, 0.96, 1.0),         # am  Polarlicht Türkis
)
LICHT = ("gl", "am", "p")


def eyes(d, k, W, e=1.2, z=0.36, pw=0.13):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def fit(v, n):
    """Richtung v in die Ebene mit Normale n legen."""
    return norm(vsub(v, vmul(n, dot(v, n))))


def bahn(d, name, A, B, dA, dB, LA, LB, fold, flip, j):
    """Lichtbahn zwischen A+dA*LA und B+dB*LB: zwei Felder und ein schräger Saum, um fold Grad gefaltet (wie bei Auroravel)."""
    q = lambda P, v, L, t: vadd(P, vmul(v, L * t))  # noqa: E731
    t0 = 0.0
    for n, (f, r) in enumerate(zip((0.34, 0.3, 0.36), LICHT)):
        t1 = t0 + f
        a0, a1, b0, b1 = q(A, dA, LA, t0), q(A, dA, LA, t1), q(B, dB, LB, t0), q(B, dB, LB, t1)
        p0, p1 = vlerp(a0, b0, 0.5), vlerp(a1, b1, 0.5)
        x = norm(vsub(p1, p0))
        w = vsub(vlerp(b0, b1, 0.5), vlerp(a0, a1, 0.5))
        h = vsub(w, vmul(x, dot(w, x)))
        W = vlen(h) * 1.06
        h = rotate_about(norm(h), x, fold)
        L = vlen(vsub(p1, p0))
        if n < 2:
            d.add(f"{name}{n}", "box", (L + 0.03, W, 0.08), vlerp(p0, p1, 0.5), cols(x, h, cross(x, h)), r, j)
        else:
            u = vmul(h, flip)
            d.add(f"{name}{n}", "wedge", (W, 0.08, L), vlerp(p0, p1, 0.5), cols(u, cross(x, u), x), r, j)
        t0 = t1


def build():
    d = Dino("Borealong", PAL, "Sprawler", 0.86)
    P = smooth([(-8.6, 0.2, 5.0), (-7.9, 0.4, 3.1), (-6.7, 0.35, 1.3), (-5.4, -0.1, 2.3), (-4.2, -0.4, 4.7), (-2.9, -0.3, 4.9), (-1.8, 0.1, 2.9), (-0.6, 0.35, 1.9),
                (0.5, 0.3, 3.1), (1.5, 0.0, 5.0), (2.8, -0.25, 5.0), (3.7, -0.2, 2.8), (4.7, 0, 1.5), (5.9, 0.1, 2.6), (6.2, 0, 4.7), (6.6, 0, 6.1)], 22)
    S = serpent(d, P, lambda u: (0.36 + 0.74 * min(1, u * 2.6) ** 0.8 - 0.16 * max(0, u - 0.8) * 5,) * 2, body=(0.42, 0.72), tails=4, necks=2, ring=None, fin=None)
    d.remove(lambda p: p.name in ("su0", "su1", "su2"))
    for i in range(3, 22, 3):                                    # Mint-Rauten an den Flanken
        q = S[i]
        for sd, s in SIDES:
            gem(d, f"mu{i}{sd}", q["at"](0, s * (q["w"] * 0.5 + 0.02), -0.06), q["x"], q["y"], 0.5, 0.09, "gd" if i % 2 else "p", q["j"])
    # Nordlicht-Vorhang: Wurzel links und rechts neben dem Grat, weht nach aussen oben
    a0, a1 = 3, 19
    for sd, s in SIDES:
        A, V, L = [], [], []
        for i in range(a0, a1 + 1):
            q, r = S[i - 1], S[i]
            z, y = norm(vadd(q["z"], r["z"])), norm(vadd(q["y"], r["y"]))
            A.append(vadd(P[i], vadd(vmul(z, q["h"] * 0.42), vmul(y, s * q["w"] * 0.3))))
            t = (i - a0) / (a1 - a0)
            V.append(norm(vadd(vadd(vmul(z, 0.55), (-0.25, 0, 0.75)), vmul(y, s * (0.8 + 0.18 * math.sin(i * 1.3))))))
            L.append((0.5 + 0.5 * min(1, max(0, (P[i][2] - 1.4) / 2.6))) * (1.1 + 1.6 * math.sin(math.pi * min(1, 0.12 + t * 0.88)) ** 0.7) * (1.06 if i % 2 else 0.94))
        for i in range(len(A) - 1):
            bahn(d, f"vo{sd}{i}", A[i], A[i + 1], V[i], V[i + 1], L[i], L[i + 1], (12 if i % 2 else -12) * s, 1 if i % 2 else -1, S[a0 + i]["j"])
    # Kopf
    k = dhead(d, vadd(P[-1], (0.2, 0, -0.1)), pitch(-3), 1.6, parent=S[-1]["j"], jaw_open=18, skull=(0.95, 0.96, 0.7), snout=(1.05, 0.64, 0.38), bridge=0.62, taper=0.84,
              nose=None, brow=14, eye=1.2, upper=2, lower=1, fang=1.5, cheek=False, top="gl", lip="p", under="b", jaw=(0.95, 0.2))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, 0.96, 1.4, 0.36, 0.13)
    xe = k.a["xe"]
    k.box("nz", (0.3, 0.5, 0.26), (xe - 0.12, 0, 0.42), "p")
    for sd, s in SIDES:
        antler(d, f"ge{sd}", k.p((-0.08, s * 0.28, 0.66)), (-0.7, 0.55 * s, 0.8), 3.0, 0.27, "am", "gl", side=s, twigs=3)
        a = k.p((xe - 0.15, s * 0.34, 0.2))
        whisker(d, f"ba{sd}", smooth([a, vadd(a, (0.35, 0.7 * s, 0.25)), vadd(a, (-0.1, 1.35 * s, -0.2)), vadd(a, (-0.9, 1.6 * s, -0.9))], 3), 0.15, "gl", tip_role="p")
    mane(d, "ma", k.p((-0.3, 0, 0.32)), k.dir((1, 0, 0)), (0, 0, 1), 0.58, 1.25, 9, 0.66, ("gl", "p", "gd"), "Head", back=0.9)
    # vier kurze Beine
    for q, nm, pre in ((S[4], ("LegUpper", "LegLower", "Foot"), "l"), (S[17], ("FrontUpper", "FrontLower", "FrontFoot"), "v")):
        for sd, s in SIDES:
            H = q["at"](0, s * q["w"] * 0.4, -0.15)
            K = (H[0] - 0.3, H[1] + 0.75 * s, max(0.75, H[2] - 0.45))
            F = (K[0] + 0.55, K[1] + 0.2 * s, 0.05)
            js = [f"{x}{sd}" for x in nm]
            d.joint(js[0], q["j"], H), d.joint(js[1], js[0], K), d.joint(js[2], js[1], F)
            d.beam(f"{pre}t{sd}", H, K, 0.6, 0.66, "g", js[0], extend=0.3)
            d.beam(f"{pre}s{sd}", K, F, 0.44, 0.46, "g", js[1], extend=0.2)
            d.box(f"{pre}f{sd}", (0.66, 0.56, 0.28), vadd(F, (0.08, 0, 0)), "gl", js[2])
            for i in range(2):
                d.spike(f"{pre}c{sd}{i}", 0.2, 0.46, vadd(F, (0.36, (i - 0.5) * 0.3, -0.04)), (1, (i - 0.5) * 0.4, -0.2), "p", js[2])
    # Lichtfächer in fünf Farben
    e = P[0]
    v = norm(vsub(P[0], P[1]))
    d.joint("Fan", S[0]["j"], e)
    d.box("fk", (0.5,) * 3, e, "gl", "Fan", rot=rot(roll(45), pitch(35)))
    nr = norm((0.45, -0.85, 0.2))
    x = fit(v, nr)
    y = cross(nr, x)
    for i, r in enumerate(("gl", "am", "gd", "bd", "p")):
        g = math.radians(-60 + 30 * i)
        w = vadd(vmul(x, math.cos(g)), vmul(y, math.sin(g)))
        feather(d, f"fe{i}", vadd(e, vmul(nr, 0.04 * i)), w, nr, 2.7 - 0.25 * abs(i - 2), 1.05, 0.12, r, r, "Fan", body=0.7)
    return finish(d, neon_names=("vo", "fe", "ge"), keep=170, never=("hau", "lfo", "vfo", "lfe", "ltk", "vtk", "vo", "fe", "ge", "sb", "fk"))

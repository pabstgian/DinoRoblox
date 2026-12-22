"""Geoslag – Hybrid Druzark + Slagback, Epic. Sehr breiter, flacher Panzerdrache, Beine seitlich, Kopf wie ein Rammbock.

Erkennungsmerkmal: drei aufgebrochene Schlackebrocken auf dem Rücken, innen glühen pinke Drusen. Kurze breite Flügel, gewölbt wie
zwei aufgeklappte Schalenhälften, vier Kristallstifte in einer Reihe auf der Stirn, schwerer Brocken mit Kristallfüllung am Schwanz.
Gelenke: Neck, Neck2, Wing/WingTip, vier Beine, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.52, 0.57, 0.68),            # g   Schiefergrau
    light=(0.72, 0.77, 0.87),      # gl  heller Schiefer
    dark=(0.32, 0.35, 0.46),       # gd  dunkler Schiefer
    darker=(0.17, 0.17, 0.26),     # gdd Schlacke
    belly=(1.0, 0.66, 0.90),       # b   Kristall hell
    belly_dark=(1.0, 0.50, 0.14),  # bd  Lavarand
    mouth=(0.96, 0.44, 0.50),
    teeth=(0.95, 0.95, 1.0),
    eye=(1.0, 0.25, 0.72),         # am  Kristall pink
)


def leib(d, Q, n, hip, chest, bevel=1.0, **kw):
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
    for i, q in enumerate(S):
        if q["w"] > bevel:
            d.add(f"rb{i}", "box", (q["L"] + 0.2, q["w"] * (1.16 + 0.03 * (i % 2)), q["h"] * 0.55), q["at"](0, 0, -0.04), cols(q["x"], q["y"], q["z"]), "gd", q["j"])
    return S


def eyes(d, k, W, e=1.2, z=0.36, pw=0.13):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def druse(d, n, c, R, H, nc=4, a0=0.0):
    """Aufgebrochener Brocken: fünf Schalenstücke um einen Glutkern, Kristalle ragen heraus."""
    for i in range(5):
        g = math.radians(a0 + 72 * i)
        o = (math.cos(g), math.sin(g), 0)
        h = H * (1.0, 0.72, 0.9, 0.66, 0.82)[i]
        a = vadd(c, vadd(vmul(o, R * 0.62), (0, 0, -0.15)))
        b = vadd(c, vadd(vmul(o, R * 1.02), (0, 0, h)))
        plate(d, f"dp{n}{i}", a, b, R * 1.16, R * 0.3, norm(vadd(o, (0, 0, -0.4))), "gdd" if i % 2 else "gd")
    d.box(f"dk{n}", (R * 1.42, R * 1.42, H * 0.72), vadd(c, (0, 0, H * 0.2)), "bd", rot=yaw(a0))
    crystal(d, f"dc{n}", vadd(c, (0, 0, H * 0.2)), (-0.05, 0, 1), H * 1.55, R * 0.42, "am", "Body", tip_role="b")
    for i in range(nc - 1):
        g = math.radians(a0 + 36 + 360 * i / (nc - 1))
        crystal(d, f"dd{n}{i}", vadd(c, (R * 0.32 * math.cos(g), R * 0.32 * math.sin(g), H * 0.2)), (0.55 * math.cos(g), 0.55 * math.sin(g), 1), H * 1.08, R * 0.32,
                "b" if i % 2 else "am", "Body", tip_role="am" if i % 2 else "b")


def build():
    d = Dino("Geoslag", PAL, "Sprawler", 0.62)
    Q = [(-6.6, 0, 1.75, 0.66, 0.62), (-5.5, 0, 1.15, 1.1, 0.8), (-4.2, 0, 1.2, 2.1, 1.05), (-2.6, 0, 1.45, 3.1, 1.4), (-0.4, 0, 1.6, 3.7, 1.6), (1.5, 0, 1.7, 3.2, 1.6),
         (2.6, 0, 2.15, 1.9, 1.45), (3.4, 0, 2.75, 1.35, 1.2), (4.0, 0, 3.15, 1.2, 1.1)]
    S = leib(d, Q, 11, 3, 5, bevel=1.7, tails=3, necks=2, ring=None, fin=None, belly=None)
    # Panzerbänder: helle Schuppenplatten quer über den Schwanz und Hals
    for i, q in enumerate(S):
        if q["w"] < 1.75:
            d.add(f"pb{i}", "box", (q["L"] * 0.55, q["w"] * 0.7, 0.2), q["at"](0, 0, q["h"] * 0.52), cols(q["x"], q["y"], q["z"]), "gd", q["j"])
    k = dhead(d, (3.95, 0, 2.9), pitch(4), 1.5, parent=S[-1]["j"], jaw_open=15, skull=(0.95, 1.12, 0.66), snout=(0.85, 0.82, 0.42), bridge=0.7, taper=0.94,
              nose=None, brow=12, eye=1.15, upper=2, lower=2, fang=1.3, cheek=False, top="gd", lip="gdd", under="gl", jaw=(0.95, 0.24))
    d.remove(lambda p: p.name in ("hroof", "hju", "hbrt"))
    eyes(d, k, 1.12, 1.4, 0.36)
    # Rammbock: schwere Stirn- und Nasenplatte
    k.box("ra", (0.36, 0.88, 0.5), (1.36, 0, 0.34), "gdd")
    k.box("rb", (0.42, 0.52, 0.28), (1.38, 0, 0.36), "gl")
    for sd, s in SIDES:
        k.box(f"rn{sd}", (0.44, 0.12, 0.12), (1.38, s * 0.35, 0.42), "k")
    # vier Kristallstifte in einer Reihe quer über der Stirn
    k.box("rs", (0.4, 1.2, 0.16), (0.02, 0, 0.72), "gdd")
    for i, y in enumerate((-0.48, -0.16, 0.16, 0.48)):
        crystal(d, f"st{i}", k.p((0.02, y, 0.74)), k.dir((-0.12, y * 0.5, 1)), 1.0 if i in (1, 2) else 0.82, 0.34, "am" if i % 2 else "b", "Head", tip_role="b" if i % 2 else "am",
                spin=0)
    # drei Drusen auf dem Rücken
    druse(d, 0, (1.0, 0, 2.45), 1.05, 1.35, 3, 20)
    druse(d, 1, (-1.1, 0, 2.35), 1.4, 1.75, 4, 50)
    druse(d, 2, (-3.2, 0, 1.95), 1.0, 1.25, 3, 0)
    # Schalenflügel: flache Kuppel aus sechs Feldern
    u, v = norm((-0.05, 0.88, 0.46)), norm((-0.93, 0.05, -0.32))
    n = norm(cross(v, u))
    n = n if n[2] > 0 else vmul(n, -1)
    A = (1.35, 1.45, 2.3)
    P = lambda a, b, h=0.0: vadd(A, vadd(vmul(u, a), vadd(vmul(v, b), vmul(n, h))))  # noqa: E731
    R = [P(0.0, 0.1), P(1.4, -1.1), P(3.5, -0.95), P(4.7, 0.5), P(3.7, 2.1), P(1.4, 2.0)]
    C = P(2.3, 0.5, 1.1)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(A)), d.joint(jt, jw, M(P(1.8, 0)))
        d.beam(f"wa{sd}", M(vadd(A, (0, -0.5, -0.4))), M(P(0.7, 0.1, 0.1)), 0.7, 0.6, "gd", jw)
        for i in range(6):
            a, b = R[i], R[(i + 1) % 6]
            tri(d, f"wm{sd}{i}", M(a), M(b), M(C), 0.2 + 0.03 * (i % 2), ("g", "gl")[i % 2], jt if i in (1, 2, 3) else jw)
            if i in (1, 2, 3):
                d.beam(f"wr{sd}{i}", M(a), M(b), 0.24, 0.3, "am", jt, extend=0.06)
        d.box(f"wk{sd}", (0.62, 0.62, 0.62), M(C), "am", jt, rot=rot(roll(45), pitch(35)))
    # Beine seitlich
    for x, nm, pre, w in ((-2.2, ("LegUpper", "LegLower", "Foot"), "l", 0.95), (1.75, ("FrontUpper", "FrontLower", "FrontFoot"), "v", 1.0)):
        for sd, s in SIDES:
            H, K, F = (mirror(p, s) for p in ((x, 1.4, 1.35), (x + (0.35 if pre == "v" else -0.35), 2.7, 1.5), (x + (0.7 if pre == "v" else -0.25), 3.25, 0.2)))
            ju, jl, jf = (f"{q}{sd}" for q in nm)
            d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
            d.beam(f"{pre}a{sd}", H, K, w * 1.05, w * 1.0, "g", ju, extend=0.18)
            d.beam(f"{pre}b{sd}", K, F, w * 0.78, w * 0.8, "g", jl, up=(1, 0, 0), extend=0.12)
            d.box(f"{pre}c{sd}", (w * 1.15, w * 0.95, 0.4), vadd(F, (0.2, 0, 0)), "gd", jf)
            for t in (-1, 0, 1):
                d.spike(f"{pre}d{sd}{t + 1}", 0.26, 0.46, vadd(F, (0.2 + w * 0.56, 0.3 * t, -0.05)), (1, 0.15 * t, -0.2), "w", jf)
    # Flankendornen
    for i, (x, y, L) in enumerate(((0.55, 2.1, 0.8), (-0.55, 2.15, 0.95), (-3.7, 1.35, 0.8))):
        for sd, s in SIDES:
            blade(d, f"fd{i}{sd}", (x, (y - 0.25) * s, 1.6), (x - 0.45, (y + L) * s, 1.75), 1.0, (0, 0, 1), 0.34, "gdd")
    # Schwanzbrocken: zwei Schalen, dazwischen Kristallfüllung
    c = (-7.2, 0, 2.2)
    for i, (z, a) in enumerate(((0.52, 0), (-0.52, 0))):
        d.box(f"ka{i}", (1.55, 1.75, 0.62), vadd(c, (0, 0, z)), "gdd", "Tail3", rot=pitch(14))
        d.box(f"kb{i}", (1.95, 1.2, 0.5), vadd(c, (0, 0, z)), "gd", "Tail3", rot=pitch(14))
    d.box("kc", (1.42, 1.38, 0.7), c, "am", "Tail3", rot=pitch(14))
    for i, g in enumerate((100, 180, 260)):
        o = (math.cos(math.radians(g)), math.sin(math.radians(g)), 0.05)
        crystal(d, f"kd{i}", vadd(c, vmul(o, 0.45)), o, 0.95, 0.34, "b", "Tail3", tip_role="am")
    return finish(d, never=("sb", "rb", "hau", "hsk", "hsn", "hbw", "hra", "wm", "wa", "dp", "dk", "dc", "la", "lb", "lc", "va", "vb", "vc", "ka", "kb"))

"""Narblade – Hybrid Narwyrm + Nightfin, Legendary. Schwertfisch-Drache, der im Bogen aus dem Wasser springt.

Erkennungsmerkmal: der Oberkiefer ist ein langes flaches Goldschwert, halb so lang wie der Körper. Hohe Rückenflosse, zwei lange
schmale Brustflossen als Flügel, grosse Mondsichel-Flosse am Schwanz, darunter spritzt die Welle auf.
Gelenke: FlipperFront/WingTip (Flügelflossen), FlipperBack (Bauchflossen), Arm L/R, Neck, Neck2, Tail1..4, Fluke, Splash.
"""
from dragons._bausteine import *

PAL = palette(
    (0.13, 0.28, 0.72),            # g   Marineblau
    light=(0.30, 0.66, 1.0),       # gl  Wellenblau (Flossenhaut)
    dark=(0.08, 0.16, 0.46),       # gd  tiefes Marine
    darker=(0.05, 0.08, 0.24),     # gdd Nacht
    belly=(0.95, 0.98, 1.0),       # b   Silberweiss
    belly_dark=(1.0, 0.76, 0.18),  # bd  Gold
    mouth=(0.96, 0.44, 0.54),
    eye=(0.35, 0.96, 1.0),         # am  Meeresleuchten
)


def leib(d, Q, n, hip, chest, bevel=1.0, round_role="g", **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), round_role, q["j"])
    return S

def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13, shine=False):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")
        if shine:
            k.box(f"ax{sd}", (0.07 * e, 0.06 * e, 0.07 * e), (x + 0.08 - pw / 2 * e, s * (y + 0.085 - 0.03 * e), z + 0.05 * e), "w", lod=LOD_DETAIL)

def scheibe(d, name, c, n, r, th, role, j, k=4, spin=0.0):
    """Runde Scheibe mit Normale n aus k gedrehten Quadern (3 = Sechseck, 4 = Achteck)."""
    n = norm(n)
    up = norm(vsub((0, 0, 1), vmul(n, n[2]))) if abs(n[2]) < 0.95 else (1, 0, 0)
    R0 = cols(up, cross(n, up), n)
    for i in range(k):
        d.add(f"{name}{i}", "box", (r * 2, r * 2 * math.tan(math.pi / (2 * k)), th), c, mmul(R0, yaw(180 / k * i + spin)), role, j)


def build():
    d = Dino("Narblade", PAL, "MarineReptile", 0.55)
    Q = [(-4.9, -1.5, 2.3, 0.42, 0.62), (-4.5, -1.1, 3.4, 0.58, 0.85), (-3.6, -0.55, 4.8, 0.95, 1.2), (-2.2, -0.1, 6.0, 1.45, 1.65), (-0.5, 0, 6.8, 1.75, 1.95), (1.2, 0, 7.2, 1.6, 1.75),
         (2.4, 0, 7.5, 1.12, 1.2), (3.3, 0, 7.95, 0.95, 1.0)]
    S = leib(d, Q, 13, 3, 5, tails=4, necks=2, ring=None, fin=None)
    for p in d.parts:                                            # silberner Bauch
        if p.name[:2] == "su":
            p.size = (p.size[0] * 1.1, p.size[1] * 1.1, p.size[2] + 0.2)
    for i in range(2, 11):                                       # Farbgrenze: goldene Seitenlinie mit Lichtpunkten
        q = S[i]
        if i % 2 == 0:
            for sd, s in SIDES:
                gem(d, f"li{sd}{i}", q["at"](0, s * (q["w"] * (0.58 if q["w"] > 1 else 0.5) + 0.02), -q["h"] * 0.02), q["x"], q["y"], 0.52, 0.14, "am", q["j"])
    # Kopf mit Schwert
    k = dhead(d, (3.4, 0, 7.75), pitch(7), 1.7, parent=S[-1]["j"], jaw_open=17, skull=(1.0, 0.86, 0.7), snout=(0.9, 0.56, 0.34), bridge=0.85, taper=0.86,
              nose=None, brow=17, eye=1.2, upper=2, lower=2, fang=1.2, cheek=False, top="gd", lip="b", under="b")
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, 0.86, 1.3, 0.38)
    xe = k.a["xe"]
    y0, y1, z = xe - 0.45, xe + 2.75, 0.22
    k.box("ga", (0.3, 0.78, 0.5), (y0 - 0.05, 0, z), "bd")                                            # Parierstange
    k.box("sw", (y1 - y0, 0.62, 0.15), ((y0 + y1) / 2, 0, z), "bd")                                   # flache Klinge
    k.blade("sx", (y1 - 0.02, 0, z), (y1 + 0.95, 0, z), 0.62, (0, 0, 1), 0.15, "bd")
    k.box("sg", (y1 - y0, 0.24, 0.36), ((y0 + y1) / 2, 0, z), "bd")                                   # Grat, damit das Schwert von der Seite trägt
    k.blade("sh", (y1 - 0.02, 0, z), (y1 + 0.75, 0, z), 0.36, (0, 1, 0), 0.24, "bd")
    k.box("sl", (y1 - y0 - 0.9, 0.1, 0.42), ((y0 + y1) / 2 + 0.25, 0, z), "am")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.22, s * 0.3, 0.6), (-1, s * 0.35, 0.42), 1.5, 0.27, 3, 14, (0, 1, 0), "bd", "w")
        k.blade(f"kf{sd}", (-0.1, s * 0.42, 0.35), (-1.0, s * 1.0, 0.2), 0.6, (0.35, 0, 1), 0.12, "gl")
        for i in range(2):                                       # Kiemen
            q = S[-1]
            k.blade(f"ki{sd}{i}", (-0.5 - 0.24 * i, s * 0.33, 0.2), (-0.62 - 0.24 * i, s * 0.35, -0.24), 0.14, (0, 1, 0), 0.06, "am", lod=LOD_DETAIL)
    # Rückenflosse: hohe Sichel hinter den Schultern
    A, B, C, T = (0.55, 0, 7.75), (-0.95, 0, 7.35), (-2.1, 0, 6.6), (-1.75, 0, 10.4)
    M = vlerp(vlerp(A, T, 0.52), (-3, 0, 10), 0.08)
    tri(d, "rf0", A, B, M, 0.2, "gl", "Body")
    tri(d, "rf1", B, C, M, 0.17, "gl", "Body")
    tri(d, "rf2", M, T, (-1.55, 0, 8.4), 0.18, "gl", "Body")
    tri(d, "rf3", M, (-1.55, 0, 8.4), C, 0.15, "gl", "Body")
    d.beam("rk0", vadd(A, (0.1, 0, -0.1)), M, 0.3, 0.3, "g", "Body", extend=0.05)
    d.beam("rk1", M, T, 0.24, 0.24, "g", "Body", extend=0.05)
    # Flügel: lange schmale Brustflossen, nach hinten geschwungen
    O, v = (0.75, 0.75, 7.35), norm((-0.92, 0.08, -0.38))
    L = [O, vadd(O, (0.15, 1.7, 1.55)), vadd(O, (-0.35, 3.5, 2.75)), vadd(O, (-1.5, 5.2, 3.45)), vadd(O, (-3.4, 6.8, 3.5))]
    CW = (1.9, 1.75, 1.45, 0.95, 0.0)
    for sd, s in SIDES:
        jw, jt = f"FlipperFront{sd}", f"WingTip{sd}"
        E = [mirror(p, s) for p in L]
        F = [mirror(vadd(p, vmul(v, c)), s) for p, c in zip(L, CW)]
        G = [vlerp(a, b, 0.52) for a, b in zip(E, F)]
        d.joint(jw, "Body", E[0]), d.joint(jt, jw, E[2])
        for i in range(4):
            jn = jw if i < 2 else jt
            w = 0.46 - 0.07 * i
            d.beam(f"we{sd}{i}", E[i], E[i + 1], w, w * 0.8, "bd" if i > 1 else "g", jn, extend=0.12)
            if i < 3:
                tri(d, f"wm{sd}{i}", E[i], E[i + 1], G[i + 1], 0.12, "gl", jn)
                tri(d, f"wn{sd}{i}", E[i], G[i + 1], G[i], 0.12, "gl", jn)
                tri(d, f"wo{sd}{i}", G[i], G[i + 1], F[i + 1], 0.09, "gd", jn)
                tri(d, f"wp{sd}{i}", G[i], F[i + 1], F[i], 0.09, "gd", jn)
            else:
                tri(d, f"wm{sd}{i}", E[3], E[4], F[3], 0.12, "gl", jn)
        # Bauchflossen und kleine Klauenarme
        j = d.joint(f"FlipperBack{sd}", S[4]["j"], (-2.6, 0.6 * s, 5.3))
        a = mirror((-2.5, 0.62, 5.4), s)
        blade(d, f"bf{sd}", a, vadd(a, (-1.5, 1.05 * s, -1.35)), 0.95, norm((0.55, 0.75 * s, 0.1)), 0.14, "gl", j)
        d.beam(f"bg{sd}", a, vadd(a, (-0.95, 0.85 * s, -0.75)), 0.24, 0.24, "g", j)
        j = d.joint(f"Arm{sd}", "Body", (0.9, 0.7 * s, 6.6))
        a, b, c = (mirror(p, s) for p in ((0.85, 0.75, 6.55), (0.75, 1.05, 5.65), (1.7, 1.05, 5.45)))
        d.beam(f"ar{sd}", a, b, 0.5, 0.62, "g", j, up=(1, 0, 0), extend=0.15)
        d.beam(f"af{sd}", b, c, 0.4, 0.42, "gd", j, extend=0.18)
        for t in (-1, 0, 1):
            d.spike(f"ac{sd}{t + 1}", 0.2, 0.5, vadd(c, (0.12, 0.16 * t, 0)), (1, 0.25 * t, -0.35), "bd", j)
    # Mondsichel-Flosse am Schwanz
    e, v = Q[0][:3], norm(vsub(Q[0][:3], Q[1][:3]))
    d.joint("Fluke", "Tail4", e)
    nr = norm(cross(v, (0.75, 0.6, 0.0)))
    u = norm(cross(nr, v))
    pt = lambda x, y: vadd(e, vadd(vmul(u, x), vmul(v, y)))  # noqa: E731
    for q in (-1, 1):
        nm = "ab"[q > 0]
        I, M1, M2, E1 = pt(0, -0.3), pt(q * 1.25, 0.3), pt(q * 0.95, 0.95), pt(q * 2.5, 1.75)
        tri(d, f"fl{nm}0", I, M1, pt(0, 0.7), 0.2, "g", "Fluke")
        tri(d, f"fl{nm}1", M1, M2, pt(0, 0.7), 0.12, "gl", "Fluke")
        tri(d, f"fl{nm}2", M1, E1, M2, 0.2, "gl", "Fluke")
        d.beam(f"fk{nm}", M1, pt(q * 2.3, 1.55), 0.24, 0.24, "bd", "Fluke", up=nr)
        d.beam(f"fm{nm}", pt(0, -0.25), M1, 0.3, 0.3, "g", "Fluke", up=nr, extend=0.1)
    # Welle: runder Teller mit Spritzkranz
    c = (-5.0, -1.6, -0.3)
    d.joint("Splash", "Root", c)
    scheibe(d, "wt", c, (0, 0, 1), 1.75, 0.3, "gl", "Splash", 4)
    scheibe(d, "wu", vadd(c, (0, 0, 0.1)), (0, 0, 1), 1.15, 0.3, "b", "Splash", 3)
    for i in range(8):
        a = math.radians(45 * i + 22)
        o = (math.cos(a), math.sin(a), 0)
        b = vadd(c, vadd(vmul(o, 1.4), (0, 0, 0.0)))
        blade(d, f"wy{i}", b, vadd(b, vadd(vmul(o, 0.8), (0, 0, 1.9 if i % 2 else 1.25))), 1.15, o, 0.2, "b" if i % 2 else "gl", "Splash")
    return finish(d, keep=148, never=("we", "wm", "wn", "wo", "wp", "rf", "rk", "fl", "hsk", "hsn", "hsw", "hsx", "hsg", "hau", "hav", "haw", "hbw", "hg", "sb", "ar", "af", "bf"))

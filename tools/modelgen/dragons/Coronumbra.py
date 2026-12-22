"""Coronumbra – Hybrid Eclipsar + Glassclaw, Mythic. Schleichender Zweibeiner mit langen Armen, Kopf tief vor einer schwarzen Sonne.

Erkennungsmerkmal: schwarze Sonnenscheibe mit glühendem Rand und Feuerkranz hinter den Schultern. Schmale Flügel aus schwarzen
Glasstreifen mit glühenden Kanten, vier Koronastrahlen am Kopf, lange Glutkrallen, der Schwanz endet als gespaltene Glasklinge.
Gelenke: Neck, Neck2, Sun (Scheibe), Wing/WingTip, ArmUpper/ArmLower/Hand, Leg*, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.21, 0.19, 0.27),            # g   Schwarz
    light=(1.0, 0.70, 0.18),       # gl  Korona-Gelb
    dark=(0.36, 0.33, 0.45),       # gd  Rauchglas
    darker=(0.08, 0.07, 0.12),     # gdd Tiefschwarz
    belly=(0.50, 0.46, 0.60),      # b   Glas hell
    belly_dark=(1.0, 0.36, 0.08),  # bd  Glutrot-Orange
    mouth=(1.0, 0.42, 0.14),
    teeth=(1.0, 0.94, 0.80),
    eye=(1.0, 0.56, 0.08),         # am  glühendes Orange
)


def leib(d, Q, n, hip, chest, bevel=1.0, body=None, **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), kw.get("role", "g"), q["j"])
    return S

def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")

def polar(nr):
    """Flügelebene der linken Seite mit Normale nr: f(o, Winkel, r), Winkel 0 = oben, 90 = nach aussen/hinten, 180 = unten."""
    nr = norm(nr)
    e1 = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
    e2 = cross(e1, nr)

    def f(o, a, r, up=0.0):
        a = math.radians(a)
        return vadd(vadd(o, vmul(nr, up)), vadd(vmul(e1, r * math.cos(a)), vmul(e2, r * math.sin(a))))
    return f, nr

def ferse(d):
    """Ferse minimal schmaler: kein Flackern gegen den Lauf."""
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)


def scheibe(d, name, c, R0, r, th, role, j, n=4):
    """Achteck-Scheibe aus n Streifen, je Streifen minimal anders dick."""
    for i in range(n):
        d.add(f"{name}{i}", "box", (2 * r, 2 * r * math.tan(math.pi / 2 / n), th - 0.012 * i), c, mmul(R0, yaw(180 / n * i)), role, j)


def build():
    d = Dino("Coronumbra", PAL, "Raptor", 0.54)
    Q = [(-8.3, 0, 4.7, 0.34, 0.34), (-7.2, 0, 3.4, 0.48, 0.48), (-5.6, 0, 2.7, 0.72, 0.72), (-3.8, 0, 3.0, 1.05, 1.05), (-2.2, 0, 3.6, 1.5, 1.55), (-0.7, 0, 3.6, 1.15, 1.2), (0.9, 0, 3.85, 1.85, 1.9),
         (2.3, 0, 3.95, 1.15, 1.2), (3.4, 0, 3.6, 0.94, 0.96), (4.2, 0, 3.05, 0.9, 0.9)]
    S = leib(d, Q, 14, 4, 7, bevel=1.3, tails=4, necks=2, ring=None, fin="am", fin_h=0.42, fin_every=1, belly="bd")
    d.remove(lambda p: p.name[:2] == "sf" and int(p.name[2:-1]) in (0, 2, 4, 6, 7, 8, 9, 13) or p.name in ("su0", "su1", "su2", "su3"))
    k = dhead(d, (4.25, 0, 2.8), pitch(-4), 1.66, parent=S[-1]["j"], jaw_open=17, skull=(0.95, 0.88, 0.62), snout=(1.1, 0.52, 0.33), bridge=0.72, taper=0.72,
              nose="bump", brow=24, eye=1.2, upper=3, lower=2, tooth=0.14, fang=1.4, cheek=False, top="gd", lip="bd", under="bd")
    d.remove(lambda p: p.name in ("hroof", "hbrt", "hju"))
    eyes(d, k, 0.88, 1.3, 0.34, "gd")
    for sd, s in SIDES:                                          # vier Koronastrahlen
        for i, (y, z, v, L) in enumerate(((0.26, 0.6, (-0.75, 0.35, 0.8), 1.75), (0.42, 0.42, (-0.9, 0.8, 0.22), 1.5))):
            a = (-0.15, y * s, z)
            v = norm(mirror(v, s))
            k.blade(f"ks{sd}{i}", a, vadd(a, vmul(v, L)), 0.42, (0.5, 0.4 * s, 0.8), 0.2, "gd")
            k.blade(f"kt{sd}{i}", vadd(a, vmul(v, L * 0.2)), vadd(a, vmul(v, L * 1.04)), 0.22, (0.5, 0.4 * s, 0.8), 0.27, "am")
    # schwarze Sonne
    nr = norm((1, 0, 0.12))
    C, R0 = (-0.75, 0, 6.95), cols(cross((0, 1, 0), nr), (0, 1, 0), nr)
    d.joint("Sun", "Body", (-0.7, 0, 4.2))
    for sd, s in SIDES:
        d.beam(f"so{sd}", (-0.3, 0.45 * s, 3.9), (-0.7, 1.3 * s, 5.3), 0.4, 0.5, "gd", "Sun", up=(1, 0, 0), extend=0.1)
    scheibe(d, "sr", C, R0, 2.75, 0.34, "am", "Sun")
    scheibe(d, "sd", C, R0, 2.42, 0.56, "gdd", "Sun")
    for i in range(14):
        a = 2 * math.pi * (i + 0.5) / 14
        o = mvec(R0, (math.cos(a), math.sin(a), 0))
        L = 1.75 if i % 2 == 0 else 1.05
        t = mvec(R0, (-math.sin(a), math.cos(a), 0))
        lean = 0.9 if i % 2 == 0 else -0.7                     # abwechselnd nach vorne und hinten: auch von der Seite ein Kranz
        blade(d, f"sf_{i}" if i % 2 == 0 else f"sh_{i}", vadd(C, vmul(o, 2.45)), vadd(C, vadd(vadd(vmul(o, 2.7 + L), vmul(nr, lean)), vmul(t, 0.4))), 0.98, nr, 0.22 + 0.02 * (i % 3), "bd" if i % 2 == 0 else "gl", "Sun")
    # Flügel aus schmalen Glasstreifen
    f, nw = polar((0.62, 0.70, 0.18))
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        O = (0.55, 1.0, 4.6)
        W = f(O, 62, 2.6)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(O)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(vadd(O, (0.05, -0.35, -0.3))), M(W), 0.5, 0.5, "g", jw, up=M(nw), extend=0.2)
        d.box(f"wk{sd}", (0.62,) * 3, M(W), "am", jt, rot=rot(roll(45), pitch(35)))
        for i, (a, L) in enumerate(((44, 5.2), (60, 5.7), (76, 5.4), (93, 4.7), (112, 3.9))):
            h = 0.05 * i
            p, q, e = f(W, a, 0.1, h), f(W, a, L * 0.72, h), f(W, a - 3, L, h)
            plate(d, f"wg{sd}{i}", M(p), M(q), 0.92, 0.14, M(nw), "gdd" if i % 2 == 0 else "gd", jt)
            blade(d, f"wt{sd}{i}", M(q), M(e), 0.92, M(nw), 0.14, "gd" if i % 2 == 0 else "b", jt)
            u = norm(cross(nw, vsub(q, p)))
            u = u if u[2] > 0 else vmul(u, -1)
            plate(d, f"we{sd}{i}", M(vadd(p, vmul(u, 0.42))), M(vadd(q, vmul(u, 0.42))), 0.17, 0.28, M(nw), "am", jt)
        # lange Schleicharme
        r = 0.7 if s < 0 else 0.0                                # rechter Arm weiter vorne
        A, B, H = (mirror(p, s) for p in ((1.05, 1.0, 3.9), (1.35 + 0.4 * r, 2.35, 3.5), (2.6 + r, 2.55, 0.85)))
        ju, jl, jh = f"ArmUpper{sd}", f"ArmLower{sd}", f"Hand{sd}"
        d.joint(ju, "Body", A), d.joint(jl, ju, B), d.joint(jh, jl, H)
        d.beam(f"au{sd}", vadd(A, (0, -0.3 * s, 0.1)), B, 0.72, 0.8, "g", ju, up=(1, 0, 0), extend=0.2)
        d.beam(f"al{sd}", B, H, 0.56, 0.62, "g", jl, up=(1, 0, 0), extend=0.24)
        blade(d, f"ae{sd}", vadd(B, (-0.1, 0, -0.2)), vadd(B, (-1.1, 0.25 * s, 0.75)), 0.7, (0, 1, 0), 0.24, "gd", jl)
        d.beam(f"ah{sd}", H, vadd(H, (0.7, 0, -0.4)), 0.72, 0.42, "gd", jh, extend=0.12)
        for i in range(3):
            a = vadd(H, (0.6, (i - 1) * 0.27, -0.32))
            blade(d, f"ak{sd}{i}", a, vadd(a, (1.75 - 0.25 * abs(i - 1), (i - 1) * 0.5, -0.42)), 0.32, (0.2, 0, 1), 0.2, "am", jh)
        u = 0.75 * s                                             # Schleichschritt
        drake_leg(d, sd, s, (-2.1, 0.75, 3.35), (-1.8 + 0.4 * u, 1.05, 1.9), (-2.1 + u, 1.15, 0.19), 1.12, dark="gd", nail="am", claw=0.42, toes=3, foot=1.1)
        gem(d, f"hs{sd}", (-2.1, 1.36 * s, 3.3), (0, 0, 1), (0, 1, 0), 0.95, 0.2, "am", f"LegUpper{sd}")
        gem(d, f"hv{sd}", (0.95, 1.12 * s, 4.1), (1, 0, 0.2), (0, 1, 0), 0.95, 0.2, "am", "Body")
    ferse(d)
    # gespaltene Glasklinge
    e = Q[0][:3]
    v = norm(vsub(e, Q[1][:3]))
    J = S[0]["j"]
    for i, (g, L) in enumerate(((20, 3.0), (-24, 2.3))):
        w = rotate_about(v, (0, 1, 0), g)
        blade(d, f"za{i}", vadd(e, vmul(v, -0.1)), vadd(e, vmul(w, L)), 0.85, (0, 1, 0), 0.24 + 0.03 * i, "gd", J)
        blade(d, f"zb{i}", vadd(e, vmul(v, 0.15)), vadd(e, vmul(w, L * 1.03)), 0.34, (0, 1, 0), 0.34 + 0.03 * i, "am", J)
    return finish(d, neon_names=("sf_", "sh_"), never=("sf_", "sr", "sd", "so", "sb", "w", "au", "al", "ah", "ak", "hjw", "hjb", "lfo", "lto", "z", "hau", "hsk", "hsn", "hbw", "hks", "lth", "ltk", "lsh", "lfe"), keep=158)

"""Cinderhum – Hybrid Fissuron + Humfrost, Epic. Winziger Kolibri-Drache, steht senkrecht in der Luft.

Erkennungsmerkmal: sehr lange nadelfeine Schnauze. Schokobrauner Leib mit Glutrissen und glühender Kehle, zwei nach hinten
geschwungene Schwirrflügel aus je fünf Eisfedern, breiter Fächerschwanz.
Gelenke: Neck, Neck2, Wing/WingTip, LegUpper/LegLower/Foot, Tail1, Fan (Schwanzfächer).
"""
from dragons._bausteine import *

PAL = palette(
    (0.62, 0.34, 0.21),            # g   Schokolade
    light=(0.52, 0.84, 1.0),       # gl  Eis
    dark=(0.36, 0.18, 0.12),       # gd  Zartbitter
    darker=(0.18, 0.09, 0.08),     # gdd Kruste
    belly=(0.95, 0.99, 1.0),       # b   Reif
    belly_dark=(0.22, 0.54, 0.95), # bd  Tiefeis
    mouth=(1.0, 0.46, 0.30),
    eye=(1.0, 0.52, 0.10),         # am  Glut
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
    for i, q in enumerate(S):                                    # Flanken runden
        if q["w"] > bevel:
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), "g", q["j"])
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


def bein(d, sd, s, H, K, A, F, w, names, pre, fd=(1, 0, 0), main="g", low=None, dark="gd", nail="w", toes=3, claw=0.3, foot=1.0, parent="Body"):
    """Freies Bein: Hüfte, Knie, Ferse, Ballen; fd = Richtung der Zehen, low = Farbe des Laufs."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, parent, H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    up, fd = (0.05, 0, 1), norm(fd)
    m = vlerp(H, K, 0.62)
    d.beam(f"{pre}th{sd}", vadd(H, vmul(norm(vsub(H, K)), w * 0.35)), m, w * 0.98, w * 1.5, main, ju, up=up, extend=w * 0.1)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.38), K, w * 0.84, w * 1.0, main, ju, up=up, extend=w * 0.12)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.72, w * 0.78, low or main, jl, up=up, extend=w * 0.3)
    d.beam(f"{pre}fe{sd}", A, F, w * 0.54, w * 0.5, dark, jf, up=up, extend=w * 0.2)
    b = vadd(F, vmul(fd, w * 0.55 * foot))
    d.beam(f"{pre}fo{sd}", vadd(F, vmul(fd, -w * 0.3)), b, w * 0.86, w * 0.34, dark, jf, up=up)
    o = norm(cross((0, 0, 1), fd)) if abs(fd[2]) < 0.95 else (0, 1, 0)
    for t in range(toes):
        q = -1 + 2 * t / max(1, toes - 1)
        v = norm(vadd(fd, vmul(o, 0.22 * q)))
        a = vadd(b, vadd(vmul(o, 0.29 * q * w), vmul(fd, -0.08 * w)))
        e = vadd(a, vmul(v, w * 0.34))
        d.beam(f"{pre}to{sd}{t}", a, e, w * 0.26, w * 0.26, dark, jf)
        d.spike(f"{pre}cl{sd}{t}", w * claw * 0.95, w * claw * 1.9, e, vadd(v, (0, 0, -0.22)), nail, jf)

def feder(d, name, a, v, nrm, L, W, j, r1, r2, th=0.1):
    """Eisfeder: dunkler Ansatz, helle Mitte, weisse Spitze, glühender Kiel."""
    v = norm(v)
    p = [vadd(a, vmul(v, L * t)) for t in (0, 0.34, 0.74, 1)]
    plate(d, name + "a", p[0], p[1], W * 0.86, th + 0.02, nrm, r1, j)
    plate(d, name + "b", p[1], p[2], W, th, nrm, r2, j)
    blade(d, name + "c", p[2], p[3], W, nrm, th, "b", j)


def riss(d, name, pts, j, w=0.09):
    """Glutriss als Zickzack."""
    for i in range(len(pts) - 1):
        d.beam(f"{name}{i}", pts[i], pts[i + 1], w, w, "am", j, extend=0.05)


def build():
    d = Dino("Cinderhum", PAL, "Avian", 0.66)
    Q = [(-0.95, 0, 1.55, 0.46, 0.42), (-0.62, 0, 2.2, 0.86, 0.84), (-0.2, 0, 3.05, 1.2, 1.25), (0.3, 0, 4.0, 1.55, 1.62), (0.55, 0, 4.85, 0.92, 0.95),
         (0.62, 0, 5.55, 0.74, 0.76), (1.05, 0, 6.05, 0.7, 0.72)]
    S = leib(d, Q, 9, 1, 4, 0.9, up=(-1, 0, 0.35), tails=1, necks=2, ring=None, fin=None, belly="gl")
    for i in range(len(S)):                                      # Rückenzacken aus Kruste
        q = S[i]
        if i < 8:
            blade(d, f"zr{i}", q["at"](0.15, 0, q["h"] * 0.42), q["at"](-0.45, 0, q["h"] * 0.5 + 0.55), 0.6, q["y"], 0.15, "gdd", q["j"])
        if 1 <= i <= 6:                                          # Glutrisse auf den Flanken
            for sd, s in SIDES:
                y = s * (q["w"] * (0.58 if q["w"] > 0.9 else 0.5) + 0.07)
                L = q["L"] / 2
                g = 0.24 * q["h"] * (1 if i % 2 else -1)
                riss(d, f"ri{sd}{i}", [q["at"](-L, y, -g), q["at"](L * 0.1, y, g * 0.7), q["at"](L, y, g)], q["j"], 0.1 + 0.012 * (i % 2))
    for i, (u, w) in enumerate(((5, 1.0), (6, 0.84), (7, 0.7))):     # glühende Kehle in drei Schuppen
        q = S[u]
        d.add(f"ke{i}", "box", (q["L"] * 0.82, w * 0.72, 0.16), q["at"](0, 0, -q["h"] * 0.5 - 0.07), cols(q["x"], q["y"], q["z"]), "am", q["j"])
    k = dhead(d, (1.05, 0, 5.85), pitch(3), 1.5, parent=S[-1]["j"], jaw_open=7, skull=(0.92, 0.86, 0.72), snout=(0.62, 0.42, 0.32), bridge=0.9, taper=0.8,
              nose=None, brow=14, eye=1.3, upper=0, lower=0, cheek=False, top="gd", lip="gd", under="gl", jaw=(0.9, 0.18))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "hsktop", "su0"))
    eyes(d, k, 0.86, 1.4, 0.42)
    xe = k.a["xe"]
    N = [(xe - 0.12, 0.2), (xe + 0.8, 0.17), (xe + 1.75, 0.12), (xe + 2.7, 0.06)]     # Nadelschnauze
    for i, w in enumerate((0.22, 0.15, 0.1)):
        (a, za), (b, zb) = N[i], N[i + 1]
        d.beam(f"na{i}", k.p((a, 0, za)), k.p((b, 0, zb)), w * 1.5, w * 1.5, ("gd", "gdd", "gdd")[i], "Head", extend=0.04)
    d.spike("nas", 0.13, 0.7, k.p((N[3][0], 0, N[3][1])), k.dir((1, 0, -0.03)), "am", "Head")
    J = k.a["chin"][0]
    for i, (a, b, w) in enumerate(((J - 0.12, J + 0.85, 0.2), (J + 0.85, J + 1.95, 0.12))):
        d.beam(f"nj{i}", k.p((a, 0, -0.08), True), k.p((b, 0, -0.04 + 0.03 * i), True), w * 1.15, w, "gd" if i == 0 else "gdd", "Jaw", extend=0.04)
    k.horn("st", (0.32, 0, 0.7), (0.35, 0, 1), 0.9, 0.16, 1, 12, (0, -1, 0), "bd", "b")     # Stirnstachel
    for sd, s in SIDES:
        k.box(f"nl{sd}", (0.14, 0.05, 0.07), (xe - 0.12, s * 0.17, 0.26), "k", lod=LOD_DETAIL)
        for i, (z, L) in enumerate(((0.5, 0.95), (0.22, 0.75))):  # Schuppenohren
            k.blade(f"oh{sd}{i}", (-0.12, s * 0.4, z), (-0.12 - L, s * 0.78, z + 0.16), 0.34, (0.3, 0, 1), 0.1, "gd" if i else "bd")
    # Schwirrflügel: schmale Sichel nach hinten
    f, nr = polar((0.62, 0.7, 0.22))
    Sh, W = (0.2, 0.62, 4.55), (-0.1, 1.35, 5.45)
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        a, b, n = mirror(Sh, s), mirror(W, s), mirror(nr, s)
        d.joint(jw, "Body", a), d.joint(jt, jw, b)
        d.beam(f"wa{sd}", a, b, 0.42, 0.46, "g", jw, extend=0.3)
        d.box(f"wk{sd}", (0.5,) * 3, b, "gd", jt, rot=rot(roll(45), pitch(35)))
        for i, (g, L, t) in enumerate(((34, 6.0, 0), (48, 5.5, 0), (62, 4.7, 0.12), (78, 3.8, 0.45), (95, 3.0, 0.8))):
            o = vlerp(W, Sh, t)
            p, q = f(o, g, 0, -0.045 * i), f(o, g, 1, -0.045 * i)
            feder(d, f"wf{sd}{i}", mirror(p, s), mirror(vsub(q, p), s), n, L, 0.92, jt if i < 3 else jw, "bd", "gl")
            if i < 4:
                d.beam(f"wg{sd}{i}", mirror(vlerp(p, vadd(p, vmul(vsub(q, p), L)), 0.05), s), mirror(vadd(p, vmul(vsub(q, p), L * 0.6)), s), 0.1, 0.25, "am", jt if i < 3 else jw, up=n)
        bein(d, sd, s, (-0.35, 0.42, 2.6), (0.35, 0.56, 2.3), (0.0, 0.56, 1.75), (0.18, 0.56, 1.5), 0.42, ("LegUpper", "LegLower", "Foot"), "l", (0.6, 0, -0.8), toes=2)
    # breiter Fächerschwanz
    e = Q[0][:3]
    j = d.joint("Fan", S[0]["j"], e)
    n = norm((0.86, 0, -0.5))
    for i in range(7):
        a = math.radians(-66 + 22 * i)
        v = vadd(vmul(norm((-0.5, 0, -0.86)), math.cos(a)), (0, math.sin(a), 0))
        c = vadd(e, vmul(n, 0.035 * (i % 2)))
        L = (1.8, 2.15, 2.35, 2.45, 2.35, 2.15, 1.8)[i]
        plate(d, f"fa{i}", c, vadd(c, vmul(v, L * 0.66)), 0.74, 0.12, n, "bd" if i % 2 else "gd", j)
        blade(d, f"fb{i}", vadd(c, vmul(v, L * 0.65)), vadd(c, vmul(v, L)), 0.74, n, 0.12, "am" if i % 2 == 0 else "gl", j)
    return finish(d, never=("w", "na", "nj", "fa", "fb", "sb", "l"))

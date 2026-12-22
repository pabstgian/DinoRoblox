"""Thornhood – Hybrid Slithik + Rankwing (Tempel), Rare, Grösse 3. Kleiner aufgerichteter Lindwurm, Leib in einer liegenden Schleife.

Erkennungsmerkmal: Nackenschild aus fünf Blättern, das wie eine Kobrahaube aufsteht. Zwei Klauenarme, schmale Rankenflügel aus je
drei langen Blättern, Hörner aus eingerollten Ranken, am Schwanz eine dornige Rosenknospe.
Gelenke: Neck, Neck2, ArmUpper/ArmLower, Wing/WingTip, HoodL/HoodR/HoodC, Tail1..3, Bud (Rosenknospe).
"""
from dragons._bausteine import *

PAL = palette(
    (0.14, 0.52, 0.27),            # g   Dunkelgrün
    light=(0.60, 0.90, 0.32),      # gl  Blatt hell
    dark=(0.07, 0.35, 0.22),       # gd  Ranke
    darker=(0.05, 0.19, 0.15),     # gdd
    belly=(0.82, 0.13, 0.33),      # b   Weinrot
    belly_dark=(1.0, 0.28, 0.46),  # bd  Rose
    mouth=(1.0, 0.50, 0.58),
    eye=(1.0, 0.86, 0.26),         # am  Blütenstaub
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


def eyes(d, k, W, e=1.2, z=0.36, pup=0.12, ring="gdd"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh") or p.name in ("hroof", "hbrt", "hju"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pup * e, 0.09 * e, 0.19 * e), (x + 0.065 - pup * e / 2, s * (y + 0.07 - 0.045 * e), z), "k")


def polar(nr):
    """Flügelebene der linken Seite mit Normale nr: f(o, Winkel, r, up), Winkel 0 = oben, 90 = nach aussen/hinten, up = Versatz."""
    nr = norm(nr)
    e1 = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
    e2 = cross(e1, nr)

    def f(o, a, r, up=0.0):
        a = math.radians(a)
        return vadd(vadd(o, vmul(nr, up)), vadd(vmul(e1, r * math.cos(a)), vmul(e2, r * math.sin(a))))
    return f, nr


def blatt(d, name, o, v, n, L, W, th, j, role="gl", rip="gd", tip=None):
    """Blatt: kurze Raute-Hälfte am Stiel, lange Spitze, Mittelrippe."""
    v = norm(v)
    m = vadd(o, vmul(v, L * 0.36))
    blade(d, name + "a", vadd(m, vmul(v, 0.01)), o, W, n, th, role, j)
    blade(d, name + "b", m, vadd(o, vmul(v, L)), W, n, th, tip or role, j)
    d.beam(name + "r", o, vadd(o, vmul(v, L * 0.82)), 0.15, th + 0.1, rip, j, up=n)


def build():
    d = Dino("Thornhood", PAL, "Pterosaur", 0.46)
    C = [(-4.5, -0.6, 2.2, 0.34, 0.34), (-3.9, -1.2, 1.1, 0.44, 0.44), (-2.6, -1.75, 0.5, 0.6, 0.6)]
    for i, a in enumerate((-60, -10, 40, 90, 140, 190, 235)):       # eine liegende Schleife
        r = 1.75 - 0.05 * i
        C.append((r * math.cos(math.radians(a)) - 0.1, r * math.sin(math.radians(a)), 0.5 + 0.02 * i, 0.72 + 0.05 * i, 0.72 + 0.05 * i))
    C += [(-0.35, -0.5, 1.15, 1.1, 1.1), (0.05, 0, 2.1, 1.12, 1.1), (-0.05, 0, 3.2, 1.35, 1.25), (-0.35, 0, 4.3, 0.98, 0.95), (-0.1, 0, 5.3, 0.8, 0.82), (0.55, 0, 5.95, 0.74, 0.76)]
    S = leib(d, C, 20, 9, 12, tails=3, necks=2, up=(-0.35, 0, 1), ring=None, fin=None, belly="b", bevel=1.18)
    d.remove(lambda p: p.name[:2] == "su" and p.name[2:].isdigit() and int(p.name[2:]) < 11)
    for i in range(1, 11, 2):                                    # helle Blattschuppen aussen an der Schleife
        next(p for p in d.parts if p.name == f"sb{i}").role = "gd"
    k = dhead(d, (0.6, 0, 5.75), pitch(-6), 1.5, parent=S[-1]["j"], jaw_open=20, skull=(0.9, 0.82, 0.6), snout=(0.98, 0.5, 0.31), bridge=0.72, taper=0.72, nose="flat",
              brow=16, eye=1.2, upper=1, lower=0, fang=1.7, cheek=False, top="gd", lip="b", under="b")
    eyes(d, k, 0.82, 1.3, 0.34)
    for sd, s in SIDES:                                          # Hörner: nach hinten eingerollte Ranken
        P = [k.p((x, s * y, z)) for x, y, z in ((-0.1, 0.28, 0.55), (-0.4, 0.42, 0.98), (-0.95, 0.52, 1.0), (-1.12, 0.56, 0.62), (-0.8, 0.58, 0.5))]
        for i in range(4):
            d.beam(f"ho{sd}{i}", P[i], P[i + 1], 0.32 - 0.03 * i, 0.32 - 0.03 * i, "bd" if i > 2 else "gd", "Head", extend=0.12)
    # Blatthaube: fünf Blätter im Nacken
    c = (-0.72, 0, 4.7)
    for i, (a, L, W) in enumerate(((90, 3.3, 1.5), (47, 3.2, 1.5), (133, 3.2, 1.5), (5, 2.7, 1.4), (175, 2.7, 1.4))):
        jn = "HoodC" if i == 0 else "HoodL" if i % 2 else "HoodR"
        if jn not in d.joints:
            d.joint(jn, "Neck", c)
        t = math.radians(a)
        v = (-0.3 - 0.1 * (i == 0), math.cos(t), math.sin(t))
        n = norm((1, -0.35 * math.cos(t), 0.25))
        n = norm(vsub(n, vmul(norm(v), dot(n, norm(v)))))
        blatt(d, f"ha{i}", vadd(c, vadd(vmul(norm(v), 0.1), (-0.07 * i, 0, 0))), v, n, L, W, 0.16, jn, "gl", "b")
    # Rankenflügel: drei lange schmale Blätter
    f, nr = polar((0.66, 0.6, 0.2))
    A = (-0.3, 0.6, 3.5)
    E = f(A, 80, 1.5)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt = d.joint(f"Wing{sd}", "Body", M(A)), d.joint(f"WingTip{sd}", f"Wing{sd}", M(E))
        d.beam(f"wa{sd}", M(A), M(E), 0.34, 0.34, "gd", jw, extend=0.3)
        for i, (g, L, W) in enumerate(((62, 4.6, 1.15), (90, 4.9, 1.2), (118, 3.9, 1.15))):
            o = f(E, g, -0.15, 0.06 * i)
            blatt(d, f"wf{sd}{i}", M(o), M(vsub(f(o, g, 1), o)), M(nr), L, W, 0.12, jt, "g" if i == 1 else "gd", "gl")
        # Klauenarme
        a, b, h = M((0.35, 0.62, 3.2)), M((0.75, 1.2, 2.45)), M((1.65, 0.95, 2.75))
        ju, jl = d.joint(f"ArmUpper{sd}", "Body", a), d.joint(f"ArmLower{sd}", f"ArmUpper{sd}", b)
        d.beam(f"aa{sd}", a, b, 0.42, 0.46, "g", ju, extend=0.25), d.beam(f"ab{sd}", b, h, 0.34, 0.36, "g", jl, extend=0.2)
        d.box(f"ah{sd}", (0.4, 0.44, 0.28), h, "gd", jl)
        for t in (-1, 1):
            d.spike(f"ac{sd}{t + 1}", 0.2, 0.46, vadd(h, (0.18, 0.15 * t, -0.02)), (1, 0.3 * t, -0.4), "w", jl)
    # Rosenknospe: Kelchblätter, Knospe, Blütenspitzen, Dornen
    v = norm(vsub(C[0][:3], S[1]["c"]))
    v = norm(vadd(v, (0, 0, 0.6)))
    e = vadd(C[0][:3], vmul(v, -0.25))
    d.joint("Bud", S[0]["j"], e)
    R0 = rot_to_dir(v)
    for i in range(2):
        d.add(f"bk{i}", "box", (1.0, 1.0, 1.0 - 0.06 * i), vadd(e, vmul(v, 0.72)), mmul(R0, yaw(45 * i)), "bd" if i else "b", "Bud")
    for i in range(3):
        q = mvec(mmul(R0, yaw(120 * i + 20)), (1, 0, 0))
        a = vadd(e, vadd(vmul(v, 1.05), vmul(q, 0.42)))
        blade(d, f"bp{i}", a, vadd(e, vadd(vmul(v, 2.0), vmul(q, 0.1))), 1.1, q, 0.2, "bd" if i % 2 else "b", "Bud")
        q = mvec(mmul(R0, yaw(120 * i + 75)), (1, 0, 0))
        a = vadd(e, vadd(vmul(v, 0.15), vmul(q, 0.3)))
        blade(d, f"bs{i}", a, vadd(e, vadd(vmul(v, 0.95), vmul(q, 1.0))), 0.62, vadd(q, vmul(v, -0.6)), 0.14, "gl", "Bud")
    for i in (2, 5):
        q = S[i]
        for s in (1, -1):
            d.spike(f"do{i}{s + 1}", 0.2, 0.42, q["at"](0, s * q["w"] * 0.45, q["h"] * 0.35), vadd(vmul(q["y"], s), vmul(q["z"], 0.7)), "w", q["j"])
    return finish(d, never=("ha", "wf", "wm", "sb", "hau", "hsk", "hsn", "hbw", "hho", "bk", "bp"))

"""Blackrime – Hybrid Glaciakhan + Shadefang (Eis + Feuer), Secret, Grösse 10. Panther-Kaiser aus schwarzem Eis im Schleichgang.

Erkennungsmerkmal: leuchtende Eisadern im spiegelschwarzen Körper. Hohe Schulterblätter, langer eleganter Leib, schmale lange
Flügel aus schwarzen Eisklingen nach hinten gelegt, geschwungene Kristallhörner mit Stirnreif, gegabelte Eispeitsche.
Gelenke: Neck..Neck3, Wing/WingTip, Leg*/Front*, Tail1..3, TailL1/TailL2 und TailR1/TailR2 (Peitschen).
"""
from dragons._bausteine import *

PAL = palette(
    (0.17, 0.20, 0.32),            # g   schwarzes Eis
    light=(0.62, 0.78, 0.98),      # gl  Spiegelglanz
    dark=(0.26, 0.34, 0.54),       # gd  Eis blauschwarz
    darker=(0.09, 0.10, 0.18),     # gdd tiefschwarz
    belly=(0.74, 0.96, 1.0),       # b   Kristall
    belly_dark=(0.18, 0.62, 0.90), # bd  Tiefencyan
    mouth=(0.40, 0.80, 0.98),
    teeth=(0.92, 0.98, 1.0),
    eye=(0.16, 0.98, 1.0),         # am  Leuchtcyan (Adern)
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


def bein(d, sd, s, H, K, A, F, w, names, pre, fd, main="g", dark="gd", nail="w", toes=3, claw=1.0, spread=0.24):
    """Bein in freier Haltung: Hüfte, Knie, Ferse, Ballen (linke Seite); fd = Richtung der Zehen."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    up, fd = (0, 0.05, 1), norm(fd)
    if abs(norm(vsub(K, H))[2]) > 0.8 or abs(norm(vsub(A, K))[2]) > 0.8:
        up = (1, 0.05, 0)
    m = vlerp(H, K, 0.6)
    d.beam(f"{pre}th{sd}", vadd(H, vmul(norm(vsub(H, K)), w * 0.3)), m, w * 0.98, w * 1.5, main, ju, up=up, extend=w * 0.1)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.4), K, w * 0.8, w * 1.0, main, ju, up=up, extend=w * 0.3)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.6, w * 0.66, main, jl, up=up, extend=w * 0.3)
    if vlen(vsub(F, A)) > w * 0.35:
        d.beam(f"{pre}fe{sd}", A, F, w * 0.52, w * 0.54, dark, jf, up=up, extend=w * 0.24)
    b = vadd(F, vmul(fd, w * 0.6))
    q = norm(cross((0, 0, 1), fd)) if abs(fd[2]) < 0.9 else (0, 1, 0)
    d.beam(f"{pre}fo{sd}", vadd(F, vmul(fd, -w * 0.2)), b, w * 0.86, w * 0.36, dark, jf, up=cross(fd, q))
    for i in range(toes):
        t = -1 + 2 * i / (toes - 1)
        d.spike(f"{pre}cl{sd}{i}", w * 0.3 * claw ** 0.5, w * 0.72 * claw, vadd(b, vmul(q, t * w * 0.3)), vadd(fd, vadd(vmul(q, t * spread), (0, 0, -0.14))), nail, jf)


def ader(d, name, P, w, j):
    """Leuchtende Eisader: Zickzack aus dünnen Balken entlang P (Punkte liegen auf der Haut)."""
    for i in range(len(P) - 1):
        d.beam(f"{name}{i}", P[i], P[i + 1], w, w, "am", j[i] if isinstance(j, (list, tuple)) else j, extend=w * 0.5)


def build():
    d = Dino("Blackrime", PAL, "Sauropod", 0.53)
    Q = [(-8.6, 0, 3.4, 0.5, 0.5), (-7.4, 0, 2.9, 0.62, 0.62), (-5.6, 0, 3.0, 0.88, 0.9), (-3.4, 0, 3.45, 1.55, 1.7), (-1.4, 0, 3.35, 1.25, 1.3), (0.6, 0, 3.6, 1.55, 1.75), (2.2, 0, 4.05, 1.85, 2.2),
         (3.6, 0, 4.7, 1.25, 1.35), (4.5, 0, 5.5, 1.0, 1.05), (5.2, 0, 6.2, 0.9, 0.95)]
    S = leib(d, Q, 17, 3, 7, tails=3, necks=3, ring=None, fin=None, belly="gd")
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su3", "su4", "su5", "su6", "su7", "su8", "su9"))
    k = dhead(d, (5.25, 0, 5.95), pitch(-10), 1.9, parent=S[-1]["j"], jaw_open=15, skull=(0.94, 0.84, 0.6), snout=(1.02, 0.52, 0.34), bridge=0.72, taper=0.76, nose="flat",
              brow=14, eye=1.2, upper=2, lower=0, fang=1.8, cheek=False, top="gdd", lip="gd", under="gd")
    eyes(d, k, 0.84, 1.6, 0.3)
    k.wedge("gz", (0.62, 0.24, 0.05), (0.98, 0, 0.44), "gl", r=pitch(-22))                           # Spiegelglanz auf dem Nasenrücken
    # Stirnreif mit drei Kristallzacken und Stern, Kristallhörner im Schwung nach hinten
    k.box("kr", (0.24, 0.98, 0.2), (0.16, 0, 0.62), "b")
    for sd, s in SIDES:
        k.box(f"ks{sd}", (0.7, 0.12, 0.17), (-0.12, 0.46 * s, 0.58), "b", r=pitch(8))
    for i, (y, L) in enumerate(((0, 0.95), (0.3, 0.6), (-0.3, 0.6))):
        k.blade(f"kz{i}", (0.16, y, 0.66), (0.0, y * 1.35, 0.7 + L), 0.3, (1, 0, 0.2), 0.2, "b")
    gem(d, "kj", k.p((0.31, 0, 0.6)), k.dir((0, 0, 1)), k.dir((1, 0, 0.4)), 0.8, 0.26, "am", "Head")
    for sd, s in SIDES:
        H = smooth([k.p((x, s * y, z)) for x, y, z in ((-0.2, 0.3, 0.5), (-0.95, 0.55, 0.85), (-1.8, 0.72, 0.85), (-2.6, 0.78, 1.35))], 4)
        for i in range(4):
            w = 0.5 - 0.09 * i
            if i < 3:
                d.beam(f"ho{sd}{i}", H[i], H[i + 1], w, w, "bd" if i == 0 else "b", "Head", extend=0.12)
            else:
                d.add(f"ho{sd}t", "pyramid", (w, w, vlen(vsub(H[4], H[3])) * 1.25), vlerp(H[3], H[4], 0.55), rot_to_dir(vsub(H[4], H[3])), "am", "Head")
        k.blade(f"oh{sd}", (-0.15, s * 0.42, 0.3), (-0.8, s * 0.82, 0.5), 0.4, (0.3, s * 0.3, 1), 0.14, "gd")
        ader(d, f"as{sd}", [k.p((0.3, 0.435 * s, 0.2)), k.p((-0.02, 0.435 * s, 0.1)), k.p((-0.34, 0.435 * s, 0.26))], 0.13, "Head")
    # Adern auf Hals, Flanke und Schwanz: Zickzack über die Körperstücke
    for sd, s in SIDES:
        P, J = [], []
        for i, q in enumerate(S):
            wide = 1.16 if q["w"] > 1.0 else 1.0
            P.append(q["at"](0, s * q["w"] * wide * 0.5, q["h"] * (0.22 if i % 2 else -0.19)))
            J.append(q["j"])
        ader(d, f"ad{sd}", P[1:], 0.2, J[1:])
        for i in (6, 8, 10):                                     # Seitenäste
            q = S[i]
            d.beam(f"ae{sd}{i}", P[i], q["at"](-0.45, s * q["w"] * 0.56, q["h"] * 0.42), 0.13, 0.13, "am", q["j"])
        # Schulterblatt: hohe Klinge, Spiegelflächen an Schulter und Hüfte
        blade(d, f"sk{sd}", (2.3, 0.75 * s, 4.7), (1.5, 0.95 * s, 6.5), 1.6, (0.1, 1, 0.1), 0.42, "gd")
        blade(d, f"sl{sd}", (2.3, 0.82 * s, 4.9), (1.62, 0.99 * s, 6.25), 0.6, (0.1, 1, 0.1), 0.5, "gl")
        d.box(f"sp{sd}", (1.35, 0.3, 1.5), (2.05, 1.08 * s, 4.35), "gd", rot=mmul(roll(-12 * s), pitch(-22)))
        gem(d, f"sg{sd}", (2.05, 1.27 * s, 4.45), (-0.3, 0, 1), (0, s, 0.2), 1.0, 0.18, "am")
        gem(d, f"si{sd}", (2.05, 1.27 * s, 4.45), (-0.3, 0, 1), (0, s, 0.2), 0.6, 0.3, "gdd")
        ader(d, f"av{sd}", [(2.75, 1.42 * s, 3.1), (3.5, 1.42 * s, 1.9)] if s > 0 else [(1.55, 1.42 * s, 3.3), (1.05, 1.44 * s, 2.3)], 0.16, f"FrontUpper{sd}")
        d.box(f"hp{sd}", (1.2, 0.26, 1.2), (-3.3, 0.98 * s, 3.65), "gd", rot=pitch(38))
        gem(d, f"hg{sd}", (-3.3, 1.12 * s, 3.65), (0, 0, 1), (0, s, 0), 0.72, 0.16, "am")
    # Rückenkristalle
    for i, (x, z, L, j) in enumerate(((4.2, 6.0, 0.8, "Neck2"), (3.3, 5.35, 0.95, "Neck"), (0.4, 4.5, 0.8, "Body"), (-0.9, 4.0, 0.7, "Body"), (-2.2, 4.05, 0.8, "Body"), (-3.7, 4.2, 0.9, "Body"))):
        blade(d, f"rk{i}", (x + 0.1, 0, z - 0.1), (x - 0.75, 0, z + L * 0.8), 0.7, (0, 1, 0), 0.2, "b" if i % 2 else "bd", j)
    # Klingenflügel: vier lange schmale Eisblätter, nach hinten gelegt
    f, nr = polar((0.5, 0.72, 0.42))
    A = (1.1, 0.95, 4.9)
    E = vadd(A, (-0.7, 1.2, 1.15))
    W = vadd(E, (-0.6, 1.0, 1.1))
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt, n = f"Wing{sd}", f"WingTip{sd}", M(nr)
        d.joint(jw, "Body", M(A)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(A), M(E), 0.5, 0.56, "g", jw, extend=0.3), d.beam(f"wb{sd}", M(E), M(W), 0.42, 0.46, "g", jw, extend=0.25)
        d.box(f"wh{sd}", (0.62,) * 3, M(W), "b", jt, rot=rot(roll(45), pitch(35)))
        for i, (o, g, L, B) in enumerate(((W, 58, 8.2, 1.15), (W, 70, 7.4, 1.2), (vlerp(W, E, 0.6), 81, 6.4, 1.2), (vlerp(E, A, 0.25), 91, 5.0, 1.15))):
            v = vsub(f(o, g, 1), o)
            up = lambda r, y=0.0: M(vadd(vadd(o, vmul(v, r)), vadd(vmul(nr, 0.06 * i), vmul(cross(nr, v), y))))  # noqa: E731
            j, r = jt if i < 2 else jw, "g" if i % 2 == 0 else "gd"
            plate(d, f"wf{sd}{i}", up(0.0), up(L * 0.55), B, 0.15, n, r, j)
            blade(d, f"wt{sd}{i}", up(L * 0.545), up(L), B, n, 0.15, r, j)
            plate(d, f"wv{sd}{i}", up(0.3, -0.1), up(L * 0.4, 0.14), 0.15, 0.24, n, "am", j), plate(d, f"wx{sd}{i}", up(L * 0.4, 0.14), up(L * 0.8, 0.0), 0.12, 0.24, n, "am", j)
    HL, FL = ("LegUpper", "LegLower", "Foot"), ("FrontUpper", "FrontLower", "FrontFoot")
    bein(d, "L", 1, (-3.2, 0.7, 3.1), (-2.3, 0.95, 2.0), (-3.3, 0.95, 0.95), (-2.95, 0.95, 0.2), 1.05, HL, "l", (1, 0, 0), claw=1.2, nail="b")
    bein(d, "R", -1, (-3.3, 0.7, 3.1), (-3.5, 0.95, 1.9), (-4.9, 0.95, 1.0), (-4.75, 0.95, 0.2), 1.05, HL, "l", (1, 0, 0), claw=1.2, nail="b")
    bein(d, "L", 1, (2.1, 0.85, 3.6), (3.0, 1.05, 2.2), (4.3, 1.1, 0.75), (4.6, 1.1, 0.2), 0.98, FL, "v", (1, 0, 0), claw=1.2, nail="b")
    bein(d, "R", -1, (1.9, 0.85, 3.5), (0.9, 1.05, 2.1), (1.3, 1.1, 0.6), (1.5, 1.1, 0.2), 0.98, FL, "v", (1, 0, 0), claw=1.2, nail="b")
    # gegabelte Eispeitsche
    for sd, s in SIDES:
        P = smooth([mirror(p, s) for p in ((-8.5, 0.05, 3.4), (-9.5, 0.7, 4.3), (-10.4, 1.3, 5.7), (-11.6, 1.6, 6.2), (-12.6, 1.9, 5.4))], 6)
        j1, j2 = f"Tail{sd}1", f"Tail{sd}2"
        d.joint(j1, S[0]["j"], P[0]), d.joint(j2, j1, P[3])
        for i in range(6):
            w = 0.42 - 0.045 * i
            d.beam(f"pw{sd}{i}", P[i], P[i + 1], w, w, "am" if i % 2 else "bd", j1 if i < 3 else j2, extend=0.1)
        blade(d, f"pt{sd}", P[6], vadd(P[6], vmul(norm(vsub(P[6], P[5])), 1.5)), 0.7, (0, 1, 0.2), 0.16, "b", j2)
    return finish(d, never=("wa", "wb", "wf", "wt", "wv", "sb", "sp", "sg", "sk", "ho", "ad", "pw", "pt", "hau", "hsk", "hsn", "hbw", "lth", "ltk", "lsh", "lfe", "vth", "vtk", "vsh", "vfe", "hkr"))

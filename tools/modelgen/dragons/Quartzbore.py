"""Quartzbore – Hybrid Shatterhorn + Spiralhorn (Kristall + Feuer), Legendary, Grösse 7. Nashorn-Drache mitten im Ansturm.

Erkennungsmerkmal: riesiges gedrehtes Nasenhorn aus Eiskristall, so lang wie der Hals. Kopf ganz unten, hoher Schulterbuckel, rechtes
Hinterbein weit gestreckt. Zurückgelegte kantige Hautflügel mit Kristallrand, am Schwanz ein zweiter Kristallbohrer.
Gelenke: Neck, Neck2, Drill (Nasenhorn), DrillTail (beide drehen um die eigene Achse), Wing/WingTip, Leg*/Front*, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.90, 0.12, 0.24),            # g   Rubinrot
    light=(0.72, 0.95, 1.0),       # gl  Eiskristall hell
    dark=(0.58, 0.06, 0.20),       # gd  dunkler Rubin
    darker=(0.27, 0.05, 0.15),     # gdd Granat
    belly=(1.0, 0.80, 0.78),       # b   Rosenstein
    belly_dark=(0.26, 0.66, 0.98), # bd  Eiskristall blau
    mouth=(1.0, 0.45, 0.50),
    eye=(0.40, 0.98, 1.0),         # am  Leuchteis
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


def bohrer(d, name, a, v, L, w, n, j, dreh=24.0):
    """Gedrehter Kristallbohrer: n Stücke, jedes weiter gedreht und dünner, dazwischen dunklere Rillen, lange Spitze."""
    v = norm(v)
    R0 = rot_to_dir(v)
    s = L * 0.8 / n
    for i in range(n):
        q = w * (1 - 0.74 * i / n)
        c = vadd(a, vmul(v, s * (i + 0.5)))
        d.add(f"{name}{i}", "box", (q, q, s * 0.8), c, mmul(R0, yaw(dreh * i)), "gl" if i % 2 == 0 else "bd", j)
        d.add(f"{name}r{i}", "box", (q * 0.8, q * 0.8, s * 1.02), c, mmul(R0, yaw(dreh * (i + 0.5))), "bd" if i % 2 == 0 else "gl", j)
    q = w * 0.27
    d.add(name + "s", "pyramid", (q, q, L * 0.24), vadd(a, vmul(v, L * 0.915)), mmul(R0, yaw(dreh * n)), "gl", j)


def splitter(d, name, a, v, L, w, j, role="gl", tip="bd"):
    """Kristallzacke: kurze Säule und Keilspitze."""
    crystal(d, name, a, v, L, w, role, j, tip_role=tip, cut=0.5)


def build():
    d = Dino("Quartzbore", PAL, "Ceratopsian", 0.6)
    Q = [(-6.9, 0, 4.9, 0.55, 0.55), (-5.9, 0, 4.55, 0.7, 0.7), (-4.4, 0, 3.9, 1.05, 1.05), (-2.7, 0, 3.75, 2.2, 2.4), (-1.1, 0, 3.95, 2.0, 2.2), (0.7, 0, 4.35, 2.75, 3.2), (2.2, 0, 3.75, 2.0, 2.2),
         (3.3, 0, 2.95, 1.5, 1.6), (4.1, 0, 2.35, 1.3, 1.3)]
    S = leib(d, Q, 12, 3, 6, tails=3, necks=2, ring=None, fin=None, belly="b")
    k = dhead(d, (4.1, 0, 2.05), pitch(-6), 1.95, parent=S[-1]["j"], jaw_open=14, skull=(0.98, 1.06, 0.7), snout=(1.0, 0.64, 0.4), bridge=0.62, taper=0.84, nose=None,
              brow=20, eye=1.15, upper=2, lower=1, fang=1.2, cheek=False, top="gd", lip="gd", under="b")
    eyes(d, k, 1.06, 1.3, 0.36)
    # Nasenhorn als Kristallbohrer
    v = norm(k.dir((0.86, 0, 0.52)))
    a = k.p((1.28, 0, 0.42))
    d.joint("Drill", "Head", a)
    d.add("nf", "box", (1.3, 1.3, 0.42), vadd(a, vmul(v, -0.05)), rot_to_dir(v), "gd", "Head")
    bohrer(d, "dn", a, v, 5.6, 1.18, 8, "Drill")
    for sd, s in SIDES:                                          # kleine Ohrkristalle, Wangenstacheln
        k.blade(f"oh{sd}", (-0.2, s * 0.42, 0.5), (-0.75, s * 0.85, 0.95), 0.4, (0.6, s * 0.2, 0.5), 0.16, "gd")
        k.blade(f"wk{sd}", (-0.05, s * 0.46, 0.22), (-0.85, s * 0.8, 0.1), 0.42, (0, s, 0.5), 0.14, "gl")
    # Kristallkamm über Nacken und Rücken
    for i, (x, z, L) in enumerate(((2.75, 4.35, 0.9), (1.7, 5.35, 1.3), (0.45, 5.85, 1.6), (-0.9, 5.05, 1.2), (-2.2, 4.85, 1.0), (-3.5, 4.35, 0.75))):
        splitter(d, f"rk{i}", (x, 0, z - 0.12), (-0.55, 0, 0.85), L, 0.62 - 0.03 * i, "Neck" if i == 0 else "Tail1" if i == 5 else "Body")
    # Flügel: zurückgelegt, kantig, Kristallrand
    Sh, E, W = (0.75, 1.0, 5.05), (0.3, 2.3, 6.5), (-0.5, 3.5, 7.5)
    T = ((-4.2, 5.2, 8.7), (-4.6, 4.5, 6.8), (-3.9, 3.2, 5.4))
    Ro = (-1.5, 0.85, 4.6)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt = d.joint(f"Wing{sd}", "Body", M(Sh)), d.joint(f"WingTip{sd}", f"Wing{sd}", M(W))
        d.beam(f"wa{sd}", M(Sh), M(E), 0.56, 0.6, "g", jw, extend=0.3), d.beam(f"wb{sd}", M(E), M(W), 0.46, 0.48, "g", jw, extend=0.2)
        for i, t in enumerate(T):
            d.beam(f"wf{sd}{i}", M(W), M(t), 0.26, 0.28, "gd", jt, extend=0.05)
        tri(d, f"wm{sd}0", M(W), M(T[0]), M(T[1]), 0.09, "bd", jt), tri(d, f"wm{sd}1", M(W), M(T[1]), M(T[2]), 0.12, "g", jt)
        tri(d, f"wm{sd}2", M(W), M(T[2]), M(E), 0.09, "bd", jw), tri(d, f"wm{sd}3", M(E), M(T[2]), M(Ro), 0.12, "g", jw), tri(d, f"wm{sd}4", M(E), M(Ro), M(Sh), 0.09, "bd", jw)
        for i, (a, b) in enumerate(((T[0], T[1]), (T[1], T[2]), (T[2], Ro))):      # Kristallrand
            o = norm(vsub(vlerp(a, b, 0.5), E))
            for q in range(2):
                p = vlerp(a, b, 0.27 + 0.46 * q)
                nq = norm(cross(vsub(b, a), o))
                blade(d, f"wk{sd}{i}{q}", M(vadd(p, vmul(o, -0.15))), M(vadd(p, vmul(o, 0.85 - 0.12 * i))), vlen(vsub(b, a)) * 0.46, M(nq), 0.2, "gl", jt if i < 2 else jw)
        splitter(d, f"wc{sd}", M(W), M((0.35, 0.35, 0.9)), 1.15, 0.36, jt)
        d.box(f"sp{sd}", (1.5, 0.36, 1.35), (0.75, 1.52 * s, 4.75), "gd", rot=mmul(roll(-20 * s), pitch(-12)))
        for q, (x, z, L) in enumerate(((0.45, 4.95, 0.95), (1.05, 4.75, 0.75))):
            splitter(d, f"ss{sd}{q}", (x, 1.56 * s, z), (-0.35, 0.75 * s, 0.6), L * 1.35, 0.5, "Body")
        gem(d, f"hg{sd}", (-2.55, 1.36 * s, 3.95), (0, 0, 1), (0, s, 0.1), 1.0, 0.3, "bd")
    HL, FL = ("LegUpper", "LegLower", "Foot"), ("FrontUpper", "FrontLower", "FrontFoot")
    bein(d, "R", -1, (-2.6, 0.95, 3.5), (-3.6, 1.05, 2.5), (-5.2, 1.05, 1.35), (-5.85, 1.05, 0.62), 1.3, HL, "l", (0.55, 0, -0.6), claw=1.1, nail="gl")
    bein(d, "L", 1, (-2.6, 0.95, 3.4), (-1.35, 1.1, 2.2), (-1.95, 1.1, 0.95), (-1.5, 1.1, 0.24), 1.3, HL, "l", (1, 0, 0), claw=1.1, nail="gl")
    bein(d, "L", 1, (1.0, 1.0, 3.5), (1.9, 1.25, 2.35), (3.0, 1.35, 1.5), (3.4, 1.35, 1.1), 1.22, FL, "v", (1, 0, -0.45), claw=1.1, nail="gl")
    bein(d, "R", -1, (0.9, 1.0, 3.4), (0.35, 1.2, 1.95), (0.95, 1.25, 0.6), (1.1, 1.25, 0.22), 1.22, FL, "v", (1, 0, 0), claw=1.1, nail="gl")
    e = Q[0][:3]
    v = norm(vsub(e, Q[1][:3]))
    d.joint("DrillTail", S[0]["j"], e)
    d.add("zf", "box", (0.86, 0.86, 0.3), e, rot_to_dir(v), "gd", S[0]["j"])
    bohrer(d, "dz", vadd(e, vmul(v, 0.1)), v, 2.7, 0.86, 5, "DrillTail")
    return finish(d, neon_names=("dnr", "dzr"), never=("dn", "dz", "wm", "wk", "sb", "hau", "hsk", "hsn", "hbw", "lth", "ltk", "lsh", "vth", "vtk", "vsh", "lfe", "nf"))

"""Cryocano – Hybrid Vulkarion + Bergarok (Feuer + Eis), Legendary, Grösse 8. Massiger Vierbeiner mit breitem Stand, längs geteilt.

Erkennungsmerkmal: Vulkan und Eisberg stehen nebeneinander auf dem Rücken, dazwischen steigt Dampf auf. Links Rostrot mit Lavaflügel,
Lavahorn und Glut, rechts Eisblau mit Eisglasflügel, Eishorn und Schnee; die Schwanzkeule ist halb Lavafels, halb Eis.
Gelenke: Peaks, Steam, Neck, Neck2, Leg*/Front*, Wing/WingTip, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.86, 0.25, 0.12),            # g   Rostrot
    light=(0.46, 0.80, 1.0),       # gl  Eisblau
    dark=(0.42, 0.10, 0.12),       # gd  dunkles Rostrot
    darker=(0.22, 0.17, 0.22),     # gdd Vulkanfels
    belly=(0.96, 0.99, 1.0),       # b   Schnee, Dampf
    belly_dark=(0.18, 0.44, 0.90), # bd  Tiefeis
    mouth=(0.95, 0.42, 0.42),
    eye=(1.0, 0.62, 0.10),         # am  Lava
)
EIS = dict(g="gl", gd="bd", gdd="bd", am="b", bd="bd")       # Feuer-Rolle -> Eis-Rolle


def teilen(d, parts):
    """Teilt Teile auf der Mittelebene in eine Feuer- (links) und eine Eishälfte (rechts); rechte Teile werden umgefärbt."""
    for p in parts:
        eis = EIS.get(p.role)
        y = (p.rot[0][1], p.rot[1][1], p.rot[2][1])
        if abs(p.pos[1]) < 0.02 and p.shape in ("box", "wedge") and abs(y[1]) > 0.98 and p.size[1] > 0.06 and eis:
            w, c = p.size[1], p.pos
            p.size = (p.size[0], w / 2, p.size[2])
            p.pos = vadd(c, (0, w / 4, 0))
            d.add(p.name + "n", p.shape, p.size, vadd(c, (0, -w / 4, 0)), p.rot, eis, p.joint, p.lod)
        elif p.pos[1] < -0.02:
            if p.role == "am":
                p.material = "Neon"
            p.role = eis or p.role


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


def okta(d, name, c, w, h, role, j, up=(0, 0, 1), th=0.03, spin=0.0):
    """Achteck-Trommel aus 2 gekreuzten Quadern; th = Höhenunterschied (gegen Flackern)."""
    R0 = rot_to_dir(up)
    for i in range(2):
        d.add(f"{name}{i}", "box", (w * 0.924, w * 0.924, h - th * i), c, mmul(R0, yaw(spin + 45 * i)), role, j)


def schwinge(d, pre, s, sd, S, E, W, rim, root, w, th, rb, rf, rm, tipl=0.0, lift=0.02):
    """Flughaut mit Arm S-E-W, Fingern W-rim und Haut bis root (Punkte links). rm = Farben der Felder, tipl = Fingerüberstand."""
    S, E, W, root = (mirror(p, s) for p in (S, E, W, root))
    P = [mirror(p, s) for p in rim]
    jw, jt = d.joint(f"Wing{sd}", "Body", S), d.joint(f"WingTip{sd}", f"Wing{sd}", W)
    d.beam(f"{pre}a{sd}", S, E, w * 1.3, w * 1.3, rb, jw, extend=w)
    d.beam(f"{pre}b{sd}", E, W, w, w, rb, jw, extend=w)
    d.box(f"{pre}k{sd}", (w * 1.35,) * 3, W, rf, jt)
    for i, p in enumerate(P):
        d.beam(f"{pre}f{sd}{i}", W, vlerp(W, p, 1.0 + tipl), w * 0.55, w * 0.55, rf, jt)
    for i in range(len(P) - 1):
        tri(d, f"{pre}m{sd}{i}", W, P[i], P[i + 1], th + lift * (i % 2), rm[i % len(rm)], jt)
    tri(d, f"{pre}n{sd}", W, P[-1], E, th, rm[0], jw)
    tri(d, f"{pre}o{sd}", E, P[-1], root, th + lift, rm[-1], jw)
    tri(d, f"{pre}p{sd}", E, root, S, th, rm[0], jw)
    return S, E, W, P, jw, jt


def ferse(d):
    """Ferse minimal schmaler: kein Flackern gegen den Lauf."""
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)


def build():
    d = Dino("Cryocano", PAL, "Sauropod", 0.65)
    Q = [(-7.4, 0, 2.9, 0.75, 0.75), (-6.0, 0, 1.9, 1.05, 1.05), (-4.4, 0, 2.5, 1.6, 1.6), (-2.6, 0, 3.6, 2.4, 2.3), (-0.6, 0, 3.8, 2.3, 2.1),
         (1.4, 0, 4.1, 2.7, 2.5), (2.7, 0, 5.3, 1.7, 1.8), (3.1, 0, 6.6, 1.32, 1.4), (3.8, 0, 7.5, 1.2, 1.25)]
    S = leib(d, Q, 10, 3, 5, tails=4, necks=2, ring=None, fin=None, belly="gd")
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su3", "rb2"))
    W = 1.0
    k = dhead(d, (3.9, 0, 7.25), pitch(-3), 1.75, parent=S[-1]["j"], jaw_open=15, skull=(0.95, W, 0.68), snout=(0.92, 0.7, 0.4), bridge=0.72, taper=0.86,
              nose="bump", brow=20, eye=1.15, upper=2, lower=1, fang=1.3, cheek=False, top="gd", lip="gd", under="b", jaw=(1.0, 0.24))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "hjb"))
    eyes(d, k, W, 1.25, 0.38)
    # Beine: breiter Stand
    HL, FL = ("LegUpper", "LegLower", "Foot"), ("FrontUpper", "FrontLower", "FrontFoot")
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-2.6, 1.15, 3.5), (-2.6, 1.75, 1.95), (-2.7, 1.95, 0.22), 1.42, HL, dark="gd", nail="b", toes=2, claw=0.32, foot=1.15)
        drake_leg(d, sd, s, (1.4, 1.3, 3.8), (1.5, 1.95, 2.05), (1.7, 2.15, 0.22), 1.32, FL, dark="gd", nail="b", toes=2, claw=0.32, pre="v", front=True, foot=1.15)
    ferse(d)
    # Schwanzkeule: halb Lavafels, halb Eis
    e, j = Q[0][:3], S[0]["j"]
    v = norm(vsub(e, Q[1][:3]))
    d.add("zk", "box", (1.9, 1.7, 1.45), vadd(e, vmul(v, 0.55)), rot_x_to_dir(v), "gdd", j)
    teilen(d, list(d.parts))
    next(p for p in d.parts if p.name == "zkn").role = "gl"
    a = cross(v, (0, 1, 0))
    for i in range(2):
        c = vadd(e, vmul(v, 0.3 + 0.55 * i))
        blade(d, f"zl{i}", vadd(c, (0, 0.6, 0)), vadd(c, vadd(vmul(v, 0.5 + 0.7 * i), (0, 1.7 - 0.9 * i, 0.3 + 1.2 * i))), 0.8, a, 0.5, "am", j)
        blade(d, f"ze{i}", vadd(c, (0, -0.6, 0)), vadd(c, vadd(vmul(v, 0.5 + 0.7 * i), (0, -1.7 + 0.9 * i, 0.3 + 1.2 * i))), 0.85, a, 0.5, "b" if i else "bd", j)
    # Glutrisse links, Schneeplatten rechts
    for i, (x, y, z, t, jj) in enumerate(((-2.6, 1.98, 3.4, 30, "LegUpper"), (1.45, 2.12, 3.6, -35, "FrontUpper"), (-0.6, 1.36, 3.9, 20, "Body"))):
        d.box(f"rl{i}", (0.24, 0.16, 1.25), (x, y, z), "am", jj if jj == "Body" else jj + "L", rot=pitch(t), lod=LOD_DETAIL)
        d.box(f"rr{i}", (0.8, 0.16, 0.8), (x, -y, z), "b", jj if jj == "Body" else jj + "R", rot=pitch(45), lod=LOD_DETAIL)
    # Hörner: links Lava (nach oben gebogen), rechts Eiszapfen
    for i, (a, b, w, r) in enumerate((((-0.1, 0.34, 0.55), (-0.35, 0.8, 0.95), 0.36, "gdd"), ((-0.35, 0.8, 0.95), (-0.3, 0.98, 1.45), 0.29, "am"), ((-0.3, 0.98, 1.45), (0.02, 0.98, 1.85), 0.21, "am"))):
        d.beam(f"hl{i}", k.p(a), k.p(b), w * 1.75, w * 1.75, r, "Head", extend=0.18)
    d.spike("hlt", 0.32, 0.6, k.p((0.02, 0.98, 1.85)), k.dir((0.7, -0.05, 0.6)), "am", "Head")
    crystal(d, "hi", k.p((-0.1, -0.34, 0.5)), k.dir((-0.45, -0.6, 0.9)), 2.7, 0.62, "bd", "Head", "b", cut=0.45)
    crystal(d, "hj", k.p((-0.2, -0.42, 0.35)), k.dir((-0.6, -0.85, 0.35)), 1.6, 0.44, "b", "Head", "b", cut=0.45)
    # zwei Gipfel nebeneinander
    d.joint("Peaks", "Body", (-1.9, 0, 4.4))

    def berg(nm, c, r, h, roles, tn):
        R = [vadd(c, (r * math.cos(math.radians(tn + 72 * i)), r * math.sin(math.radians(tn + 72 * i)), 0)) for i in range(5)]
        for i in range(5):
            tri(d, f"{nm}{i}", R[i], R[(i + 1) % 5], vadd(c, (0, 0, h)), 0.16, roles[i % 2], "Peaks")
        return R
    V, I = (-1.6, 1.25, 4.0), (-1.6, -1.25, 4.0)
    berg("bv", V, 1.95, 5.05, ("gdd", "gd"), 0)
    okta(d, "bk", vadd(V, (0, 0, 3.95)), 1.6, 0.6, "gdd", "Peaks", th=0.05)
    okta(d, "bl", vadd(V, (0, 0, 4.35)), 1.15, 0.45, "am", "Peaks", th=0.05)
    for i in range(2):                                           # Lavafontäne
        blade(d, f"bf{i}", vadd(V, (0, 0, 4.4)), vadd(V, (0, 0, 6.6 - 0.4 * i)), 1.05, ((0, 1, 0), (1, 0, 0))[i], 0.4, "am", "Peaks")
    for i, (a, l) in enumerate(((20, 2.9), (90, 2.4), (-48, 2.3), (165, 2.8))):                      # Lavabäche
        a = math.radians(a)
        o = (math.cos(a), math.sin(a), 0)
        p = vadd(V, vadd(vmul(o, 0.6), (0, 0, 4.2)))
        q = vadd(V, vadd(vmul(o, 0.6 + 0.29 * l), (0, 0, 4.2 - l)))
        d.beam(f"bm{i}", p, q, 0.5, 0.24, "am", "Peaks", up=(o[0], o[1], 0.4))
    R = berg("be", I, 1.9, 5.3, ("bd", "gl"), 36)
    ap = vadd(I, (0, 0, 5.3))
    K = [vadd(vlerp(ap, q, 0.62 if i % 2 else 0.45), vmul(norm((q[0] - I[0], q[1] - I[1], 0.3)), 0.12)) for i, q in enumerate(R)]
    for i in range(5):
        tri(d, f"bs{i}", K[i], K[(i + 1) % 5], vadd(ap, (0, 0, 0.14)), 0.16, "b", "Peaks")
    # Dampf zwischen den Gipfeln
    d.joint("Steam", "Peaks", (-2.1, 0, 6.0))
    D = smooth([(-1.7, 0, 6.0), (-1.75, 0.2, 7.6), (-2.2, -0.2, 9.0), (-3.4, 0.05, 9.9), (-4.9, 0, 9.7), (-5.5, 0, 8.9)], 6)     # Dampffahne weht nach hinten
    for i in range(6):
        w, v = (0.6, 0.95, 1.25, 1.3, 1.0, 0.6)[i], norm(vsub(D[i + 1], D[i]))
        L, R0 = vlen(vsub(D[i + 1], D[i])), rot_x_to_dir(v, (1, 0, 0.6))
        for q in range(2):
            d.add(f"da{i}{q}", "box", (L + 0.3 * w - 0.06 * q, w, w), vlerp(D[i], D[i + 1], 0.5), mmul(R0, roll(45 * q)), "b", "Steam", LOD_CORE if q == 0 else LOD_DETAIL, "Neon")
    # Flügel: links Lava-Haut, rechts Eisglas
    f, nr = polar((0.76, 0.54, 0.2))
    Sh, E, H = (1.4, 1.25, 5.0), (0.9, 3.2, 6.7), (1.4, 5.1, 7.6)
    rim = [f(H, a, r) for a, r in ((14, 4.0), (50, 4.6), (88, 4.4), (128, 4.3))]
    for sd, s in SIDES:
        S_, E_, H_, P, jw, jt = schwinge(d, "w", s, sd, Sh, E, H, rim, (-0.5, 1.2, 4.6), 0.5, 0.12, "g" if s > 0 else "gl", "gdd" if s > 0 else "bd",
                                         ("gd", "g") if s > 0 else ("gl", "b"), tipl=0.06)
        for i in range(3):
            m = vlerp(vlerp(P[i], P[i + 1], 0.5), H_, 0.12)
            if s > 0:                                            # Lavaadern
                d.beam(f"wl{i}", vlerp(H_, m, 0.1), m, 0.26, 0.24, "am", jt, up=mirror(nr, s))
            else:                                                # Eisfelder: helle Rauten im Glas
                gem(d, f"we{i}", vlerp(H_, m, 0.68), vsub(m, H_), mirror(nr, s), 1.35, 0.26, "bd" if i % 2 else "b", jt)
    glow(d, (), ("wmR", "wnR", "woR", "we"))
    return finish(d, never=("w", "b", "hl", "hi", "hau", "hsk", "hsn", "hbw", "sb", "lth", "ltk", "lsh", "lfe", "vth", "vtk", "vsh", "zk", "da"))

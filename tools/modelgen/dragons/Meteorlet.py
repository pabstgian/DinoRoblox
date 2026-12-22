"""Meteorlet – Hybrid Starwhelp + Magmalet (Kristall + Feuer), Rare, Grösse 3. Junger Drache, der wie ein Meteor schräg herabstürzt.

Erkennungsmerkmal: glühende Kruste an Kopf und Brust wie beim Eintritt in die Luft, Flammen wehen davon nach hinten. Vorderpfoten
gestreckt, Hinterleib hoch, Stirnstern mit fünf Zacken (Starwhelp), Lava-Orange (Magmalet), drei Funken-Schweife am Schwanz.
Gelenke: Neck, Wing/WingTip, Leg*/Front*, Tail1, Tail2.
"""
from dragons._bausteine import *

PAL = palette(
    (0.20, 0.25, 0.66),            # g   Mitternachtsblau
    light=(1.0, 0.48, 0.10),       # gl  Lava-Orange
    dark=(0.12, 0.14, 0.42),       # gd  dunkle Nacht
    darker=(0.17, 0.08, 0.16),     # gdd Kruste
    belly=(1.0, 0.76, 0.42),       # b   Glutbauch
    belly_dark=(0.92, 0.22, 0.08), # bd  Glutrot
    mouth=(0.98, 0.44, 0.40),
    eye=(1.0, 0.90, 0.36),         # am  Glühen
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


def eyes(d, k, W, e=1.2, z=0.36, pup=0.12):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh") or p.name in ("hroof", "hbrt", "hju"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pup * e, 0.09 * e, 0.19 * e), (x + 0.065 - pup * e / 2, s * (y + 0.07 - 0.045 * e), z), "k")


def bein(d, sd, s, H, K, A, F, w, names, pre, fd, main="g", dark="gd", nail="w", toes=3, claw=1.0, spread=0.24):
    """Bein in freier Haltung: Hüfte, Knie, Ferse, Ballen (linke Seite); fd = Richtung der Zehen."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    up, fd = (0, 0.05, 1), norm(fd)
    if abs(norm(vsub(K, H))[2]) > 0.85 or abs(norm(vsub(A, K))[2]) > 0.85:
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


def stern(d, name, c, nr, up, R, th, role, j):
    """Fünfzackiger Stern aus fünf Klingen."""
    nr = norm(nr)
    v = norm(vsub(up, vmul(nr, dot(up, nr))))
    u = cross(v, nr)
    for i in range(5):
        a = math.radians(90 + 72 * i)
        o = vadd(vmul(u, math.cos(a)), vmul(v, math.sin(a)))
        blade(d, f"{name}{i}", vadd(c, vmul(o, R * 0.2)), vadd(c, vmul(o, R)), R * 0.62, nr, th + 0.01 * (i % 2), role, j)


def build():
    d = Dino("Meteorlet", PAL, "Ceratopsian", 0.47)
    Q = [(-3.9, 0, 6.6, 0.32, 0.32), (-3.1, 0, 5.7, 0.55, 0.55), (-2.1, 0, 4.8, 1.05, 1.05), (-1.1, 0, 4.0, 1.0, 0.98), (0.0, 0, 3.3, 1.4, 1.4), (0.9, 0, 2.95, 1.0, 1.0), (1.6, 0, 2.95, 0.9, 0.9)]
    S = leib(d, Q, 8, 2, 5, bevel=0.95, tails=2, necks=1, ring=None, fin="gl", fin_h=0.4, belly="b")
    for p in d.parts:                                            # vorne glüht der Leib, hinten bleibt er Nacht
        if p.name in ("sb7", "sb6", "rb6"):
            p.role = "gl"
        elif p.name in ("sb5", "rb5"):
            p.role = "bd"
    k = dhead(d, (1.75, 0, 2.75), pitch(-18), 1.5, parent=S[-1]["j"], jaw_open=20, skull=(0.9, 0.98, 0.74), snout=(0.78, 0.6, 0.36), bridge=0.8, taper=0.82, nose="bump",
              brow=14, eye=1.4, upper=2, lower=1, tooth=0.13, fang=1.0, jaw=(0.92, 0.18), cheek=False, main="gl", top="gdd", lip="gl", under="b")
    eyes(d, k, 0.98, 1.5, 0.38, pup=0.17)
    for sd, s in SIDES:                                          # Krustenplatten und wehende Flammen
        k.box(f"kc{sd}", (0.4, 0.08, 0.34), (-0.12, s * 0.5, 0.42), "gdd", r=pitch(20))
        for i, (z, y, L, r) in enumerate(((0.62, 0.42, 1.25, "bd"), (0.16, 0.46, 1.35, "gl"))):
            a = (-0.2, y * s, z)
            v = norm((-1, 0.35 * s, 0.25 - 0.2 * i))
            k.blade(f"fl{sd}{i}", a, vadd(a, vmul(v, L)), 0.46, (0.2, s, 0.3), 0.2, r)
        for i, (x, z, g) in enumerate(((0.35, 3.4, 0.66),)):
            gem(d, f"bk{sd}{i}", (x, 0.7 * s, z), (0.8, 0, -0.5), (0, s, 0), g, 0.34, "gdd")
    stern(d, "hs", k.p((0.3, 0, 0.98)), k.dir((1, 0, 0.45)), k.dir((-0.4, 0, 1)), 1.1, 0.26, "am", "Head")
    d.add("hsm", "box", (0.62, 0.62, 0.3), k.p((0.3, 0, 0.98)), rot_to_dir(k.dir((1, 0, 0.45))), "am", "Head")
    d.remove(lambda p: p.name in ("sf0a", "sf0b"))
    # Dreiecksflügel, nach hinten gepfeilt
    for sd, s in SIDES:
        A, W, T, R = (mirror(p, s) for p in ((-0.1, 0.6, 3.8), (-0.5, 1.9, 5.5), (-3.1, 3.5, 7.4), (-2.0, 0.45, 5.2)))
        jw, jt = d.joint(f"Wing{sd}", "Body", A), d.joint(f"WingTip{sd}", f"Wing{sd}", W)
        d.beam(f"wa{sd}", A, W, 0.36, 0.36, "gl", jw, extend=0.2)
        d.beam(f"wb{sd}", W, T, 0.26, 0.26, "gl", jt, extend=0.1)
        d.spike(f"wy{sd}", 0.28, 0.9, vadd(T, vmul(norm(vsub(T, W)), -0.05)), vsub(T, W), "am", jt)
        m = vlerp(vlerp(R, T, 0.5), W, 0.12)
        tri(d, f"wm{sd}", A, W, R, 0.12, "g", jw), tri(d, f"wn{sd}", W, R, m, 0.16, "gd", jt), tri(d, f"wo{sd}", W, m, T, 0.12, "g", jt)
        bein(d, sd, s, (0.35, 0.68, 2.85), (0.95, 1.05, 1.9), (2.0, 1.1, 1.15), (2.45, 1.1, 0.8), 0.72, ("FrontUpper", "FrontLower", "FrontFoot"), "v", (0.8, 0, -0.55), dark="gl")
        bein(d, sd, s, (-1.95, 0.5, 4.5), (-2.3, 0.95, 3.7), (-3.3, 1.0, 4.0), (-3.85, 1.0, 4.35), 0.78, ("LegUpper", "LegLower", "Foot"), "l", (-0.8, 0, 0.5), dark="gl", toes=2)
    # drei Funken-Schweife
    e, v = Q[0][:3], norm(vsub(Q[0][:3], Q[1][:3]))
    for i, (y, z, L) in enumerate(((0, 0.12, 2.6), (0.55, -0.15, 2.1), (-0.55, -0.15, 2.1))):
        u = norm(vadd(v, (0, y, z)))
        n = (0, 1, 0) if y == 0 else norm((0.3, -y, 0.3))
        a = vadd(e, vmul(u, -0.15))
        blade(d, f"sa{i}", a, vadd(a, vmul(u, L)), 0.7, n, 0.18, "gl", S[0]["j"])
        blade(d, f"sc{i}", a, vadd(a, vmul(u, L * 0.6)), 0.34, n, 0.32, "am", S[0]["j"])
        for q, z_ in enumerate((0.5, 0.34)):
            gem(d, f"sd{i}{q}", vadd(a, vmul(u, L * (0.94 + 0.1 * q))), u, n, z_, 0.16, "am", S[0]["j"])
    return finish(d, never=("hau", "w", "sb", "sa", "v", "l", "hhs", "hs"))

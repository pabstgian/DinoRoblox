"""Mossgoyle – Hybrid Gorgolith + Mosling (Tempel), Epic, Grösse 5. Wasserspeier-Drache hockt sprungbereit, Arme zwischen den Füssen.

Erkennungsmerkmal: ein sattgrüner Moosteppich liegt wie ein Mantel vom Nacken bis zur Schwanzwurzel, über Flügelarmen und Oberschenkeln, und hängt in Zipfeln herab.
Steinleib und hoch gefaltete Steinflügel (Gorgolith), Moos (Mosling), zwei abgebrochene bemooste Hörner, Steinpfeil am Schwanz.
Gelenke: Neck, Neck2, Wing/WingTip, Leg*, ArmUpper/ArmLower/Hand, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.76, 0.79, 0.82),            # g   Hellgrau
    light=(0.93, 0.94, 0.93),      # gl  Stein sehr hell
    dark=(0.54, 0.59, 0.65),       # gd  Stein mittel
    darker=(0.29, 0.33, 0.38),     # gdd Schiefer
    belly=(0.62, 0.86, 0.24),      # b   Moos hell
    belly_dark=(0.27, 0.62, 0.17), # bd  Moos satt
    mouth=(0.90, 0.42, 0.38),
    eye=(1.0, 0.74, 0.16),         # am  Bernstein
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


def build():
    d = Dino("Mossgoyle", PAL, "Raptor", 0.72)
    Q = [(-5.3, 0, 2.9, 0.28, 0.28), (-4.8, 0, 1.6, 0.42, 0.42), (-3.6, 0, 0.75, 0.6, 0.58), (-2.3, 0, 0.75, 0.9, 0.88), (-1.2, 0, 1.1, 1.5, 1.4), (-0.5, 0, 1.95, 1.3, 1.25),
         (0.4, 0, 2.85, 1.75, 1.65), (1.35, 0, 3.75, 1.15, 1.1), (2.35, 0, 4.4, 0.88, 0.9), (3.3, 0, 4.6, 0.8, 0.84)]
    S = leib(d, Q, 14, 4, 7, tails=3, necks=2, up=(-0.4, 0, 1), ring=None, fin=None, belly="gl")
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su3", "su4", "su5", "su12", "su13"))
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.25)), pitch(-8), 1.4, parent=S[-1]["j"], jaw_open=20, skull=(0.95, 0.9, 0.66), snout=(0.92, 0.6, 0.38), bridge=0.72, taper=0.84,
              nose="bump", brow=26, eye=1.15, upper=3, lower=2, tooth=0.15, fang=1.4, top="gd", lip="gd", under="gl", cheek=False)
    eyes(d, k, 0.9, 1.2, 0.36)
    for sd, s in SIDES:
        # abgebrochenes Steinhorn mit Moos
        a, v = k.p((-0.14, s * 0.3, 0.6)), k.dir(norm((-0.75, s * 0.5, 0.75)))
        L = 1.35 if s > 0 else 0.95
        b = vadd(a, vmul(v, L))
        d.beam(f"ho{sd}", a, b, 0.42, 0.42, "gl", "Head", extend=0.1)
        d.beam(f"hm{sd}", a, vadd(a, vmul(v, L * 0.52)), 0.54, 0.54, "bd", "Head", extend=0.06)
        bein(d, sd, s, (-1.0, 0.8, 1.2), (0.5, 2.75, 3.1), (-0.25, 2.6, 0.75), (0.45, 2.65, 0.2), 0.98, ("LegUpper", "LegLower", "Foot"), "l", (1, 0.4, 0), claw=1.2)
        bein(d, sd, s, (0.75, 0.8, 2.6), (1.15, 0.95, 1.5), (1.75, 0.5, 0.6), (1.9, 0.48, 0.2), 0.76, ("ArmUpper", "ArmLower", "Hand"), "v", (1, 0.1, 0), toes=2)
        # hoch gefaltete Steinflügel
        A, E, W, R = ((0.0, 0.75, 3.4), (-1.0, 1.6, 4.3), (-0.5, 2.1, 6.0), (-1.1, 0.7, 1.9))
        T = [(-1.6, 2.7, 9.7), (-2.9, 4.0, 7.7), (-3.4, 3.9, 5.5), (-2.9, 2.6, 3.5)]
        A, E, W, R = (mirror(p, s) for p in (A, E, W, R))
        T = [mirror(p, s) for p in T]
        jw, jt = d.joint(f"Wing{sd}", "Body", A), d.joint(f"WingTip{sd}", f"Wing{sd}", W)
        for i, t in enumerate(T):
            d.beam(f"wf{sd}{i}", W, t, 0.2, 0.22, "gd", jt, extend=0.05)
        d.spike(f"wy{sd}", 0.24, 0.8, vadd(T[0], vmul(norm(vsub(T[0], W)), -0.05)), vsub(T[0], W), "gd", jt)
        for i in range(3):
            m = vlerp(vlerp(T[i], T[i + 1], 0.5), W, 0.18)
            tri(d, f"wm{sd}{i}", W, T[i], m, 0.18, "gl" if i % 2 == 0 else "g", jt)
            tri(d, f"wo{sd}{i}", W, m, T[i + 1], 0.24, "g" if i % 2 == 0 else "gl", jt)
        tri(d, f"wq{sd}", W, T[3], E, 0.14, "g", jw), tri(d, f"wr{sd}", E, T[3], R, 0.14, "gl", jw), tri(d, f"ws{sd}", E, R, A, 0.14, "g", jw)
        # Moos auf den Flügelarmen, hängt in Zipfeln
        d.beam(f"ma{sd}", A, E, 0.66, 0.6, "bd", jw, extend=0.3)
        d.beam(f"mb{sd}", E, vlerp(E, W, 1.0), 0.58, 0.54, "bd", jw, extend=0.25)
        n = norm(cross(vsub(W, E), vsub(T[3], E)))
        for i, (p, L, w, r) in enumerate(((vlerp(E, W, 0.6), 2.2, 1.4, "b"), (vlerp(A, E, 0.8), 1.9, 1.4, "bd"))):
            blade(d, f"mz{sd}{i}", p, vadd(p, (-0.35, 0.0, -L)), w, n, 0.34 + 0.03 * i, r, jw)
        # Moos auf dem Oberschenkel, Zipfel hängt aussen über das Knie
        H, K = mirror((-1.0, 0.8, 1.2), s), mirror((0.5, 2.75, 3.1), s)
        o = norm(cross(vsub(K, H), (0, 0, 1)))
        o = vmul(o, 1 if o[1] * s > 0 else -1)                   # nach aussen
        z = norm(vsub((0, 0, 1), vmul(norm(vsub(K, H)), dot((0, 0, 1), norm(vsub(K, H))))))
        d.beam(f"mh{sd}", vadd(vlerp(H, K, 0.1), vmul(z, 0.4)), vadd(vlerp(H, K, 1.0), vmul(z, 0.22)), 1.3, 0.95, "bd", f"LegUpper{sd}", up=z)
        p = vadd(vlerp(H, K, 0.5), vadd(vmul(z, 0.5), vmul(o, 0.7)))
        blade(d, f"mk{sd}", p, vadd(p, (0.1, 0.12 * s, -1.75)), 1.35, o, 0.24, "b", f"LegUpper{sd}")
        # Moosmantel: überlappende Zipfel vom Hals bis zur Schwanzwurzel
        for i, (n, L, w, r) in enumerate(((11, 1.5, 1.35, "b"), (9, 2.1, 1.7, "bd"), (7, 2.0, 1.6, "b"), (5, 1.6, 1.5, "bd"), (3, 1.1, 1.3, "b"))):
            q = S[n]
            p = q["at"](0, s * (q["w"] * 0.6 + 0.12), q["h"] * 0.5)
            blade(d, f"mm{sd}{i}", p, vadd(p, (0.05, 0.38 * s, -L)), w, (0.1, s, 0.25), 0.28 + 0.04 * (i % 2), r)
    for i in range(3, 13):                                       # Moosteppich über Schwanzwurzel, Rücken und Nacken
        q = S[i]
        d.add(f"mt{i}", "box", (q["L"] * 1.2, q["w"] * (1.24 if i < 11 else 0.95), 0.34 + 0.05 * (i % 2)), q["at"](0, 0, q["h"] * 0.52), cols(q["x"], q["y"], q["z"]), "bd" if i % 2 else "b", q["j"])
    # Steinpfeil
    e, v = Q[0][:3], norm(vsub(Q[0][:3], Q[1][:3]))
    j = S[0]["j"]
    q = norm(cross((0, 1, 0), v))
    tip = vadd(e, vmul(v, 1.35))
    for i, o in enumerate((vmul(q, 0.72), vmul(q, -0.72))):
        tri(d, f"pf{i}", vadd(e, vmul(v, 0.1)), vadd(e, vadd(o, vmul(v, -0.3))), tip, 0.3, "gdd", j)
    return finish(d, never=("w", "m", "sb", "l", "v", "pf", "ho", "hm"))

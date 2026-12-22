"""Ourolune – Hybrid Ouroborox + Crescenta (Tempel + Kristall), Mythic, Grösse 8. Der Hüter des Mondes.

Erkennungsmerkmal: goldener Schlangendrache umschlingt in anderthalb Windungen einen grossen leuchtenden Vollmond, der Kopf wacht oben.
Zwei Silbersicheln am Kopf schliessen sich zu einem Ring, zwei Goldflügel am Hals, der Schwanz kommt vorne um den Mond herum.
Gelenke: Moon (Vollmond), Neck, Neck2, Wing/WingTip, Grip1L/R, Grip2L/R (Klauen am Mond), Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.77, 0.22),             # g   Gold
    light=(0.70, 0.84, 1.0),       # gl  Mond silberblau
    dark=(0.86, 0.50, 0.12),       # gd  Bronze
    darker=(0.30, 0.18, 0.30),     # gdd
    belly=(1.0, 0.95, 0.76),       # b   Elfenbein
    belly_dark=(0.46, 0.62, 0.94), # bd  Mondkrater
    mouth=(0.90, 0.22, 0.34),      # p   Rubin
    mouth_dark=(0.55, 0.08, 0.18),
    teeth=(0.94, 0.97, 1.0),       # w   Mondsilber
    eye=(0.55, 0.92, 1.0),         # am  Mondlicht
)


def eyes(d, k, W, e=1.2, z=0.36):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.065 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def build():
    d = Dino("Ourolune", PAL, "Other", 0.8)
    C, R = (0.0, 0.0, 2.6), 2.2
    d.joint("Body", "Root", C)
    # Windungen: Breitengrad steigt, Körper liegt aussen auf der Kugel
    dick = lambda t: 0.34 + 0.66 * min(1, t * 2.2) ** 0.8  # noqa: E731
    ctrl = [(3.35, 1.1, 0.75)]
    for i in range(19):
        t = i / 18
        az, la = math.radians(18 - 545 * t), math.radians(-46 + 122 * t ** 0.95)
        r = R + 0.4 * dick(0.08 + t)
        ctrl.append(vadd(C, (r * math.cos(la) * math.cos(az), r * math.cos(la) * math.sin(az), r * math.sin(la))))
    ctrl += [(-0.75, 0.2, 5.75), (-0.55, 0.05, 6.75), (0.15, 0, 7.45)]
    n, ti, ni = 27, 11, 23
    P = smooth(ctrl, n)
    J = []
    for i in range(n):
        J.append(f"Tail{4 - min(3, i * 4 // ti)}" if i < ti else "Body" if i < ni else "Neck" if i < ni + 2 else "Neck2")
    for q in range(4):
        i = max(k for k in range(ti) if J[k] == f"Tail{q + 1}")
        d.joint(f"Tail{q + 1}", f"Tail{q}" if q else "Body", P[i + 1])
    d.joint("Neck", "Body", P[ni]), d.joint("Neck2", "Neck", P[ni + 2])
    S = []
    for i in range(n):
        a, b, u = P[i], P[i + 1], (i + 0.5) / n
        x, c = norm(vsub(b, a)), vlerp(a, b, 0.5)
        up = norm(vsub(c, C)) if i < ni else (-1, 0, 0.35) if i < n - 1 else (-0.6, 0, 1)
        z = norm(vsub(up, vmul(x, dot(up, x))))
        y = cross(z, x)
        w = dick(u) if i < ni else 0.98 - 0.05 * (i - ni)
        L = vlen(vsub(b, a))
        d.add(f"sb{i}", "box", (L + 0.36 * w, w, w * 0.94), c, cols(x, y, z), "g", J[i])
        at = lambda dx, dy, dz, c=c, x=x, y=y, z=z: vadd(c, vadd(vmul(x, dx), vadd(vmul(y, dy), vmul(z, dz))))  # noqa: E731
        S.append(dict(c=c, x=x, y=y, z=z, w=w, L=L, at=at, j=J[i]))
        if i % 2 == 0 and i > 1:                                 # Rubinzacken aussen (Ouroborox)
            H = 0.35 + 0.4 * w
            blade(d, f"za{i}", at(0.12, 0, w * 0.4), at(-0.35, 0, w * 0.47 + H), 0.62, y, 0.2, "p" if i % 4 == 0 else "gd", J[i])
        elif i > 3 and i < ni:                                   # grosse Schuppen
            gem(d, f"sc{i}", at(0, 0, w * 0.49), x, z, w * 0.98, 0.12, "b", J[i])
        if i >= ni:
            d.add(f"nb{i}", "box", (L * 0.96, w * 0.66, 0.16), at(0, 0, -w * 0.5), cols(x, y, z), "b", J[i])
    v = norm(vsub(P[0], P[1]))                                   # Schwanzspitze: kleine Silbersichel
    for i, a in enumerate((-38, 38)):
        o = rotate_about(v, (0, 0.3, 1), a)
        blade(d, f"zq{i}", vadd(P[0], vmul(v, -0.15)), vadd(P[0], vmul(o, 1.0)), 0.44, (0, 0.3, 1), 0.2 + 0.02 * i, "w", J[0])
    # Vollmond
    d.joint("Moon", "Body", C)
    f1 = 2 * R * math.tan(math.pi / 8)                           # Vielflächner: 9 Balken durch die Mitte, 4 für die Ecken
    for i, r in enumerate((IDENT, yaw(90), pitch(90), yaw(45), yaw(-45), pitch(45), pitch(-45), mmul(yaw(90), pitch(45)), mmul(yaw(90), pitch(-45)))):
        d.box(f"mo{i}", (2 * R, f1, f1), C, "gl", "Moon", rot=r, material="Neon")
    for i, v in enumerate(((1, 1, 1), (1, -1, 1), (-1, 1, 1), (-1, -1, 1))):
        d.add(f"mp{i}", "box", (1.15, 1.15, 4.36), C, rot_to_dir(v), "gl", "Moon", material="Neon")
    for i, (az, z, s) in enumerate(((0, 0.3, 0.7), (0, -0.4, 0.4), (-90, -0.1, 0.8), (-90, 0.5, 0.36), (-45, 0.3, 0.46), (-45, -0.3, 0.66), (90, 0.0, 0.8), (45, 0.1, 0.6), (180, 0.1, 0.7))):
        a = math.radians(az)
        o = (math.cos(a), math.sin(a), 0)
        d.add(f"mk{i}", "box", (0.1, s, s), vadd(vadd(C, vmul(o, 2.2)), vadd((0, 0, z), vmul((-o[1], o[0], 0), 0.35 if i % 2 else -0.25))), cols(o, (-o[1], o[0], 0), (0, 0, 1)), "bd", "Moon")
    # Kopf
    k = dhead(d, vadd(P[-1], (0.1, 0, -0.18)), pitch(-8), 1.6, parent="Neck2", jaw_open=17, skull=(0.96, 0.9, 0.68), snout=(1.05, 0.58, 0.36), bridge=0.7, taper=0.8,
              nose="bump", brow=18, eye=1.25, upper=3, lower=2, tooth=0.13, fang=1.4, cheek=False, top="gd", lip="gd", under="b")
    d.remove(lambda p: p.name in ("hroof", "hju", "hbrt"))
    eyes(d, k, 0.9, 1.25, 0.37)
    # zwei Sicheln schliessen sich zum Ring
    c, r0 = k.p((-0.42, 0, 1.38)), 1.4
    X = norm(k.dir((1, 0, 0.12)))
    Z = norm(cross(X, (0, 1, 0)))
    for sd, s in SIDES:
        pt = lambda a, r=r0, s=s: vadd(c, vadd(vmul((0, s, 0), r * math.cos(math.radians(a))), vmul(Z, r * math.sin(math.radians(a)))))  # noqa: E731
        A = (-76, -46, -16, 14, 42, 64)
        for i in range(5):
            w = (0.36, 0.64, 0.84, 0.64, 0.36)[i]
            a, b = pt(A[i]), pt(A[i + 1])
            plate(d, f"ri{sd}{i}", vlerp(a, b, -0.07), vlerp(a, b, 1.07), w, 0.3 + 0.02 * (i % 2), X, "w", "Head")
        blade(d, f"rt{sd}", pt(62), pt(85), 0.36, X, 0.28, "w", "Head")
        d.beam(f"rb{sd}", pt(-84), pt(-58), 0.62, 0.42, "gd", "Head", up=X)
        k.blade(f"oh{sd}", (-0.15, s * 0.42, 0.25), (-1.0, s * 0.85, 0.05), 0.46, (0.3, 0, 1), 0.12, "p")
    mane(d, "mh", k.p((-0.32, 0, 0.3)), k.dir((1, 0, 0)), k.dir((0, 0, 1)), 0.55, 1.05, 5, 0.6, ("p", "gd"), "Head", back=1.0, th=0.14, arc=(-15, 195))
    gem(d, "stg", k.p((0.25, 0, 0.78)), k.dir((1, 0, 0)), k.dir((0, 0, 1)), 0.6, 0.18, "am", "Head")
    # Goldflügel am Hals
    nr = norm((0.68, 0.58, 0.2))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    u, w = fit((-0.15, 0.6, 0.9)), fit((-1.0, 0.8, -0.1))
    q = S[ni + 1]
    A = vadd(q["c"], (-0.1, 0.38, 0.05))
    W = vadd(A, (-0.25, 1.05, 0.4))
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, q["j"], M(A)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(A), M(W), 0.36, 0.36, "gd", jw, extend=0.3)
        for i, (g, L) in enumerate(((0, 3.1), (25, 3.4), (50, 3.3), (75, 2.8), (102, 2.2))):
            a = math.radians(g)
            v = vadd(vmul(u, math.cos(a)), vmul(w, math.sin(a)))
            p = vadd(vlerp(W, A, 0 if i < 3 else 0.3 * (i - 2)), vmul(nr, -0.045 * i))
            m = vadd(p, vmul(v, L * 0.62))
            j = jt if i < 3 else jw
            plate(d, f"wf{sd}{i}", M(p), M(vadd(m, vmul(v, 0.01))), 0.95, 0.1, M(nr), "g" if i % 2 == 0 else "b", j)
            blade(d, f"wg{sd}{i}", M(m), M(vadd(p, vmul(v, L))), 0.95, M(nr), 0.1, "p" if i % 2 == 0 else "gd", j)
    # Klauen halten den Mond
    for g, i in ((1, 20), (2, 9)):
        q = S[i]
        for sd, s in SIDES:
            A = q["at"](0, s * q["w"] * 0.4, 0.05)
            K = q["at"](0.1, s * (q["w"] * 0.5 + 0.55), 0.12)
            e = norm(vsub(vadd(K, vmul(q["y"], s * 0.65)), C))
            F = vadd(C, vmul(e, R + 0.22))
            j = f"Grip{g}{sd}"
            d.joint(j, q["j"], A)
            d.beam(f"ga{g}{sd}", A, K, 0.46, 0.5, "g", j, extend=0.25, up=q["z"]), d.beam(f"gb{g}{sd}", K, F, 0.52, 0.34, "gd", j, extend=0.15, up=q["z"])
            t = norm(vsub(F, K))
            for h in range(3):
                d.spike(f"gc{g}{sd}{h}", 0.19, 0.5, vadd(F, vmul(q["x"], (h - 1) * 0.19)), vadd(t, vadd(vmul(q["x"], (h - 1) * 0.3), vmul(e, -0.25))), "w", j)
    return finish(d, first=("hut", "hlt", "hno", "mk"), never=("mo", "sb", "ri", "rt", "wf", "wg"))

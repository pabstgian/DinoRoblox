"""Crystarion – Kristall-Insel, Secret, Grösse 10. Der Kristallkaiser: gewaltiger Vierbeiner mit vier Kristallschwingen.

Erkennungsmerkmal: vier riesige geschlossene Schwingen, deren Finger lange Kristallschwerter sind; dazu Kristallkrone,
goldener Kragen mit Leuchtstein und ein Schwanz, der als Zepter endet. Langer Hals, tiefe Brust, schmale Taille.
Gelenke: Wing/WingTip (grosse Schwingen), Wing2/WingTip2 (hintere Schwingen), Tail1..4, Scepter (Schwanzspitze).
"""
from dragons._bausteine import *

PAL = palette(
    (0.62, 0.38, 0.90),            # g   Amethyst
    light=(0.90, 0.80, 1.0),       # gl  heller Kristall
    dark=(0.30, 0.20, 0.58),       # gd  Königsviolett
    darker=(0.13, 0.09, 0.30),     # gdd Mitternacht
    belly=(0.55, 0.93, 0.97),      # b   Eisblauer Kristall (Klingen)
    belly_dark=(0.98, 0.76, 0.26), # bd  Gold
    mouth=(0.90, 0.35, 0.65),
    eye=(0.25, 1.0, 0.95),         # am  leuchtendes Cyan
)


def leib(d, Q, n, hip, chest, bevel=0.8, **kw):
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


def ebene(o, u, v):
    """Flügel-Ebene: p(a, b) = o + a*u + b*v (u, v rechtwinklig gemacht), n = Normale."""
    u = norm(u)
    v = norm(vsub(v, vmul(u, dot(u, v))))
    return (lambda a, b: vadd(o, vadd(vmul(u, a), vmul(v, b)))), norm(cross(u, v))


def schwinge(d, names, pre, S, E, W, tips, root, n, wb, roles, inner, f=0.8, bone=0.3, swords=True):
    """Kristallschwinge: goldener Arm, Finger als Kristallschwerter, dazwischen geschlossene Kristallhaut."""
    for sd, s in SIDES:
        a, b = f"{names[0]}{sd}", f"{names[1]}{sd}"
        S_, E_, W_, R_ = (mirror(q, s) for q in (S, E, W, root))
        T_ = [mirror(t, s) for t in tips]
        d.joint(a, "Body", S_), d.joint(b, a, W_)
        d.beam(f"{pre}u{sd}", S_, E_, bone * 1.45, bone * 1.45, "g", a, extend=bone)
        d.beam(f"{pre}o{sd}", E_, W_, bone * 1.1, bone * 1.1, "bd", a, extend=bone)
        d.box(f"{pre}k{sd}", (bone * 1.6,) * 3, W_, "am", b, rot=rot(roll(45), pitch(35)))
        nn = mirror(n, s)
        M = [vlerp(W_, t, f) for t in T_]
        for i, t in enumerate(T_):                               # Schwertfinger: Klinge breit, Spitze ragt über die Haut
            if swords:
                plate(d, f"{pre}f{sd}{i}", W_, M[i], wb * 0.62, 0.2, nn, "b", b)
            blade(d, f"{pre}t{sd}{i}", vlerp(W_, t, f - 0.12), t, wb, nn, 0.2, "b", b)
        for i in range(len(M) - 1):
            tri(d, f"{pre}m{sd}{i}", W_, M[i], M[i + 1], 0.09, roles[i % len(roles)], b)
        L = M[-1]
        for nm, x, y, z, r in (("a", W_, L, E_, inner[0]), ("b", E_, L, R_, inner[1]), ("c", E_, R_, S_, inner[1])):
            tri(d, f"{pre}n{sd}{nm}", x, y, z, 0.09, r, a)


def build():
    d = Dino("Crystarion", PAL, "Sauropod", 0.61)
    Q = [(-7.8, 0, 2.7, 0.28, 0.28), (-6.5, 0, 1.4, 0.44, 0.44), (-4.8, 0, 1.15, 0.66, 0.66), (-3.1, 0, 2.15, 1.0, 1.02), (-1.7, 0, 3.4, 1.45, 1.55),
         (-0.3, 0, 3.7, 1.25, 1.22), (1.25, 0, 4.25, 1.85, 2.15), (2.25, 0, 5.4, 1.25, 1.4), (2.3, 0, 6.8, 0.9, 0.98), (2.1, 0, 8.05, 0.76, 0.82), (2.95, 0, 8.9, 0.72, 0.74)]
    S = leib(d, Q, 14, 4, 7, tails=4, necks=3, ring=None, fin="b", fin_h=0.5, belly="gl")
    d.remove(lambda q: q.name in ("su0", "su1", "su2", "su3", "sf13a", "sf13b", "sf12a", "sf12b", "sf0a", "sf0b", "sf2a", "sf2b"))
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.2)), pitch(4), 1.55, parent=S[-1]["j"], jaw_open=14, skull=(0.95, 0.84, 0.64), snout=(1.05, 0.52, 0.34),
              bridge=0.65, taper=0.74, nose="bump", brow=18, eye=1.1, upper=2, lower=2, fang=1.3, top="gd", lip="bd", under="gl", cheek=False)
    # Krone: goldener Reif, drei Kristallzacken, seitlich die Drachenhörner
    d.remove(lambda q: q.name in ("hroof", "hbrt", "hsktop", "hju"))
    k.box("kr", (0.62, 0.96, 0.18), (-0.02, 0, 0.72), "bd")
    crystal(d, "hkz", k.p((-0.05, 0, 0.7)), k.dir((-0.3, 0, 1)), 1.95, 0.42, "am", "Head", "b")
    for i, (x, y, L) in enumerate(((-0.05, 0.3, 0.95), (-0.05, -0.3, 0.95))):
        k.blade(f"kz{i}", (x, y, 0.72), (x - 0.35 * L, y * 1.7, 0.72 + L), 0.46, (1, y * 2.6, 0.3), 0.22, "b")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.25, s * 0.36, 0.5), (-0.85, s * 0.55, 0.45), 1.7, 0.26, 3, 16, (0, 1, 0), "bd", "b")
    for q in d.parts:                                            # Goldschmuck: Brustplatten, Brauen, Fussreifen
        if q.name in ("su7", "su8", "su9", "su10", "su11", "su12", "su13", "hbwL", "hbwR"):
            q.role = "bd"
    # vier Schwingen
    W = (-0.1, 3.7, 8.2)
    p, n = ebene(W, (-0.5, 0.87, 0), (0.16, 0, 1))
    schwinge(d, ("Wing", "WingTip"), "w", (0.75, 0.85, 5.1), (0.15, 2.2, 6.4), W, [p(2.5, 4.6), p(5.3, 3.0), p(6.2, 0.2), p(4.6, -2.7)], (-0.7, 0.6, 4.1), n, 0.95,
             ("gl", "g", "gl"), ("g", "g"))
    W2 = (-1.9, 2.7, 5.2)
    p2, n2 = ebene(W2, (-0.55, 0.85, 0), (0.25, 0, 1))
    schwinge(d, ("Wing2", "WingTip2"), "x", (-1.0, 0.7, 4.1), (-1.5, 1.7, 4.6), W2, [p2(3.9, 1.5), p2(4.4, -0.5), p2(3.0, -2.2)], (-2.5, 0.55, 3.1), n2, 0.75,
             ("gl", "g"), ("g", "gd"), bone=0.24, swords=False)
    # Beine mit goldenen Reifen
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.55, 0.62, 3.2), (-1.55, 0.8, 1.8), (-1.6, 0.85, 0.16), 1.0, dark="gd", scale="bd", nail="b", claw=0.34)
        drake_leg(d, sd, s, (1.15, 0.82, 3.5), (1.15, 0.95, 1.95), (1.2, 0.95, 0.15), 0.9, ("FrontUpper", "FrontLower", "FrontFoot"), dark="gd", scale="bd", nail="b", claw=0.34,
                  pre="v", front=True)
        d.box(f"rv{sd}", (0.72, 0.72, 0.2), (1.08, 0.96 * s, 0.85), "bd", f"FrontLower{sd}")
    # Kragen: goldener Halsreif mit Leuchtstein auf der Brust
    q = next(q for q in S if q["j"] == "Neck")
    d.add("kg", "box", (0.34, q["w"] * 1.28, q["h"] * 1.2), q["c"], cols(q["x"], q["y"], q["z"]), "bd", "Neck")
    g = q["at"](0.05, 0, -q["h"] * 0.66)
    gem(d, "ks", g, q["x"], vmul(q["z"], -1), 1.15, 0.22, "bd", "Neck")
    gem(d, "kt", vadd(g, vmul(q["z"], -0.08)), q["x"], vmul(q["z"], -1), 0.78, 0.22, "am", "Neck")
    # Zepter-Schwanz: Goldfassung, Leuchtkristall, vier Kristallblätter
    e = Q[0][:3]
    v = norm(vsub(e, Q[1][:3]))
    up = cross(v, (0, 1, 0))
    d.joint("Scepter", S[0]["j"], e)
    d.add("za", "box", (0.42, 0.5, 0.5), e, rot_x_to_dir(v), "bd", "Scepter")
    c = vadd(e, vmul(v, 0.95))
    d.add("zk", "box", (0.62, 0.62, 0.62), c, rot(rot_x_to_dir(v), roll(45), pitch(45)), "am", "Scepter")
    for i, o in enumerate((up, vmul(up, -1), (0, 1, 0), (0, -1, 0))):
        nr = (0, 1, 0) if i < 2 else up
        blade(d, f"zb{i}", vadd(e, vmul(o, 0.15)), vadd(e, vadd(vmul(v, 1.9), vmul(o, 0.75))), 0.5, nr, 0.14, "b" if i < 2 else "bd", "Scepter")
    return finish(d, neon_names=("wt", "wf", "xt"), never=("wf", "wm", "wn", "wt", "xm", "xn", "xt", "z", "hkr", "hkz", "hho", "hsn", "vtk", "lsh", "lfe", "ltk", "sb", "kg", "ks", "kt"))

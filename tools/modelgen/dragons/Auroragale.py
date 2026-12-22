"""Auroragale – Hybrid Auroravel + Boreastor (Eis), Mythic, Grösse 9. Sturmdrache auf zwei Beinen, reitet einen Wolkenwirbel.

Erkennungsmerkmal: er steht mit offenen Armen auf Wolkenballen über einem Tornado aus schräg gekippten Ringen mit Windstreifen. Vier Lichtflügel, jeder ein Streifen Nordlicht
(Auroravel) mit Blitzrand (Boreastor), vier Blitzhörner nach hinten; der Schwanz schlingt sich in den Wirbel.
Gelenke: Neck, Neck2, Wing/WingTip, Wing2/WingTip2, Arm*, Leg*, Tail1..3, Ring (Wirbel).
"""
from dragons._bausteine import *

PAL = palette(
    (0.08, 0.50, 0.38),            # g   Tiefgrün
    light=(0.93, 0.98, 1.0),       # gl  Wolkenweiss
    dark=(0.04, 0.33, 0.31),       # gd  Tannengrün
    darker=(0.03, 0.17, 0.20),     # gdd Nacht
    belly=(0.42, 1.0, 0.70),       # b   Neonmint
    belly_dark=(0.10, 0.76, 0.66), # bd  Türkisgrün
    mouth=(0.95, 0.40, 0.55),
    eye=(1.0, 0.94, 0.22),         # am  Blitzgelb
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


def bolt(d, name, a, v, side, L, w, j):
    """Zickzack-Blitz: zwei Stücke und Spitze (4 Teile)."""
    v, side = norm(v), norm(side)
    n = norm(cross(v, side))
    side = cross(n, v)
    p = [a, vadd(a, vadd(vmul(v, L * 0.42), vmul(side, L * 0.13))), vadd(a, vadd(vmul(v, L * 0.5), vmul(side, -L * 0.1))), vadd(a, vmul(v, L))]
    plate(d, name + "0", p[0], p[1], w, w * 0.6, n, "am", j)
    plate(d, name + "1", p[1], p[2], w * 0.8, w * 0.62, n, "am", j)
    blade(d, name + "2", p[2], p[3], w * 1.15, n, w * 0.55, "am", j)


def windring(d, name, c, n, g, R, w, th, m, role, j):
    """Offener Wolkenring (Mittelradius R) aus m Quadern, Achse n."""
    n = norm(n)
    u = norm(cross((0, 1, 0), n))
    v = cross(n, u)
    for i in range(m):
        a = math.radians(g + 360 * i / m)
        o = vadd(vmul(u, math.cos(a)), vmul(v, math.sin(a)))
        d.add(f"{name}{i}", "box", (w, 2 * (R + w * 0.5) * math.tan(math.pi / m), th), vadd(c, vmul(o, R)), cols(o, cross(n, o), n), role, j)


def lichtband(d, pre, sd, s, pts, w, W, names):
    """Lichtflügel: Band entlang pts in zwei Lichtzonen, vorne ein gelber Blitzrand, hinten spitz auslaufend."""
    P = [mirror(p, s) for p in smooth(pts, 5)]
    w = mirror(w, s)
    jw, jt = names[0] + sd, names[1] + sd
    d.joint(jw, "Body", P[0]), d.joint(jt, jw, P[2])
    for i in range(5):
        a, b = P[i], P[i + 1]
        j = jw if i < 2 else jt
        t = norm(vsub(b, a))
        o = norm(vsub(w, vmul(t, dot(w, t))))
        n = norm(cross(t, o))
        B = W[i]
        if i < 4:
            a_, b_ = vlerp(a, b, -0.08), vlerp(a, b, 1.08)
            for q, (x, f, r) in enumerate(((0.28, 0.56, "b"), (0.74, 0.44, "bd"))):
                plate(d, f"{pre}m{sd}{i}{q}", vadd(a_, vmul(o, B * x)), vadd(b_, vmul(o, B * x)), B * f, 0.12 + 0.025 * (i % 2) + 0.06 * q, n, r, j)
            blade(d, f"{pre}s{sd}{i}", vadd(vlerp(a, b, 0.5), vmul(o, B * 0.9)), vadd(vlerp(a, b, 0.75), vmul(o, B * 1.45)), vlen(vsub(b, a)) * 0.9, n, 0.1, "g", j)
        else:
            tri(d, f"{pre}t{sd}", a, vadd(a, vmul(o, B * 0.96)), vadd(b, vmul(o, B * 0.1)), 0.12, "b", j)
        z = 0.15
        q0, q1 = vadd(a, vmul(o, z * (-1 if i % 2 else 1))), vadd(b, vmul(o, z * (1 if i % 2 else -1)))
        d.beam(f"{pre}z{sd}{i}", q0, q1, 0.36 - 0.04 * i, 0.3 - 0.03 * i, "am", j, up=n, extend=0.12)


def build():
    d = Dino("Auroragale", PAL, "BigTheropod", 0.55)
    Q = [(1.6, 1.7, 2.6, 0.24, 0.24), (-0.3, 2.5, 2.9, 0.4, 0.4), (-2.3, 1.5, 3.7, 0.56, 0.56), (-2.5, -0.1, 4.9, 0.72, 0.74), (-1.5, -0.35, 6.3, 1.05, 1.05), (-0.8, -0.2, 7.3, 1.35, 1.35),
         (-0.3, 0, 8.3, 1.1, 1.1), (0.35, 0.12, 9.6, 1.75, 1.7), (0.95, 0.1, 10.7, 1.05, 1.1), (0.95, 0, 11.7, 0.84, 0.88), (1.65, 0, 12.5, 0.78, 0.8)]
    S = leib(d, Q, 15, 5, 8, tails=3, necks=2, up=(-0.6, 0, 1), ring=None, fin=None, belly="b")
    k = dhead(d, vadd(Q[-1][:3], (0.08, 0, -0.22)), pitch(-8), 1.55, parent=S[-1]["j"], jaw_open=24, skull=(0.95, 0.86, 0.64), snout=(1.05, 0.55, 0.34), bridge=0.68, taper=0.76,
              nose="bump", brow=22, eye=1.15, upper=3, lower=2, tooth=0.14, fang=1.4, top="gd", lip="bd", under="b", cheek=False)
    eyes(d, k, 0.86, 1.2, 0.36)
    for sd, s in SIDES:                                          # vier Blitzhörner nach hinten
        bolt(d, f"ha{sd}", k.p((-0.1, s * 0.26, 0.6)), k.dir((-0.85, s * 0.28, 0.62)), k.dir((0.6, 0, 0.8)), 2.3, 0.36, "Head")
        bolt(d, f"hb{sd}", k.p((-0.2, s * 0.4, 0.32)), k.dir((-0.95, s * 0.6, 0.12)), k.dir((0.2, 0, 1)), 1.8, 0.32, "Head")
    # Tornado: offene Ringe, nach unten kleiner, jeder anders gekippt und versetzt
    d.joint("Ring", "Body", (0, 0, 4.0))
    RI = ((2.55, 2.2, 6, "b"), (1.55, 1.75, 5, "gl"), (0.6, 1.35, 5, "b"), (-0.3, 0.98, 5, "gl"), (-1.1, 0.62, 4, "b"))
    for i, (z, R, m, r) in enumerate(RI):
        g = math.radians(35 + 150 * i)
        windring(d, f"wi{i}", (-0.1 + 0.26 * math.cos(g), 0.26 * math.sin(g), z), (0.27 * math.cos(g), 0.27 * math.sin(g), 1), 25 * i, R, 0.62 - 0.05 * i, 0.56 - 0.03 * i, m, r, "Ring")
    d.box("wj", (0.62, 0.62, 1.1), (-0.05, 0.05, -1.75), "gl", "Ring", rot=rot(yaw(30), roll(8)))
    for i, r in enumerate(("am", "bd")):                         # Windstreifen schrauben sich aussen herum
        P = []
        for q in range(5):
            t = q / 4
            a = math.radians(-75 + 180 * i + 250 * t)
            R = 2.72 - 1.75 * t
            P.append((-0.1 + R * math.cos(a), R * math.sin(a), 2.9 - 4.0 * t))
        for q in range(4):
            c = vlerp(P[q], P[q + 1], 0.5)
            o = norm((c[0] + 0.1, c[1], -0.25))
            if q < 3:
                plate(d, f"wz{i}{q}", vlerp(P[q], P[q + 1], -0.06), vlerp(P[q], P[q + 1], 1.06), 0.6 - 0.05 * q, 0.22 + 0.03 * (q % 2), o, r, "Ring")
            else:
                blade(d, f"wz{i}{q}", vlerp(P[q], P[q + 1], -0.06), vlerp(P[q], P[q + 1], 1.4), 0.46, o, 0.2, r, "Ring")
    # Wolkenballen oben: Mitte und zwei Kissen unter den Füssen, fünf Ballen am Rand
    for i, (p, z) in enumerate((((-0.1, 0, 3.55), (2.7, 2.4, 1.1)), ((0.95, 1.05, 3.72), (1.9, 1.5, 1.0)), ((-0.35, -1.2, 3.74), (1.9, 1.5, 1.0)))):
        d.box(f"wc{i}", z, p, "gl", "Ring", rot=yaw((20, -12, 14)[i]))
    for i, (a, R, z, e) in enumerate(((-18, 2.0, 3.5, 1.7), (62, 2.4, 3.35, 1.3), (125, 2.1, 3.75, 1.75), (192, 2.2, 3.45, 1.4), (258, 2.4, 3.4, 1.5))):
        p = (-0.1 + R * math.cos(math.radians(a)), R * math.sin(math.radians(a)), z)
        d.box(f"wb{i}", (e, e, e * 0.72), p, "gl", "Ring", rot=rot(yaw(a), roll(16), pitch(8)))
        d.box(f"wd{i}", (e * 0.8, e * 0.8, e * 0.98), p, "gl", "Ring", rot=rot(yaw(a + 45), pitch(24)))
    top = 0.32 + 3.6 + 0.31
    drake_leg(d, "L", 1, (-0.6, 0.65, 7.2), (-0.3, 0.95, 5.9), (0.75, 1.05, top + 0.15), 0.95, claw=0.34, dark="gd")
    drake_leg(d, "R", -1, (-0.8, 0.75, 7.1), (-0.75, 1.05, 5.8), (-0.55, 1.2, top + 0.15), 0.95, claw=0.34, dark="gd")
    for sd, s in SIDES:
        A, B, C = (mirror(p, s) for p in ((0.55, 0.95, 9.7), (0.95, 2.1, 9.0), (2.1, 2.8, 9.7)))
        ju, jl = f"ArmUpper{sd}", f"ArmLower{sd}"
        d.joint(ju, "Body", A), d.joint(jl, ju, B)
        d.beam(f"au{sd}", A, B, 0.62, 0.7, "g", ju, extend=0.25)
        d.beam(f"al{sd}", B, C, 0.46, 0.5, "g", jl, extend=0.2)
        v = norm(vsub(C, B))
        d.beam(f"ah{sd}", C, vadd(C, vmul(v, 0.42)), 0.6, 0.3, "gd", jl)
        for i in range(3):
            d.spike(f"ak{sd}{i}", 0.24, 0.62, vadd(vadd(C, vmul(v, 0.45)), (-0.1 * (i - 1), s * 0.2 * (i - 1), 0.04)), vadd(v, (-0.35 * (i - 1), s * 0.35 * (i - 1), 0.45)), "w", jl)
        lichtband(d, "w", sd, s, [(0.05, 0.75, 10.1), (-0.6, 2.0, 11.7), (-1.1, 3.9, 12.9), (-1.8, 6.0, 13.2), (-2.8, 7.9, 12.3)], (-0.55, 0.0, -0.84), (1.8, 2.3, 2.5, 2.2, 1.6), ("Wing", "WingTip"))
        lichtband(d, "v", sd, s, [(-0.45, 0.7, 8.7), (-1.3, 2.3, 8.9), (-2.0, 4.1, 8.3), (-2.7, 5.8, 7.1), (-3.4, 7.1, 5.4)], (-0.6, -0.3, -0.75), (1.4, 1.8, 2.0, 1.8, 1.3), ("Wing2", "WingTip2"))
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su3", "su4", "su5"))
    return finish(d, neon_names=("wm", "vm", "wt", "vt"), never=("hsk", "hau", "wi", "wm", "vm", "wt", "vt", "wz", "sb", "lth", "ltk", "lsh", "lfe", "lfo", "au", "al", "ha", "hb"))

"""Frostvine – Hybrid Tempel + Eis, Rare. Ranken-Lindwurm: zwei Vorderbeine, langer Rankenleib schlängelt am Boden.

Erkennungsmerkmal: Farnwedel-Flügel aus grossen bereiften Blättern (je Blatt eine grüne und eine Eis-Hälfte), Rankenhörner,
Schwanz endet in einem Eisblatt-Büschel. Blassgrün, Eisblau, Weiss.
Gelenke: Neck, Neck2, Wing/WingTip, LegUpper/LegLower/Foot, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.70, 0.93, 0.78),            # g   bereiftes Blassgrün
    light=(0.52, 0.84, 1.0),       # gl  Eisblau
    dark=(0.22, 0.60, 0.46),       # gd  Ranke
    darker=(0.10, 0.32, 0.34),     # gdd
    belly=(0.97, 1.0, 1.0),        # b   Reif
    belly_dark=(0.42, 0.78, 0.50), # bd  Blattgrün
    mouth=(0.95, 0.52, 0.62),
    eye=(1.0, 0.86, 0.30),         # am  Bernstein
)


def prof(*st):
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def leaf(d, name, a, v, nrm, L, W, j, r1, r2, rib="b", th=0.09, belly=0.4):
    """Blatt: zwei Hälften in zwei Farben, dazu eine Mittelrippe."""
    v = norm(v)
    side = norm(cross(nrm, v))
    t, m = vadd(a, vmul(v, L)), vadd(a, vmul(v, L * belly))
    tri(d, name + "a", a, t, vadd(m, vmul(side, W / 2)), th, r1, j)
    tri(d, name + "b", a, t, vadd(m, vmul(side, -W / 2)), th, r2, j)
    if rib:
        d.beam(name + "r", a, vlerp(a, t, 0.88), 0.1, 0.17, rib, j, up=nrm)


def build():
    d = Dino("Frostvine", PAL, "Avian", 0.36)
    P = smooth([(-6.6, 1.5, 0.75), (-5.5, 0.9, 0.3), (-4.3, -0.55, 0.3), (-2.9, -0.55, 0.45), (-1.6, 0.1, 1.05), (-0.45, 0, 1.95), (0.55, 0, 2.7),
                (0.95, 0, 3.6), (0.95, 0, 4.5), (1.55, 0, 5.2)], 13)
    S = serpent(d, P, prof((0, 0.2, 0.2), (0.3, 0.5, 0.46), (0.52, 0.88, 0.86), (0.66, 1.05, 1.12), (0.76, 0.72, 0.74), (0.88, 0.52, 0.54), (1, 0.46, 0.48)),
                body=(0.46, 0.7), tails=4, necks=2, ring=None, fin=None)
    for i in (4, 7, 10):                                   # Blattkamm, abwechselnd Eis und Grün
        q = S[i]
        a = q["at"](0.1, 0, q["h"] * 0.42)
        blade(d, f"bk{i}", a, vadd(a, vadd(vmul(q["z"], 0.62), vmul(q["x"], -0.6))), 0.52, q["y"], 0.13, "gl" if i == 7 else "bd", q["j"])
    k = dhead(d, vadd(P[-1], (0.08, 0, -0.18)), pitch(-8), 1.12, parent=S[-1]["j"], jaw_open=15, skull=(0.86, 0.74, 0.58), snout=(1.05, 0.46, 0.29),
              bridge=0.6, taper=0.66, nose="bump", brow=14, eye=1.2, upper=2, lower=0, tooth=0.12, fang=1.3, cheek=False, top="gd", lip="gd",
              jaw=(0.94, 0.17))
    for sd, s in SIDES:                                          # Rankenhörner: weiter Bogen, Spitze rollt nach vorne ein
        k.horn(f"ho{sd}", (-0.15, s * 0.22, 0.54), (-0.95, s * 0.3, 0.45), 2.0, 0.17, 4, 38, (0, 1, 0), "gd", "gl", 0.55)
        a = k.p((-0.2, s * 0.34, 0.36))
        leaf(d, f"oh{sd}", a, k.dir((-0.9, s * 0.75, 0.1)), k.dir((0.3, 0, 1)), 1.05, 0.5, "Head", "bd", "gl", rib=None)
    # Farnwedel-Flügel: gebogene Ranke, daran überlappende Blätter
    A = smooth([(0.35, 0.42, 2.85), (-0.1, 1.35, 4.25), (0.0, 2.75, 5.55), (-0.55, 4.45, 6.1)], 4)
    for sd, s in SIDES:
        M = [mirror(p, s) for p in A]
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M[0]), d.joint(jt, jw, M[2])
        for i in range(4):
            w = 0.34 - 0.055 * i
            d.beam(f"wa{sd}{i}", M[i], M[i + 1], w, w, "gd", jw if i < 2 else jt, extend=w * 0.5)
        u, w0 = norm(mirror((-0.15, 0.78, 0.6), s)), mirror((-0.75, 0.05, -0.7), s)
        w0 = norm(vsub(w0, vmul(u, dot(u, w0))))
        n = norm(cross(u, w0))
        for i, (t, g, L, W) in enumerate(((0.7, 0, 3.0, 2.1), (1.65, 14, 3.9, 2.5), (2.65, 36, 4.1, 2.5), (3.7, 62, 3.6, 2.1))):
            q = int(t)
            a = vadd(vlerp(M[q], M[q + 1], t - q), vmul(n, 0.06 * i))
            g = math.radians(g)
            r = ("gl", "bd") if i % 2 == 0 else ("b", "gl")
            r = r if s > 0 else r[::-1]
            leaf(d, f"wl{sd}{i}", a, vadd(vmul(w0, math.cos(g)), vmul(u, math.sin(g))), n, L, W, jw if i < 2 else jt, *r, rib="gd" if i % 2 else None, belly=0.34)
        drake_leg(d, sd, s, (0.0, 0.52, 2.0), (0.0, 0.8, 1.15), (0.25, 0.85, 0.13), 0.72, nail="b", claw=0.32, foot=1.15, toes=2)
    # Eisblatt-Büschel am Schwanzende
    v = norm(vsub(P[0], P[1]))
    for i, (y, z, L) in enumerate(((0, 0.55, 1.7), (0.75, 0.2, 1.3), (-0.75, 0.2, 1.3))):
        a = vsub(P[0], vmul(v, 0.1))
        blade(d, f"se{i}", a, vadd(a, vmul(norm(vadd(v, vadd(vmul(cross((0, 0, 1), v), y), (0, 0, z)))), L)), 0.6, (0.4, 0, 1), 0.12, "gl" if i else "b", S[0]["j"])
    return finish(d, never=("oh", "ho"))

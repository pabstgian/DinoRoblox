"""Solarion – Ei "Sun", Secret, Grösse 10. Weisser Sonnen-Seraph auf zwei Beinen, dessen Schwanzspitze eine Sonnenkorona trägt.

Erkennungsmerkmal: der lange Schwanz schwingt hoch über den Rücken, an seiner Spitze lodert eine grosse Sonne mit Strahlenkranz
und steht wie ein Heiligenschein zwischen zwei Paar überlappender Federschwingen mit glühenden Spitzen.
Leib nach vorne geneigt, bereit zum Abheben; weisse Schuppen, Goldrüstung, vier Flammenhörner.
Gelenke zusätzlich: Wing/WingTip (oberes Paar), Wing2/WingTip2 (unteres Paar), ArmUpper L/R, Neck..Neck3, Tail1..5, Sun (an Tail5).
"""
from dragons._bausteine import *

PAL = palette(
    (0.98, 0.96, 0.92),            # g   Sonnenweiss
    light=(1.0, 0.86, 0.48),       # gl  Hellgold
    dark=(0.96, 0.66, 0.16),       # gd  Gold
    darker=(0.72, 0.32, 0.06),     # gdd Bernstein dunkel
    belly=(1.0, 0.78, 0.36),       # b   Goldbauch
    belly_dark=(1.0, 0.46, 0.06),  # bd  Glut-Orange
    mouth=(0.98, 0.40, 0.26),
    teeth=(1.0, 0.99, 0.94),
    eye=(1.0, 0.80, 0.26),         # am  Sonnenlicht
)


def kette(d, pre, P, W, J, sg=1, role="g", belly="b", fin=None, fh=0.6, nf=99):
    """Hals oder Schwanz: Stücke, Bauchplatten und Rückenzacken. sg = +1 läuft zum Kopf, -1 zur Schwanzspitze."""
    for i, w in enumerate(W):
        a, b = P[i], P[i + 1]
        x = norm(vsub(b, a))
        z = vmul(norm(cross(x, (0, 1, 0))), sg)
        d.beam(f"{pre}a{i}", a, b, w * 0.92, w, role, J[i], up=z, extend=0.3 * w)
        if belly:
            o = vmul(z, -w * 0.5)
            d.beam(f"{pre}b{i}", vadd(vlerp(a, b, 0.06), o), vadd(vlerp(a, b, 0.94), o), w * 0.6, 0.16, belly, J[i], up=z)
        if fin and i < nf:
            q = vadd(vlerp(a, b, 0.5), vmul(z, w * 0.4))
            blade(d, f"{pre}z{i}", q, vadd(q, vadd(vmul(z, fh * (0.4 + w * 0.6)), vmul(x, -0.5 * sg))), 0.4 + 0.3 * w, (0, 1, 0), 0.17, fin, J[i])


def schwinge(d, names, pre, S, E, W, hand, arm, bw, w, vane, tip, cover, ncov):
    """Federschwinge: Oberarm, Unterarm, lange Handfedern (vom Handgelenk) und Armfedern (vom Unterarm), darüber Deckfedern."""
    n = norm(cross(vsub(hand[0], W), vsub(arm[-1], W)))
    n = n if n[0] > 0 else vmul(n, -1)
    F = hand + arm
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731, B023
        jw, jt = f"{names[0]}{sd}", f"{names[1]}{sd}"
        d.joint(jw, "Body", M(S)), d.joint(jt, jw, M(W))
        d.beam(f"{pre}a{sd}", M(S), M(E), bw * 1.25, bw * 1.25, "g", jw, extend=0.3)
        d.beam(f"{pre}f{sd}", M(E), M(W), bw, bw, "g", jw, extend=0.3)
        d.box(f"{pre}k{sd}", (bw * 1.35,) * 3, M(W), "gd", jt, rot=rot(roll(35 * s), pitch(25)))
        d.spike(f"{pre}c{sd}", bw * 0.6, bw * 1.9, M(vadd(W, (0.1, 0.05, bw * 0.4))), M((0.7, 0.1, 0.9)), "bd", jt)

        def wurzel(i):
            return W if i < len(hand) else vlerp(W, E, 0.85 * (i - len(hand) + 1) / len(arm))
        for i, t in enumerate(F):
            a = vadd(wurzel(i), vmul(n, 0.1 * (i % 2)))
            v = vsub(t, a)
            nr = norm(vsub(n, vmul(norm(v), dot(n, norm(v)))))
            j = jt if i < len(hand) else jw
            plate(d, f"{pre}p{sd}{i}", M(vlerp(a, t, 0.03)), M(vlerp(a, t, 0.73)), w, 0.13, M(nr), vane, j)
            blade(d, f"{pre}t{sd}{i}", M(vlerp(a, t, 0.725)), M(t), w, M(nr), 0.13, tip, j)
        for q in range(ncov):                                    # Deckfedern
            i = 2 * q
            v = vsub(F[i], wurzel(i))
            nr = norm(vsub(n, vmul(norm(v), dot(n, norm(v)))))
            a = vadd(wurzel(i), vmul(n, 0.26))
            blade(d, f"{pre}d{sd}{q}", M(a), M(vadd(a, vmul(v, 0.48))), w * 1.15, M(nr), 0.16, cover, jt if i < len(hand) else jw)


def sonne(d, c, X, r, j, n=10):
    """Sonne mit Korona: runder leuchtender Kern, Strahlenkranz quer (von vorne) und vier Strahlen längs (von der Seite)."""
    X = norm(X)
    Z = norm(vsub((0, 0, 1), vmul(X, X[2])))
    Y = cross(Z, X)
    ball(d, "su", c, r, "am", j)
    for i, a in enumerate((38, 142, 218, 322)):
        o = vadd(vmul(X, math.cos(math.radians(a))), vmul(Z, math.sin(math.radians(a))))
        blade(d, f"sv{i}", vadd(c, vmul(o, r * 0.75)), vadd(c, vmul(o, r * 2.35)), r * 0.85, Y, 0.42, "bd", j)
    for i in range(n):
        a = math.radians(360 * i / n)
        o = vadd(vmul(Y, math.cos(a)), vmul(Z, math.sin(a)))
        big = i % 2 == 0
        blade(d, f"sr{i}", vadd(c, vmul(o, r * 0.75)), vadd(c, vmul(o, r * (2.7 if big else 2.0))), r * 0.75, X, 0.42 if big else 0.36,
              "bd" if big else "am", j)


def build():
    d = Dino("Solarion", PAL, "BigTheropod", 0.47)
    d.joint("Body", "Root", (0, 0, 4.7))
    torso(d, [(-1.7, 0, 4.2), (-0.5, 0, 4.5), (1.2, 0, 5.3), (2.4, 0, 6.3)], [(1.55, 1.6), (1.3, 1.3), (2.15, 2.15), (1.3, 1.35)], n=5, belly="b",
          keel=0.18, shoulder="gd")
    N = smooth([(2.2, 0, 6.1), (3.25, 0, 6.8), (3.55, 0, 8.0), (3.45, 0, 9.2), (4.3, 0, 9.9)], 5)
    J = ["Neck", "Neck", "Neck2", "Neck2", "Neck3"]
    for nm, par, t in (("Neck", "Body", 0), ("Neck2", "Neck", 2), ("Neck3", "Neck2", 4)):
        d.joint(nm, par, N[t])
    kette(d, "n", N, (1.28, 1.12, 1.0, 0.9, 0.84), J, fin="bd", fh=0.8, nf=4)
    k = dhead(d, (4.42, 0, 9.66), pitch(-12), 1.65, parent="Neck3", jaw_open=16, skull=(0.95, 0.82, 0.62), snout=(1.15, 0.5, 0.32), bridge=0.7,
              taper=0.74, nose="bump", brow=18, eye=1.15, upper=2, lower=1, fang=1.3, cheek=False, main="g", top="gd", lip="gd", under="b")
    for sd, s in SIDES:                                          # Flammenhörner: zwei Paare, gerade nach hinten gefächert
        k.horn(f"ho{sd}", (-0.12, s * 0.27, 0.56), (-0.75, s * 0.3, 0.75), 1.9, 0.27, 2, -10, (0, 1, 0), "gd", "bd")
        k.horn(f"hu{sd}", (-0.22, s * 0.38, 0.3), (-1, s * 0.55, 0.22), 1.15, 0.2, 1, 0, (0, 1, 0), "gd", "bd")
    # Schwingen
    schwinge(d, ("Wing", "WingTip"), "w", (1.35, 0.9, 6.1), (0.5, 2.2, 7.6), (1.2, 3.7, 9.3),
             [(-0.1, 6.2, 14.5), (-1.3, 8.3, 13.4), (-2.2, 9.7, 11.6), (-2.7, 9.9, 9.6)],
             [(-3.0, 8.4, 8.0), (-3.0, 6.2, 7.0)], 0.5, 1.75, "g", "bd", "gl", 3)
    schwinge(d, ("Wing2", "WingTip2"), "x", (0.0, 0.85, 5.0), (-0.9, 2.1, 5.6), (-0.7, 3.5, 6.1),
             [(-2.4, 8.2, 6.7), (-3.1, 7.9, 4.8), (-3.5, 6.6, 3.3)], [(-3.6, 4.5, 2.7)], 0.42, 1.6, "gl", "bd", "gd", 0)
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-0.9, 0.9, 4.2), (-0.7, 1.15, 2.4), (-0.75, 1.25, 0.22), 1.35, dark="gd", nail="bd", claw=0.27, foot=1.1)
        H, K, A = (1.75, 0.9 * s, 4.85), (1.35, 1.2 * s, 3.95), (2.35, 1.15 * s, 3.6)
        ju = d.joint(f"ArmUpper{sd}", "Body", H)
        d.beam(f"au{sd}", H, K, 0.55, 0.75, "g", ju, up=(1, 0, 0), extend=0.2)
        d.beam(f"al{sd}", K, A, 0.42, 0.46, "g", ju, extend=0.2)
        for i in range(2):
            d.spike(f"ak{sd}{i}", 0.24, 0.65, vadd(A, (0.12, (i - 0.5) * 0.3, 0)), (1, (i - 0.5) * 0.4, -0.6), "bd", ju)
    # Schwanz: schwingt nach hinten und hoch, trägt die Sonne
    T = smooth([(-1.9, 0, 4.1), (-4.1, 0, 3.4), (-6.2, 0, 4.4), (-7.3, 0, 7.2), (-6.5, 0, 10.8), (-3.6, 0, 13.4)], 10)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail3", "Tail4", "Tail4", "Tail5", "Tail5"]
    for i, t in enumerate((0, 2, 4, 6, 8)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    kette(d, "t", T, [1.36 - 0.082 * i for i in range(10)], J, sg=-1, belly=None, fin="bd", fh=0.75, nf=5)
    c = vadd(T[-1], vmul(norm(vsub(T[-1], T[-2])), 1.05))
    sonne(d, c, (1, 0, -0.1), 1.2, d.joint("Sun", "Tail5", T[-1]))
    return finish(d, neon=("am", "bd"), never=("wp", "wt", "wa", "wf", "xp", "xt", "xa", "xf", "su", "sr", "ta", "hho"))

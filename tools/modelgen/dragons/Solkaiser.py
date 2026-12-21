"""Solkaiser – Tempel-Insel, Secret, Grösse 10. Der Kaiser der Insel: ein goldener Drache, der aus weissem Tempelstein erwacht.

Erkennungsmerkmal: Kopf, Hals, Brust, Vorderbeine und Schwingen sind reines Gold, Hinterleib, Hinterbeine und Schwanz weisser
Stein; an der gezackten Grenze glüht Sonnenlicht. Riesige Sonnenschwingen aus Goldfedern,
Strahlenring hinter dem erhobenen Kopf, Sonnenherz auf der Brust.
Gelenke: Wing/WingTip, SunDisc (an Neck3), Neck..Neck3, FrontUpper.., LegUpper.., Tail1..5.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.76, 0.18),             # g   Gold
    light=(0.95, 0.93, 0.87),      # gl  weisser Tempelstein
    dark=(0.88, 0.52, 0.10),       # gd  Dunkelgold
    darker=(0.68, 0.65, 0.61),     # gdd Stein dunkel
    belly=(1.0, 0.91, 0.56),       # b   Hellgold
    belly_dark=(0.80, 0.16, 0.16), # bd  Kaiserrot
    mouth=(0.92, 0.38, 0.36),
    teeth=(1.0, 0.98, 0.92),
    eye=(1.0, 0.95, 0.42),         # am  Sonnenlicht
)


def wing(d, sd, s):
    """Sonnenschwinge: Arm, Hand, lange Schwungfedern (Hellgold mit dunkler Spitze) und darüber kurze Deckfedern."""
    S, E, W = (0.75, 1.0, 4.75), (-0.5, 2.3, 5.9), (0.35, 3.8, 7.4)
    prim = [(-0.7, 6.0, 11.6), (-1.1, 7.7, 10.7), (-1.5, 8.6, 9.2), (-1.8, 8.5, 7.4), (-2.1, 7.5, 5.8)]
    sec = [(-2.4, 6.1, 4.8), (-2.6, 4.7, 4.1), (-2.7, 3.2, 3.7)]
    jw, jt = f"Wing{sd}", f"WingTip{sd}"
    M = lambda p: mirror(p, s)
    d.joint(jw, "Body", M(S)), d.joint(jt, jw, M(W))
    d.beam(f"wa{sd}", M(S), M(E), 0.62, 0.62, "g", jw, extend=0.3)
    d.beam(f"wf{sd}", M(E), M(W), 0.5, 0.5, "g", jw, extend=0.3)
    d.box(f"wk{sd}", (0.7, 0.7, 0.7), M(W), "gd", jt, rot=rot(roll(30 * s), pitch(20)))
    d.spike(f"wc{sd}", 0.36, 1.0, M(vadd(W, (0.15, 0.1, 0.2))), M((0.9, 0.15, 0.8)), "w", jt)
    n = norm(cross(vsub(prim[1], W), vsub(sec[1], W)))         # Normale der Schwinge
    n = n if n[0] > 0 else vmul(n, -1)
    for i, t in enumerate(prim + sec):
        big = i < 5
        a = W if big else vlerp(W, vlerp(E, S, 0.15), (i - 4) / 3)
        a = vadd(a, vmul(n, 0.09 * (i % 2)))
        v = vsub(t, a)
        nr = norm(vsub(n, vmul(norm(v), dot(n, norm(v)))))
        w = 1.5 if big else 1.4
        j = jt if big else jw
        m = vlerp(a, t, 0.72)
        plate(d, f"wp{sd}{i}", M(a), M(m), w, 0.13, M(nr), "g", j)
        blade(d, f"wt{sd}{i}", M(vlerp(a, t, 0.715)), M(t), w, M(nr), 0.13, "gd", j)
    for i, (a, t, j) in enumerate(((W, prim[1], jt), (W, prim[3], jt), (vlerp(W, E, 0.6), sec[1], jw))):
        a, t = vadd(a, vmul(n, 0.3)), vadd(t, vmul(n, 0.25))      # Deckfedern vorne
        v = vsub(t, a)
        nr = norm(vsub(n, vmul(norm(v), dot(n, norm(v)))))
        blade(d, f"wd{sd}{i}", M(vadd(a, vmul(v, 0.02))), M(vadd(a, vmul(v, 0.52))), 1.3, M(nr), 0.16, "b", j)


def hind_leg(d, sd, s, H, F, w, kx=0.55, kz=0.47, main="g", dark="gd", nail="w", claw=0.3, toes=3, pre="l"):
    """Hinterbein: schräger Schenkel nach vorne unten, schmaler Unterschenkel nach hinten, Fersengelenk, Krallen."""
    H, F = mirror(H, s), mirror(F, s)
    K = (H[0] + kx * w, F[1], F[2] + (H[2] - F[2]) * kz)
    A = vadd(F, (-0.55 * w, 0, 0.62 * w))
    ju, jl, jf = f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    fw = (1, 0, 0)
    d.beam(f"{pre}th{sd}", vadd(H, (-0.12 * w, 0, 0.42 * w)), vlerp(H, K, 0.72), w, w * 1.25, main, ju, up=fw)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.3), K, w * 0.84, w * 0.92, main, ju, up=fw, extend=w * 0.4)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.62, w * 0.6, main, jl, up=fw, extend=w * 0.3)
    d.beam(f"{pre}fe{sd}", A, vadd(F, (0.05 * w, 0, 0.02 * w)), w * 0.56, w * 0.48, dark, jf, up=fw, extend=w * 0.14)
    d.box(f"{pre}fo{sd}", (w * 1.0, w * 0.86, w * 0.3), vadd(F, (w * 0.26, 0, 0)), dark, jf)
    for t in range(toes):
        q = -1 + 2 * t / (toes - 1)
        d.spike(f"{pre}cl{sd}{t}", w * claw, w * claw * 1.9, vadd(F, (w * 0.72, 0.3 * q * w, -0.02 * w)), (1, 0.3 * q, -0.2), nail, jf)


def fore_leg(d, sd, s, S, E, F, w, main="g", dark="gd", nail="w", claw=0.3, toes=3, pre="v",
             names=("FrontUpper", "FrontLower", "FrontFoot")):
    """Vorderbein: kräftiger Oberarm, Ellbogen nach hinten, schmaler Unterarm, Pranke mit Krallen."""
    S, E, F = (mirror(p, s) for p in (S, E, F))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    A = vadd(F, (-0.08 * w, 0, 0.16 * w))
    d.joint(ju, "Body", S), d.joint(jl, ju, E), d.joint(jf, jl, A)
    fw = (1, 0, 0)
    d.beam(f"{pre}th{sd}", vadd(S, (0, 0, 0.35 * w)), vlerp(S, E, 0.7), w * 0.95, w * 1.2, main, ju, up=fw)
    d.beam(f"{pre}tk{sd}", vlerp(S, E, 0.35), E, w * 0.8, w * 0.88, main, ju, up=fw, extend=w * 0.3)
    d.beam(f"{pre}sh{sd}", E, A, w * 0.62, w * 0.66, main, jl, up=fw, extend=w * 0.26)
    d.box(f"{pre}fo{sd}", (w * 1.02, w * 0.92, w * 0.32), vadd(F, (w * 0.2, 0, 0)), dark, jf)
    for t in range(toes):
        q = -1 + 2 * t / (toes - 1)
        d.spike(f"{pre}cl{sd}{t}", w * claw, w * claw * 1.9, vadd(F, (w * 0.66, 0.32 * q * w, -0.02 * w)), (1, 0.3 * q, -0.2), nail, jf)


def build():
    d = Dino("Solkaiser", PAL, "Sauropod", 0.54)
    d.joint("Body", "Root", (-0.7, 0, 3.4))
    # mächtiger Leib: hinten Stein, vorne Gold
    P = torso(d, [(-2.6, 0, 2.85), (-1.3, 0, 3.1), (0.5, 0, 3.95), (1.4, 0, 4.9)], [(1.85, 1.85), (1.55, 1.5), (2.5, 2.5), (1.5, 1.6)],
              n=6, role="g", belly="b", keel=0.2)
    for p in d.parts:
        if p.joint == "Body" and p.name[:2] in ("tr", "tk", "tb") and p.name[2] in "012":
            p.role = "gdd" if p.name[1] == "b" else "gl"
    for sd, s in SIDES:                                        # gezackte Grenze: Goldzacken greifen über den Stein, dazwischen Glut
        for i, (z, L) in enumerate(((3.95, 0.95), (3.2, 1.0))):
            a = (-0.5 + 0.1 * i, 0.98 * s, z)
            blade(d, f"gz{sd}{i}", a, (a[0] - L, 0.84 * s, z - 0.32), 0.75, (0, s, 0), 0.22, "g")
        G = [(-1.15, 0.5 * s, 4.2), (-0.8, 0.98 * s, 3.75), (-1.15, 1.02 * s, 3.4), (-0.75, 1.04 * s, 3.0), (-1.1, 0.95 * s, 2.55)]
        for i in range(4):                                     # Glutnaht
            d.beam(f"gg{sd}{i}", G[i], G[i + 1], 0.2, 0.17, "am", extend=0.12)
    # Sonnenherz auf der Brust
    hc, hn = (1.98, 0, 3.8), norm((0.85, 0, -0.35))
    gem(d, "he1", hc, (0, 0, 1), hn, 1.15, 0.3, "bd"), gem(d, "he2", vadd(hc, vmul(hn, 0.1)), (0, 0, 1), hn, 0.7, 0.3, "am")

    # langer Schwanenhals in Gold
    N = smooth([(1.25, 0, 4.7), (2.2, 0, 5.6), (2.35, 0, 6.9), (2.2, 0, 8.1), (3.0, 0, 9.0)], 5)
    J = ["Neck", "Neck", "Neck2", "Neck2", "Neck3"]
    for nm, par, t in (("Neck", "Body", 0), ("Neck2", "Neck", 2), ("Neck3", "Neck2", 4)):
        d.joint(nm, par, N[t])
    for i, w in enumerate((1.5, 1.26, 1.08, 0.96, 0.88)):
        x = norm(vsub(N[i + 1], N[i]))
        z = norm(cross(x, (0, 1, 0)))
        d.beam(f"ne{i}", N[i], N[i + 1], w * 0.92, w, "g", J[i], up=z, extend=0.3 * w)
        o = vmul(z, -w * 0.5)
        d.beam(f"nb{i}", vadd(vlerp(N[i], N[i + 1], 0.04), o), vadd(vlerp(N[i], N[i + 1], 0.92), o), w * 0.66, 0.16, "b", J[i], up=z)
        q = vadd(vlerp(N[i], N[i + 1], 0.45), vmul(z, w * 0.42))
        if i < 4:
            blade(d, f"nz{i}", q, vadd(q, vadd(vmul(z, 0.7), vmul(x, -0.55))), 0.74, (0, 1, 0), 0.18, "bd", J[i])
    k = dhead(d, (3.12, 0, 8.78), pitch(-9), 1.65, parent="Neck3", jaw_open=14, skull=(0.95, 0.84, 0.64), snout=(1.1, 0.54, 0.34), bridge=0.72,
              taper=0.78, nose="bump", brow=20, eye=1.1, upper=2, lower=1, tooth=0.13, fang=1.3, cheek=False, main="g", top="gd", lip="gd",
              under="b", socket="bd")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.28, 0.55), (-0.8, s * 0.45, 0.6), 1.9, 0.24, 3, -16, (0, 1, 0), "gl", "gd")
        k.blade(f"hw{sd}", (-0.12, s * 0.4, 0.25), (-0.95, s * 0.95, 0.2), 0.42, (0.3, 0, 1), 0.12, "gd")
    for i, (x, y, L) in enumerate(((0.36, 0, 0.8), (0.22, 0.28, 0.55), (0.22, -0.28, 0.55))):    # Kronzacken
        k.blade(f"kz{i}", (x, y, 0.62), (x - 0.12, y * 1.5, 0.66 + L), 0.32, (1, 0, 0), 0.14, "am" if i == 0 else "b")

    # Strahlenring hinter dem Kopf (offen, damit der Kopf frei steht)
    c, X = (2.05, 0, 9.15), norm((1, 0, 0.42))
    Z = norm(cross(X, (0, 1, 0)))
    d.joint("SunDisc", "Neck3", c)
    d.beam("sx", (2.75, 0, 8.75), vadd(c, vmul(Z, -1.1)), 0.36, 0.36, "gd", "SunDisc", extend=0.3)
    n = 8
    for i in range(n):
        a = math.radians(90 + 360 * i / n)
        o = vadd(vmul((0, 1, 0), math.cos(a)), vmul(Z, math.sin(a)))
        t = cross(X, o)
        d.add(f"sr{i}", "box", (0.26, 0.4, 1.36), vadd(c, vmul(o, 1.45)), cols(X, o, t), "bd", "SunDisc")
        if i == 4:                                             # unten steckt der Hals, dort kein Strahl
            continue
        a2 = vadd(c, vmul(o, 1.58))
        blade(d, f"st{i}", a2, vadd(a2, vmul(o, 1.15 if i % 2 == 0 else 0.8)), 0.7, X, 0.18, "am" if i % 2 == 0 else "g", "SunDisc")

    for sd, s in SIDES:
        wing(d, sd, s)
        # Hinterbeine Stein, Vorderbeine Gold
        hind_leg(d, sd, s, (-2.45, 0.95, 3.15), (-2.45, 1.34, 0.2), 1.42, main="gl", dark="gdd", nail="gd")
        fore_leg(d, sd, s, (0.7, 1.15, 3.95), (0.35, 1.45, 2.15), (1.0, 1.45, 0.18), 1.22, nail="gl")
    # langer Steinschweif, Glutringe, am Ende eine goldene Sonnenblüte
    T = smooth([(-2.9, 0, 2.8), (-4.4, 0, 1.9), (-6.1, 0.5, 1.15), (-7.7, 1.8, 1.4), (-8.2, 3.0, 2.9)], 8)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail3", "Tail4", "Tail5"]
    for i, t in enumerate((0, 2, 4, 6, 7)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    for i in range(8):
        w = 1.5 - 0.15 * i
        x = norm(vsub(T[i + 1], T[i]))
        z = vmul(norm(cross(x, (0, 1, 0))), -1)
        d.beam(f"ta{i}", T[i], T[i + 1], w, w, "gl" if i < 6 else "g", J[i], up=(0, 1, 0), extend=0.24)
        if i in (1, 3):
            q = vadd(vlerp(T[i], T[i + 1], 0.45), vmul(z, w * 0.42))
            blade(d, f"tz{i}", q, vadd(q, vadd(vmul(z, 0.55), vmul(x, 0.45))), 0.62, (0, 1, 0), 0.17, "gd", J[i])
    e, v = T[8], norm(vsub(T[8], T[7]))
    for i, a in enumerate((0, 42, -42)):
        o = rotate_about(v, (0, 1, 0), a)
        blade(d, f"te{i}", vadd(e, vmul(o, -0.15)), vadd(e, vmul(o, 1.7 if i == 0 else 1.25)), 0.75, (0, 1, 0), 0.2 - 0.02 * i, "am" if i == 0 else "g", "Tail5")
    for i, x in enumerate((-0.4, -1.2, -2.0)):                 # Rückenkamm Kaiserrot / Stein
        q = (x, 0, (4.6, 3.85, 3.65)[i])
        blade(d, f"rz{i}", q, vadd(q, (-0.7, 0, 0.75)), 0.8, (0, 1, 0), 0.18, "bd" if i == 0 else "gdd")
    return finish(d, never=("sr", "sx", "st", "wp", "wa", "wf"))

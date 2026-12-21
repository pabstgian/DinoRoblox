"""Auroravel – Eis-Insel, Mythic, Grösse 9. Schwebender Himmelsdrache, dessen Schwingen aus Nordlicht bestehen.

Erkennungsmerkmal: hoch aufgespannte Flügel, deren Haut ein gefalteter, leuchtender Lichtvorhang ist (Türkis -> Grün ->
Violett, gezackter Saum). Dazu S-Hals, lange Eishörner, angelegte Beine, sehr langer Schwanz mit Nordlicht-Fluke, Sterne auf
Flanken und Hals. Gelenke: FlipperFrontL/R (Flügel innen), WingTipL/R (aussen), Neck..Neck3, Tail1..5, LegUpper/Foot und
FrontUpper/FrontFoot L/R (angelegte Beine).
"""
from dragons._bausteine import *

PAL = palette(
    (0.26, 0.46, 0.86),            # g   Eismeer-Blau
    light=(0.35, 0.92, 0.95),      # gl  Türkis (Licht oben, Eis)
    dark=(0.17, 0.27, 0.66),       # gd  dunkles Blau
    darker=(0.09, 0.11, 0.34),     # gdd Nacht
    belly=(0.36, 0.26, 0.70),      # b   Sternenbauch (Nachtviolett)
    belly_dark=(0.84, 0.95, 1.0),  # bd  Eis/Schnee
    mouth=(0.72, 0.32, 0.96),      # p   Violett (Lichtsaum, Maul)
    mouth_dark=(0.38, 0.16, 0.60),
    eye=(0.36, 1.0, 0.60),         # am  Nordlicht-Grün
)
LICHT = ("gl", "am", "p")


def curtain(d, name, A, B, dA, dB, LA, LB, fold, flip, j, parts=(0.28, 0.36, 0.36)):
    """Ein Lichtstreifen zwischen den Linien A+dA*LA und B+dB*LB: zwei Felder und ein schräger Saum, um fold Grad gefaltet."""
    q = lambda P, v, L, t: vadd(P, vmul(v, L * t))  # noqa: E731
    t0 = 0.0
    for n, (f, r) in enumerate(zip(parts, LICHT)):
        t1 = t0 + f
        a0, a1, b0, b1 = q(A, dA, LA, t0), q(A, dA, LA, t1), q(B, dB, LB, t0), q(B, dB, LB, t1)
        p0, p1 = vlerp(a0, b0, 0.5), vlerp(a1, b1, 0.5)
        x = norm(vsub(p1, p0))
        w = vsub(vlerp(b0, b1, 0.5), vlerp(a0, a1, 0.5))
        h = vsub(w, vmul(x, dot(w, x)))
        W = vlen(h) * 1.05
        h = rotate_about(norm(h), x, fold)
        L = vlen(vsub(p1, p0))
        if n < 2:
            d.add(f"{name}{n}", "box", (L + 0.03, W, 0.07), vlerp(p0, p1, 0.5), cols(x, h, cross(x, h)), r, j)
        else:
            u = vmul(h, flip)
            d.add(f"{name}{n}", "wedge", (W, 0.07, L), vlerp(p0, p1, 0.5), cols(u, cross(x, u), x), r, j)
        t0 = t1


def tuck(d, sd, s, names, H, K, A, F, w, pre):
    """Angelegtes Bein im Flug: Schenkel, Unterschenkel, Fuss mit drei gestreckten Krallen."""
    H, K, A, F = (mirror(p, s) for p in (H, K, A, F))
    ju, jf = f"{names[0]}{sd}", f"{names[1]}{sd}"
    d.joint(ju, "Body", H), d.joint(jf, ju, A)
    d.beam(f"{pre}t{sd}", H, K, w, w * 1.35, "g", ju, extend=w * 0.3)
    d.beam(f"{pre}s{sd}", K, A, w * 0.58, w * 0.66, "g", ju, extend=w * 0.3)
    d.beam(f"{pre}f{sd}", A, F, w * 0.62, w * 0.4, "gd", jf, extend=w * 0.2)
    v = norm(vsub(F, A))
    for i in range(3):
        o = (0, (i - 1) * w * 0.24, 0)
        d.spike(f"{pre}k{sd}{i}", w * 0.26, w * 0.75, vadd(F, o), vadd(v, (0, (i - 1) * 0.25, -0.15)), "bd", jf)


def build():
    d = Dino("Auroravel", PAL, "MarineReptile", 0.62)
    d.joint("Body", "Root", (-0.2, 0, 3.6))
    torso(d, [(-1.9, 0, 3.3), (-0.8, 0, 3.4), (0.6, 0, 3.85), (1.55, 0, 4.5)], [(1.05, 1.0), (0.98, 0.92), (1.55, 1.55), (0.95, 1.0)], n=5, keel=0.14)
    # S-Hals
    N = smooth([(1.4, 0, 4.4), (2.35, 0, 5.05), (2.55, 0, 6.05), (2.85, 0, 7.0), (3.65, 0, 7.4)], 5)
    J = ["Neck", "Neck", "Neck2", "Neck2", "Neck3"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2]), d.joint("Neck3", "Neck2", N[4])
    for i, w in enumerate((0.98, 0.84, 0.74, 0.67, 0.62)):
        a, b = N[i], N[i + 1]
        t = norm(vsub(b, a))
        f = norm(cross((0, 1, 0), t))
        d.beam(f"ne{i}", a, b, w * 0.9, w, "g", J[i], up=(-1, 0, 0.6), extend=0.32 * w)
        d.beam(f"nb{i}", vadd(a, vmul(f, w * 0.52)), vadd(b, vmul(f, w * 0.52)), w * 0.6, 0.13, "b", J[i], up=f)
        if i < 4:                                             # Sterne am Hals
            for sd, s in SIDES:
                gem(d, f"ns{sd}{i}", vadd(vlerp(a, b, 0.5), (0, s * (w * 0.45 + 0.02), 0)), t, (0, 1, 0), 0.4 - 0.05 * i, 0.08, "bd" if i % 2 else "am", J[i])
        p = vadd(vlerp(a, b, 0.55), vmul(f, -w * 0.42))
        blade(d, f"nz{i}", p, vadd(p, vadd(vmul(f, -0.75), vmul(t, -0.55))), 0.6, (0, 1, 0), 0.14, "gl" if i % 2 else "bd", J[i])
    # Kopf: schmal und elegant, lange geschwungene Eishörner
    k = dhead(d, (3.8, 0, 7.2), pitch(-10), 1.4, parent="Neck3", jaw_open=15, skull=(0.95, 0.84, 0.62), snout=(1.15, 0.52, 0.32), bridge=0.7,
              taper=0.74, nose="bump", brow=16, eye=1.2, eye_z=0.55, upper=4, lower=2, fang=1.2, cheek=False, lip="gl")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.26, 0.58), (-0.85, s * 0.34, 0.6), 2.3, 0.26, 4, 13, (0, -1, 0), "bd", "gl")
        k.horn(f"hk{sd}", (-0.24, s * 0.4, 0.3), (-1, s * 0.6, 0.02), 1.0, 0.17, 2, 14, (0, -1, 0), "bd", "gl")
        k.blade(f"oh{sd}", (-0.1, s * 0.4, 0.12), (-0.75, s * 0.8, -0.18), 0.36, (0.3, 0, 1), 0.08, "gd")
    # Nordlicht-Schwingen: hoher Bogen, der Lichtvorhang fächert nach hinten aus
    n = 9
    for sd, s in SIDES:
        P = [mirror(p, s) for p in bez((0.85, 0.6, 4.35), (0.9, 2.3, 8.0), (0.5, 5.6, 9.6), (-1.2, 8.2, 8.9), n)]
        j1, j2 = f"FlipperFront{sd}", f"WingTip{sd}"
        d.joint(j1, "Body", P[0]), d.joint(j2, j1, P[4])
        for i, (a, b, w) in enumerate(((0, 2, 0.46), (2, 4, 0.38), (4, 6, 0.3), (6, 9, 0.21))):
            d.beam(f"fa{sd}{i}", P[a], P[b], w, w, "g" if i < 2 else "gd", j1 if i < 2 else j2, extend=0.16)
        d.box(f"fg{sd}", (0.5, 0.5, 0.5), P[4], "gd", j2, rot=rot(roll(40 * s), yaw(20)))
        d.spike(f"fc{sd}", 0.26, 0.85, P[4], (0.6, 0.1 * s, 1), "bd", j2)
        V, Ls = [], (2.5, 3.6, 4.7, 5.6, 6.1, 6.1, 5.6, 4.6, 3.4, 2.1)
        for i in range(n + 1):
            t = i / n
            V.append(norm((-1, s * (0.12 + 0.45 * t), -0.6 - 0.55 * math.sin(math.pi * t))))
        for i in range(n):
            curtain(d, f"vo{sd}{i}", P[i], P[i + 1], V[i], V[i + 1], Ls[i], Ls[i + 1], (13 if i % 2 else -13) * s, (1 if i % 2 else -1), j1 if i < 4 else j2)
        for i, q in ((2, j1), (4, j2), (6, j2), (8, j2)):         # Fingerknochen im Licht
            d.beam(f"ff{sd}{i}", P[i], vadd(P[i], vmul(V[i], Ls[i] * 0.74)), 0.13, 0.13, "gd", q)
    # Sterne auf der Flanke
    for sd, s in SIDES:
        for i, (x, z, y, w) in enumerate(((0.95, 4.0, 0.8, 0.42), (0.35, 3.55, 0.78, 0.3), (-1.3, 3.4, 0.54, 0.34))):
            gem(d, f"st{sd}{i}", (x, y * s, z), (0, 0, 1), (0, 1, 0), w, 0.1, "am" if i % 2 else "bd", "Body")
        tuck(d, sd, s, ("FrontUpper", "FrontFoot"), (0.95, 0.68, 3.45), (0.35, 1.0, 2.7), (1.15, 1.0, 2.25), (1.55, 1.0, 1.95), 0.56, "v")
        tuck(d, sd, s, ("LegUpper", "Foot"), (-1.6, 0.52, 3.1), (-1.15, 0.85, 2.2), (-2.2, 0.85, 1.75), (-2.75, 0.85, 1.55), 0.68, "l")
    # sehr langer Schwanz mit Nordlicht-Fluke
    T = smooth([(-1.8, 0, 3.3), (-3.3, 0, 2.85), (-4.9, 0, 1.95), (-6.6, 0, 1.6), (-8.2, 0, 2.3), (-9.2, 0, 3.7)], 7)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail4", "Tail5"]
    for i, a in enumerate((0, 2, 4, 5, 6)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[a])
    W = (0.96, 0.84, 0.72, 0.6, 0.49, 0.38, 0.28)
    tube(d, "ta", T, [(w, w) for w in W], "g", J)
    for i in range(7):
        x = norm(vsub(T[i + 1], T[i]))
        o = norm(cross(x, (0, 1, 0)))
        o = o if o[2] > 0 else vmul(o, -1)
        p = vadd(vlerp(T[i], T[i + 1], 0.6), vmul(o, W[i] * 0.4))
        blade(d, f"tz{i}", p, vadd(p, vadd(vmul(o, 0.8 - 0.06 * i), vmul(x, -0.55))), 0.58 - 0.03 * i, (0, 1, 0), 0.14, "bd" if i % 2 else "gl", J[i])
        if i < 5:
            d.beam(f"tb{i}", vadd(T[i], vmul(o, -W[i] * 0.5)), vadd(T[i + 1], vmul(o, -W[i] * 0.5)), W[i] * 0.6, 0.12, "b", J[i], up=o)
    e = T[-1]
    for sd, s in SIDES:
        a, b, c = vadd(e, (0.25, 0, -0.35)), vadd(e, (-0.2, 1.0 * s, 0.9)), vadd(e, (-0.9, 2.3 * s, 1.75))
        d.beam(f"fl{sd}", a, c, 0.17, 0.17, "gd", "Tail5", extend=0.1)
        for i, (p, q) in enumerate(((a, b), (vlerp(a, c, 0.5), c))):
            curtain(d, f"vq{sd}{i}", p, q, norm((-0.8, 0.12 * s, 0.65)), norm((-0.95, 0.35 * s, 0.35)), 2.6, 2.3 - 0.6 * i, 10 * s, -1 if i else 1, "Tail5")
    return finish(d, neon=("am",), neon_names=("vo", "vq"), keep=170, never=("hho", "vo", "ff", "vq"))

"""Glassclaw – Feuer-Insel, Rare, Grösse 4. Schlanker Räuberdrache mit Schwingen aus Obsidianglas.

Erkennungsmerkmal: Schwingen wie ein Kirchenfenster: dunkle Knochen, dazwischen Glasscheiben in Rosa und Magenta mit Splitterspitzen;
gebogene Glasklauen an den Vorderarmen. Läuft auf 2 Beinen, Kopf hoch am schlanken Hals.
Gelenke: Neck, Neck2, Wing/WingTip, ArmUpper/ArmLower/Hand, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.40, 0.20, 0.48),            # g   Pflaume
    light=(0.93, 0.62, 0.92),      # gl  Glas hell
    dark=(0.25, 0.13, 0.33),       # gd
    darker=(0.13, 0.08, 0.17),     # gdd Obsidian
    belly=(0.76, 0.62, 0.80),      # b
    belly_dark=(0.55, 0.40, 0.62), # bd
    mouth=(0.98, 0.45, 0.70), mouth_dark=(0.50, 0.08, 0.32),
    eye=(1.0, 0.26, 0.74),         # am  Magenta
)


def kette(d, n, P, S, J, parent="Body", role="g", belly=None, fin=None, fin_h=0.5, fin_w=0.6, fin_th=0.14, fin_every=1):
    """Hals oder Schwanz entlang P (vom Rumpf weg): S = (Breite, Höhe) je Stück, J = Gelenk je Stück (wird angelegt).
    belly = Rolle der Platten an der Unter-/Vorderseite, fin = Rolle(n) der Rückenzacken."""
    last = parent
    for i in range(len(P) - 1):
        a, b, (w, h), j = P[i], P[i + 1], S[i], J[i]
        if j != last:
            d.joint(j, last, a)
            last = j
        u = norm(vsub(b, a))
        f = norm(cross((0, 1, 0), vmul(u, -1) if n == "ta" else u))       # Bauchseite
        d.beam(f"{n}{i}", a, b, w, h, role if isinstance(role, str) else role[i], j, up=vmul(f, -1), extend=0.24 * min(w, h))
        if belly:
            o = vmul(f, h / 2)
            d.beam(f"{n}u{i}", vadd(vlerp(a, b, 0.04), o), vadd(vlerp(a, b, 0.96), o), w * 0.66, h * 0.16 + 0.03,
                   belly if isinstance(belly, str) else belly[i % len(belly)], j, up=f)
        if fin and i % fin_every == 0:
            back = u if n == "ta" else vmul(u, -1)
            p = vadd(vlerp(a, b, 0.5), vmul(f, -0.42 * h))
            blade(d, f"{n}f{i}", p, vadd(p, vadd(vmul(f, -fin_h * (0.4 + 0.6 * h)), vmul(back, 0.42 * fin_h))), fin_w * (0.3 + 0.7 * h),
                  (0, 1, 0), fin_th, fin if isinstance(fin, str) else fin[(i // fin_every) % len(fin)], j)


def build():
    d = Dino("Glassclaw", PAL, "Raptor", 0.61)
    d.joint("Body", "Root", (-0.3, 0, 2.2))
    torso(d, [(-1.3, 0, 2.15), (-0.5, 0, 2.2), (0.45, 0, 2.55), (1.0, 0, 3.0)], [(0.8, 0.85), (0.62, 0.64), (0.98, 1.05), (0.6, 0.64)], n=3, belly="b", belly2="bd")
    N = smooth([(0.9, 0, 2.9), (1.45, 0, 3.4), (1.5, 0, 4.1), (1.95, 0, 4.65)], 4)
    kette(d, "ne", N, [(0.62, 0.66), (0.54, 0.56), (0.48, 0.5), (0.46, 0.48)], ["Neck", "Neck", "Neck2", "Neck2"], belly="b", fin=("gl", "am"), fin_h=0.85, fin_w=0.8, fin_every=2)
    k = dhead(d, (2.02, 0, 4.53), pitch(-8), 1.05, parent="Neck2", jaw_open=18, skull=(0.9, 0.76, 0.54), snout=(1.05, 0.46, 0.28),
              bridge=0.7, taper=0.72, nose="flat", brow=26, eye=1.15, upper=3, lower=1, fang=1.4, cheek=False, top="gd", lip="gl", under="b")
    for sd, s in SIDES:                                            # zwei gerade Glashörner
        c = k.p((-0.12, s * 0.24, 0.46))
        crystal(d, f"ho{sd}", c, k.dir((-1, s * 0.28, 0.42)), 1.45, 0.2, "gl", "Head", spin=0, cut=0.55)
        k.blade(f"hp{sd}", (-0.15, s * 0.34, 0.25), (-0.8, s * 0.75, 0.2), 0.28, (0.2, 0, 1), 0.1, "am")
    for i, (x, z, h) in enumerate(((0.2, 3.0, 0.65), (-0.85, 2.6, 0.55))):
        blade(d, f"zk{i}", (x, 0, z - 0.15), (x - 0.45, 0, z + h * 0.8), 0.45, (0, 1, 0), 0.14, "am" if i % 2 else "gl")
    # Glasschwingen
    W, tips = (0.45, 2.3, 4.7), [(-0.8, 4.7, 6.7), (-2.0, 4.7, 5.2), (-2.5, 3.5, 3.8), (-2.0, 1.9, 3.0)]
    bat_wing(d, (0.45, 0.42, 3.0), (0.05, 1.25, 4.0), W, tips, (-0.7, 0.3, 2.5), bone=0.17, th=0.09, sag=0.26, membrane="gl", membrane2="am",
             bone_role="gd", finger_role="gd", claw="gl", inner_sag=0.22)
    for sd, s in SIDES:
        for i, t in enumerate(tips[:2]):                           # Splitterspitzen
            v = norm(vsub(t, W))
            crystal(d, f"gs{sd}{i}", mirror(vadd(t, vmul(v, -0.35)), s), mirror(v, s), 1.15 - 0.15 * i, 0.2, "gl", f"WingTip{sd}", spin=0, cut=0.6)
    T = smooth([(-1.2, 0, 2.15), (-2.3, 0, 1.85), (-3.4, 0, 1.85), (-4.4, 0, 2.5)], 4)
    kette(d, "ta", T, [(0.6, 0.6), (0.47, 0.47), (0.35, 0.35), (0.24, 0.24)], ["Tail1", "Tail1", "Tail2", "Tail3"], fin="gl", fin_h=0.6, fin_w=0.7, fin_every=2)
    v = norm(vsub(T[4], T[3]))
    for i, (a, L, r) in enumerate(((0, 1.25, "gl"), (38, 0.8, "am"), (-38, 0.8, "am"))):
        blade(d, f"se{i}", vadd(T[4], vmul(v, -0.12)), vadd(T[4], vmul(mvec(pitch(a), v), L)), 0.34, (0, 1, 0), 0.12, r, "Tail3")
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-0.8, 0.45, 2.1), (-0.55, 0.62, 1.2), (-0.65, 0.66, 0.12), 0.72, toes=2, nail="gl", claw=0.36, dark="gd")
        # schlanke Vorderarme, je drei gebogene Glasklauen
        H, E, A = (mirror(p, s) for p in ((0.6, 0.46, 2.55), (0.55, 0.85, 1.85), (1.3, 0.92, 1.75)))
        ju, jl, jh = f"ArmUpper{sd}", f"ArmLower{sd}", f"Hand{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, E), d.joint(jh, jl, A)
        d.beam(f"au{sd}", H, E, 0.36, 0.4, "g", ju, up=(1, 0, 0), extend=0.18)
        d.beam(f"al{sd}", E, A, 0.28, 0.3, "g", jl, extend=0.16)
        d.box(f"ha{sd}", (0.34, 0.44, 0.26), vadd(A, (0.08, 0, 0)), "gd", jh, rot=pitch(-12))
        for i in range(3):
            a = i - 1
            p0 = vadd(A, (0.2, 0.15 * a, 0.0))
            blade(d, f"km{sd}{i}", p0, vadd(p0, (0.85, 0.12 * a, -0.38)), 0.24, (0, 1, 0), 0.13, "am" if i != 1 else "gl", jh)
    return finish(d, never=("km", "gs"))

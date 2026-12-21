"""Nightfin – Feuer-Insel, Epic, Grösse 6. Schnittiger Seedrache mit breiten Mantaschwingen und Messerflosse.

Erkennungsmerkmal: hinter den Schwingen steht eine Haiflosse wie ein Messer mit glühender Schneide, breite Schwingen wie ein Manta, vier Flossenbeine,
Sichelflosse am Schwanz, glühende Kiemen. Gelenke: Neck, Neck2, FlipperFront/FlipperTip = Schwingen, FrontUpper/FrontLower und
FlipperBack/FlipperBackTip = Flossenbeine, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.17, 0.27, 0.56),            # g   Nachtblau
    light=(0.48, 0.66, 0.94),      # gl  Glanzblau
    dark=(0.10, 0.14, 0.33),       # gd
    darker=(0.17, 0.17, 0.24),     # gdd Obsidianboden
    belly=(0.88, 0.94, 1.0),       # b   heller Bauch
    belly_dark=(0.33, 0.34, 0.46), # bd  Bodenplatte hell
    mouth=(0.95, 0.42, 0.50), mouth_dark=(0.50, 0.10, 0.20),
    eye=(0.35, 0.88, 1.0),         # am  blaue Glut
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
    d = Dino("Nightfin", PAL, "MarineReptile", 0.85)
    d.joint("Body", "Root", (-0.2, 0, 1.9))
    torso(d, [(-2.0, 0, 1.45), (-0.9, 0, 1.6), (0.5, 0, 2.05), (1.35, 0, 2.7)], [(1.05, 1.0), (1.2, 1.15), (1.6, 1.65), (1.0, 1.05)], belly="b", keel=0.22)
    N = smooth([(1.2, 0, 2.55), (1.95, 0, 3.2), (2.15, 0, 4.1), (2.7, 0, 4.75)], 5)
    kette(d, "ne", N, [(1.0, 1.05), (0.88, 0.92), (0.78, 0.82), (0.72, 0.75), (0.7, 0.7)], ["Neck", "Neck", "Neck2", "Neck2", "Neck2"], belly="b", fin="gl",
          fin_h=0.6, fin_every=2)
    k = dhead(d, (2.85, 0, 4.6), pitch(-6), 1.3, parent="Neck2", jaw_open=18, skull=(0.95, 0.86, 0.6), snout=(1.15, 0.62, 0.34),
              bridge=0.85, taper=0.68, nose="flat", brow=20, eye=1.1, upper=4, lower=2, tooth=0.17, fang=1.1, top="gd", lip="b", under="b", cheek=False)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.28, 0.56), (-0.85, s * 0.35, 0.6), 1.35, 0.23, 3, 22, (0, -1, 0), "bd", "b", 0.5)
        for i, (v, L) in enumerate((((-0.55, 1.0, 0.5), 0.95), ((-0.85, 0.75, -0.05), 0.8))):
            k.blade(f"of{sd}{i}", (-0.1, s * 0.4, 0.32 - 0.15 * i), (-0.1 + v[0] * L, s * (0.4 + v[1] * L), 0.32 + v[2] * L), 0.42, (0.6, 0, 1), 0.1, "am" if i else "gl")
        for i in range(3):                                         # glühende Kiemen am Halsansatz
            c = vadd(vlerp(N[0], N[2], 0.12 + 0.3 * i), (0, (0.51 - 0.035 * i) * s, 0))
            d.box(f"ki{sd}{i}", (0.12, 0.1, 0.66 - 0.08 * i), c, "am", "Neck", rot=pitch(40))
        blade(d, f"gs{sd}", (0.85, 0.76 * s, 2.3), (-1.7, 0.56 * s, 1.55), 0.3, (0, 1, 0), 0.12, "gl")        # Glanzstreifen
    # Mantaschwingen: breit, Vorderkante glüht
    S, E, W = (0.75, 0.7, 2.75), (0.55, 2.0, 4.1), (0.75, 3.6, 5.0)
    tips = [(-0.9, 7.0, 5.9), (-2.4, 6.0, 4.4), (-2.9, 4.0, 3.0)]
    bat_wing(d, S, E, W, tips, (-1.3, 0.55, 2.0), bone=0.24, th=0.08, sag=0.1, membrane="gl", membrane2="gl", bone_role="g", finger_role="gd", claw="am",
             names=("FlipperFront", "FlipperTip"), inner_sag=0.12)
    for sd, s in SIDES:
        q = norm(vsub(tips[0], W))
        blade(d, f"wl{sd}", mirror(vadd(W, (0.05, 0, 0.1)), s), mirror(vadd(vadd(tips[0], vmul(q, 0.5)), (0, 0, 0.05)), s), 0.42, mirror((1, 0.3, 0), s), 0.26, "am", f"FlipperTip{sd}")
        for i in range(2):                                         # Leuchtstreifen in der Schwinge
            m = vlerp(tips[i], tips[i + 1], 0.5)
            blade(d, f"wg{sd}{i}", mirror(vlerp(W, m, 0.75), s), mirror(vlerp(W, m, 0.2), s), 0.3, mirror(cross(vsub(tips[i], W), vsub(tips[i + 1], W)), s), 0.14, "am", f"FlipperTip{sd}")
    # Flossenbeine: Schulter, Unterarm, breite Schwimmhand
    for sd, s in SIDES:
        for n, pre, H, K, F, w in ((("FrontUpper", "FrontLower"), "v", (0.75, 0.7, 1.85), (0.35, 1.35, 1.1), (0.95, 1.75, 0.18), 0.72),
                                   (("FlipperBack", "FlipperBackTip"), "l", (-1.6, 0.5, 1.4), (-1.15, 1.05, 0.95), (-1.75, 1.45, 0.16), 0.66)):
            H, K, F = (mirror(p, s) for p in (H, K, F))
            a, b = n[0] + sd, n[1] + sd
            d.joint(a, "Body", H), d.joint(b, a, K)
            d.beam(f"{pre}a{sd}", H, K, w, w * 1.15, "g", a, up=(1, 0, 0), extend=0.3)
            d.beam(f"{pre}b{sd}", K, F, w * 0.72, w * 0.8, "g", b, up=(1, 0, 0), extend=0.25)
            for i, y in enumerate((-0.42, 0.08, 0.6)):
                v = norm((1, y * s, 0))
                blade(d, f"{pre}c{sd}{i}", vadd(F, vmul(v, -0.3)), vadd(F, vmul(v, 1.45 - 0.15 * i)), 0.72, (0, 0, 1), 0.2 - 0.02 * i, "gd" if i % 2 == 0 else "gl", b)
    # Schwanz in einer weichen Kurve bis zur Sichelflosse
    T = smooth([(-1.9, 0, 1.45), (-3.2, 0, 1.15), (-4.6, 0, 1.15), (-5.9, 0, 1.75), (-6.8, 0, 2.7)], 6)
    kette(d, "ta", T, [(0.95, 0.92), (0.8, 0.78), (0.66, 0.64), (0.52, 0.5), (0.4, 0.38), (0.28, 0.28)], ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail4"],
          fin=None)
    # Messerflosse hinter den Schwingen
    tri(d, "me", (-1.95, 0, 1.75), (-3.5, 0, 1.35), (-4.35, 0, 3.45), 0.22, "gl", "Tail1")
    plate(d, "ms", (-1.95, 0, 1.76), (-4.33, 0, 3.5), 0.2, 0.28, (0, 1, 0), "am", "Tail1")
    e = T[6]
    tri(d, "tf0", vadd(e, (0.35, 0, -0.4)), vadd(e, (-0.25, 0, 0.0)), vadd(e, (-0.75, 0, 2.0)), 0.16, "gl", "Tail4")
    tri(d, "tf1", vadd(e, (0.3, 0, -0.35)), vadd(e, (-0.2, 0, 0.1)), vadd(e, (-1.65, 0, -0.45)), 0.16, "gl", "Tail4")
    plate(d, "tf2", vadd(e, (0.1, 0, -0.1)), vadd(e, (-0.66, 0, 1.75)), 0.16, 0.22, (0, 1, 0), "am", "Tail4")
    return finish(d, first=("neu", "tb", "hut", "hlt"), never=("ms", "wl", "tf"))

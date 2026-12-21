"""Magmalet – Feuer-Insel, Common, Grösse 2. Kleiner schleichender Lindwurm mit langem, tiefem Leib.

Erkennungsmerkmal: lang und tief auf vier gespreizten Beinen, S-Hals hoch aufgerichtet, leuchtende Lavarisse an den Flanken,
steil aufgestellte Flügel, grosse Grabkrallen vorne. Gelenke: Tail1..4, Neck, Neck2, Wing/WingTip, vier Beine.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.54, 0.12),             # g   Orange
    light=(0.96, 0.30, 0.12),      # gl  Glutrot (Flughaut)
    dark=(0.60, 0.22, 0.12),       # gd  Rostbraun
    darker=(0.32, 0.13, 0.11),     # gdd
    belly=(1.0, 0.92, 0.70),       # b   Creme
    belly_dark=(0.90, 0.36, 0.10), # bd  Rissrand
    mouth=(0.93, 0.40, 0.36),
    eye=(1.0, 0.92, 0.30),         # am  Lava
)


def eyes(d, k, W, e=1.4, z=0.4, brow=10.0, top="gd", drop=0.0):
    """Grosse Augen, die um die vordere Schädelkante laufen: von vorne, schräg und von der Seite sichtbar."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh") or p.name in ("hroof", "hju", "hbrt"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.24 * e, 0.33 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.12 * e), z), "gdd")
        k.box(f"av{sd}", (0.31 * e, 0.18 * e, 0.24 * e), (x + 0.045 - 0.155 * e, s * (y + 0.045 - 0.09 * e), z), "am")
        k.box(f"aw{sd}", (0.17 * e, 0.115 * e, 0.2 * e), (x + 0.065 - 0.085 * e, s * (y + 0.065 - 0.0575 * e), z), "k")
        k.box(f"ax{sd}", (0.07 * e, 0.06 * e, 0.07 * e), (x + 0.08 - 0.085 * e, s * (y + 0.08 - 0.03 * e), z + 0.055 * e), "w", lod=LOD_DETAIL)
        k.box(f"ay{sd}", (0.56 * e, 0.3 * e, 0.11), (x + 0.05 - 0.26 * e, s * (y + 0.04 - 0.14 * e), z + 0.2 * e - drop), top, r=pitch(-brow))


def bein(d, sd, s, H, K, A, F, w=0.55, names=("LegUpper", "LegLower", "Foot"), pre="l", main="g", dark="gd", nail="w", toes=3,
         fd=(1, 0, 0), claw=0.42):
    """Schlichtes Drachenbein: H Hüfte, K Knie, A Ferse/Handgelenk, F Ballen. fd = Richtung der Zehen."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    fw, fd = (1, 0, 0), norm(fd)
    d.beam(f"{pre}th{sd}", vadd(H, vmul(norm(vsub(H, K)), w * 0.45)), vadd(K, vmul(norm(vsub(K, H)), w * 0.3)), w, w * 1.16, main, ju, up=fw)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.66, w * 0.76, main, jl, up=fw, extend=w * 0.34)
    if vlen(vsub(F, A)) > w * 0.45:
        d.beam(f"{pre}fe{sd}", A, F, w * 0.56, w * 0.5, dark, jf, up=fw, extend=w * 0.2)
    a, b = vadd(F, vmul(fd, -0.3 * w)), vadd(F, vmul(fd, 0.72 * w))
    d.beam(f"{pre}fo{sd}", a, b, w * 0.9, w * 0.34, dark, jf)
    for t in range(toes):
        q = -1 + 2 * t / (toes - 1)
        d.spike(f"{pre}cl{sd}{t}", w * 0.27, w * claw * 1.25, vadd(b, (0, q * w * 0.31, -0.03 * w)), vadd(fd, (0, q * 0.22, -0.22)), nail, jf)


def hals(d, P, sizes, joints, role="g", belly="b"):
    """Gebogener Hals mit Kehlplatten."""
    for i, (w, h) in enumerate(sizes):
        a, b = P[i], P[i + 1]
        f = norm(cross((0, 1, 0), vsub(b, a)))
        d.beam(f"ne{i}", a, b, w, h, role, joints[i], up=vmul(f, -1), extend=0.3 * h)
        o = vmul(f, h * 0.5)
        d.beam(f"nb{i}", vadd(a, o), vadd(b, o), w * 0.62, 0.13, belly, joints[i], up=f)


def zacken(d, items, role="gd", th=0.14, lean=20.0):
    """Rückenzacken aus je einem Keil: (Mitte am Rücken, Höhe, Länge, Neigung des Rückens in Grad, Gelenk)."""
    for i, (q, h, w, a, j) in enumerate(items):
        R0 = pitch(a + lean)
        d.add(f"za{i}", "wedge", (w, th, h), vadd(q, mvec(R0, (0, 0, h * 0.42))), R0, role, j)


def schwanz(d, ctrl, sizes, joints, role="g"):
    """Weich gebogener, spitz zulaufender Schwanz. Gibt Punkte zurück."""
    T = smooth(ctrl, len(sizes))
    par = "Body"
    for i, j in enumerate(joints):
        if j != par:
            d.joint(j, par, T[i])
            par = j
    for i, w in enumerate(sizes):
        d.beam(f"ta{i}", T[i], T[i + 1], w, w * 0.94, role, joints[i], extend=0.26 * w)
    return T


def riss(d, name, pts, w, j):
    """Lavariss: gezackter Leuchtstreifen auf der Haut, mit dunklem Rand."""
    for i in range(len(pts) - 1):
        d.beam(f"{name}{i}", pts[i], pts[i + 1], 0.1, w, "am", j, extend=w * 0.5)


def build():
    d = Dino("Magmalet", PAL, "Sprawler", 0.56)
    d.joint("Body", "Root", (-0.5, 0, 1.25))
    torso(d, [(-1.8, 0, 1.15), (-0.7, 0, 1.15), (0.45, 0, 1.35), (1.05, 0, 1.8)], [(1.0, 0.95), (0.82, 0.8), (1.1, 1.08), (0.7, 0.72)], n=4)
    N = smooth([(0.9, 0, 1.6), (1.45, 0, 2.0), (1.5, 0, 2.7), (1.95, 0, 3.25)], 3)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    hals(d, N, [(0.68, 0.7), (0.58, 0.6), (0.52, 0.54)], ["Neck", "Neck2", "Neck2"])
    k = dhead(d, (2.1, 0, 3.05), pitch(-6), 1.35, parent="Neck2", jaw_open=15, skull=(0.95, 0.9, 0.66), snout=(1.0, 0.6, 0.32),
              bridge=0.55, taper=0.66, nose="flat", brow=None, upper=2, lower=0, tooth=0.1, fang=1.2, jaw=(0.94, 0.16), cheek=False, lip="gd")
    eyes(d, k, 0.9, 1.3, 0.38, 14)
    k.add("nh", "pyramid", (0.2, 0.16, 0.36), (k.a["xe"] - 0.3, 0, 0.44), "b", r=pitch(18))    # Nasenhörnchen
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.28, 0.6), (-0.8, s * 0.5, 0.5), 1.05, 0.23, 3, 26, (0, 1, 0), "gdd", "b")
        riss(d, f"ri{sd}", [mirror(q, s) for q in ((-1.15, 0.45, 1.5), (-0.85, 0.43, 1.05), (-0.45, 0.45, 1.45), (-0.1, 0.48, 1.15))], 0.16, "Body")
    for sd, s in SIDES:
        bein(d, sd, s, (-1.55, 0.5, 1.2), (-1.1, 0.85, 0.85), (-1.6, 0.9, 0.42), (-1.5, 0.92, 0.12), 0.54, toes=2)
        bein(d, sd, s, (0.45, 0.52, 1.35), (0.1, 0.9, 0.85), (0.6, 0.92, 0.26), (0.7, 0.92, 0.1), 0.54, ("FrontUpper", "FrontLower", "FrontFoot"), pre="v", claw=0.85)   # Grabkrallen
    zacken(d, [((1.2, 0, 2.5), 0.4, 0.46, 75, "Neck2"), ((0.85, 0, 2.15), 0.42, 0.5, 40, "Neck"), ((0.2, 0, 1.85), 0.46, 0.54, 12, "Body"),
               ((-0.6, 0, 1.58), 0.44, 0.52, 0, "Body"), ((-1.5, 0, 1.6), 0.44, 0.52, 0, "Body"), ((-2.5, 0.05, 1.22), 0.38, 0.44, 25, "Tail1")])
    bat_wing(d, (0.45, 0.42, 1.75), (0.0, 1.1, 2.55), (0.15, 1.6, 3.6), [(-0.75, 2.75, 5.2), (-1.85, 2.75, 4.1), (-2.2, 2.1, 2.7)],
             (-0.85, 0.36, 1.4), bone=0.17, th=0.08, sag=0.28, membrane="gl", bone_role="g", finger_role="gd", pre="f")
    T = schwanz(d, [(-2.15, 0, 1.12), (-3.0, 0.25, 0.7), (-4.0, -0.1, 0.4), (-4.8, -0.3, 0.6), (-5.2, -0.1, 1.15)], [0.74, 0.58, 0.44, 0.32, 0.22],
                ["Tail1", "Tail2", "Tail2", "Tail3", "Tail4"])
    v = norm(vsub(T[-1], T[-2]))
    blade(d, "ts", vadd(T[-1], vmul(v, -0.08)), vadd(T[-1], vmul(v, 0.95)), 0.6, (0, 1, 0), 0.18, "am", "Tail4")
    blade(d, "tt", vadd(T[-1], vmul(v, -0.12)), vadd(T[-1], vmul(v, 0.45)), 0.95, (0, 1, 0), 0.12, "bd", "Tail4")
    return finish(d, never=("f", "t", "ne", "r"))

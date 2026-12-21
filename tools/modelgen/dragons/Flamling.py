"""Flamling – Feuer-Insel, Common, Grösse 2. Das klassische Feuerdrachen-Baby, sitzt stolz aufrecht.

Erkennungsmerkmal: rubinrot, brennender Kamm von der Stirn bis zum Nacken, goldgelber Bauch, grosse glühende Bernsteinflügel,
Schwanz um die Hinterbeine gelegt mit Pfeilspitze.
"""
from dragons._bausteine import *

PAL = palette(
    (0.88, 0.07, 0.17),            # g   Rubinrot
    light=(0.96, 0.60, 0.10),      # gl  Bernstein (Flughaut, glüht)
    dark=(0.60, 0.03, 0.14),       # gd  Dunkelrubin
    darker=(0.34, 0.02, 0.10),     # gdd
    belly=(1.0, 0.87, 0.64),       # b   Goldgelb
    belly_dark=(1.0, 0.45, 0.10),  # bd  Flammenorange
    mouth=(1.0, 0.56, 0.52),
    eye=(1.0, 0.90, 0.28),         # am  Gelbglut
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


def build():
    d = Dino("Flamling", PAL, "Ceratopsian", 0.58)
    d.joint("Body", "Root", (-0.7, 0, 1.0))
    torso(d, [(-1.0, 0, 0.75), (-0.5, 0, 1.4), (0.0, 0, 2.15), (0.2, 0, 2.75)], [(1.15, 1.1), (0.95, 0.95), (1.12, 1.15), (0.74, 0.76)], n=4, keel=0.2)
    N = [(0.15, 0, 2.55), (0.3, 0, 3.05), (0.62, 0, 3.45)]
    d.joint("Neck", "Body", N[0])
    hals(d, N, [(0.72, 0.74), (0.66, 0.66)], ["Neck", "Neck"])
    k = dhead(d, (0.75, 0, 3.3), pitch(-2), 1.35, parent="Neck", jaw_open=17, skull=(0.92, 1.02, 0.78), snout=(0.82, 0.62, 0.36),
              bridge=0.62, taper=0.74, nose="flat", brow=None, upper=2, lower=0, tooth=0.11, fang=1.2, jaw=(0.94, 0.17), cheek=False, lip="gd")
    eyes(d, k, 1.02, 1.4, 0.42, 8)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.34, 0.74), (-0.75, s * 0.32, 0.8), 1.0, 0.24, 2, 16, (0, -1, 0), role="gdd", tip_role="b")
        # Hinterbeine angezogen (sitzt), Vorderbeine stützen
        bein(d, sd, s, (-1.0, 0.6, 0.8), (-0.2, 0.9, 1.05), (-0.35, 0.95, 0.35), (0.1, 0.97, 0.12), 0.66, toes=2)
        bein(d, sd, s, (0.1, 0.55, 2.05), (0.2, 0.68, 1.2), (0.72, 0.6, 0.24), (0.78, 0.6, 0.1), 0.48, ("FrontUpper", "FrontLower", "FrontFoot"), pre="v")
    # Flammenkamm: Stirn -> Hinterkopf -> Nacken
    for i, (a, b, w) in enumerate((((0.34, 0.74), (0.02, 1.32), 0.46), ((0.02, 0.76), (-0.5, 1.5), 0.52), ((-0.28, 0.52), (-1.0, 1.0), 0.5))):
        k.blade(f"fl{i}", (a[0], 0, a[1]), (b[0], 0, b[1]), w, (0, 1, 0), 0.16, "bd")
        k.blade(f"fk{i}", (a[0], 0, a[1]), (a[0] + (b[0] - a[0]) * 0.6, 0, a[1] + (b[1] - a[1]) * 0.6), w * 0.62, (0, 1, 0), 0.24, "am")
    blade(d, "fn", (0.1, 0, 3.1), (-0.65, 0, 3.4), 0.58, (0, 1, 0), 0.2, "bd", "Neck")
    zacken(d, [((-0.42, 0, 2.55), 0.46, 0.56, 58, "Body"), ((-0.9, 0, 1.8), 0.46, 0.56, 55, "Body"), ((-1.4, 0, 1.1), 0.4, 0.5, 35, "Body")])
    bat_wing(d, (-0.25, 0.42, 2.45), (-0.8, 1.25, 3.05), (-0.75, 1.95, 3.9), [(-1.5, 3.7, 4.5), (-2.15, 3.35, 3.05), (-2.05, 2.2, 1.95)],
             (-0.9, 0.42, 1.45), bone=0.19, th=0.09, sag=0.24, membrane="gl", bone_role="g", finger_role="gd", pre="f")
    T = schwanz(d, [(-1.2, 0, 0.55), (-2.0, 0.1, 0.34), (-2.75, 0.55, 0.42), (-3.0, 1.0, 0.95)], [0.72, 0.56, 0.42, 0.3], ["Tail1", "Tail1", "Tail2", "Tail2"])
    v = norm(vsub(T[-1], T[-2]))
    q = norm(cross(v, (0.3, 0.9, 0.2)))
    e = vadd(T[-1], vmul(v, -0.04))
    m = norm(cross(v, q))
    blade(d, "pf", e, vadd(e, vmul(v, 1.0)), 1.1, m, 0.2, "gd", "Tail2")
    return finish(d, neon_names=("hfl", "hfk", "fn", "fm"), never=("f", "hf", "p", "ne", "t"))

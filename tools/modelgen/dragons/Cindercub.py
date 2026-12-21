"""Cindercub – Feuer-Insel, Common, Grösse 2. Verspieltes, rauchgraues Drachenjunges mitten im Sprung.

Erkennungsmerkmal: stösst sich mit den Hinterbeinen ab, Vorderpfoten nach vorne gestreckt, vier glühende Pfoten, lange nach
hinten gelegte Flügel und Hörner, Schwanz mit Glutquaste.
"""
from dragons._bausteine import *

PAL = palette(
    (0.47, 0.38, 0.48),            # g   Rauchviolett, dunkel
    light=(0.88, 0.25, 0.20),      # gl  Flughaut, Glutrot
    dark=(0.31, 0.23, 0.32),       # gd  dunkel
    darker=(0.21, 0.16, 0.21),     # gdd
    belly=(0.98, 0.86, 0.78),      # b   Bauch hell
    belly_dark=(0.98, 0.42, 0.14), # bd  Glut dunkel
    mouth=(0.96, 0.50, 0.44),
    eye=(1.0, 0.70, 0.14),         # am  Glut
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
    d = Dino("Cindercub", PAL, "Ceratopsian", 0.53)
    d.joint("Body", "Root", (-0.4, 0, 1.95))
    torso(d, [(-1.45, 0, 1.75), (-0.6, 0, 1.98), (0.4, 0, 2.2), (0.95, 0, 2.6)], [(0.92, 0.92), (0.76, 0.76), (1.02, 1.08), (0.64, 0.66)], n=4)
    N = [(0.85, 0, 2.45), (1.3, 0, 2.95), (1.6, 0, 3.3)]
    d.joint("Neck", "Body", N[0])
    hals(d, N, [(0.62, 0.64), (0.54, 0.56)], ["Neck", "Neck"])
    k = dhead(d, (1.75, 0, 3.12), pitch(-4), 1.45, parent="Neck", jaw_open=20, skull=(0.95, 0.96, 0.7), snout=(0.9, 0.5, 0.3),
              bridge=0.7, taper=0.72, nose="flat", brow=None, upper=2, lower=0, tooth=0.1, fang=1.3, jaw=(0.94, 0.15), cheek=False, lip="gd")
    eyes(d, k, 0.96, 1.35, 0.38, 12)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.28, 0.64), (-1, s * 0.22, 0.42), 1.35, 0.22, 2, 10, (0, 1, 0), role="gdd", tip_role="b")
        k.blade(f"oh{sd}", (-0.2, s * 0.44, 0.26), (-0.85, s * 0.8, 0.12), 0.34, (0.2, 0, 1), 0.1, "gd")
        # Absprung: Hinterbeine strecken sich nach hinten, Vorderpfoten greifen nach vorne
        bein(d, sd, s, (-1.35, 0.45, 1.75), (-1.15, 0.6, 1.0), (-1.95, 0.6, 0.55), (-2.0, 0.6, 0.12), 0.56, dark="am", toes=2)
        bein(d, sd, s, (0.45, 0.45, 2.05), (0.75, 0.62, 1.45), (1.6, 0.58, 1.3 + 0.16 * s), (1.75, 0.58, 1.33 + 0.16 * s), 0.48, ("FrontUpper", "FrontLower", "FrontFoot"), pre="v",
             dark="am", fd=(1, 0, 0.12), toes=2)
    zacken(d, [((0.95, 0, 2.98), 0.4, 0.46, 45, "Neck"), ((0.3, 0, 2.7), 0.5, 0.56, 14, "Body"), ((-0.55, 0, 2.35), 0.48, 0.56, 10, "Body"),
               ((-1.4, 0, 2.18), 0.46, 0.52, 8, "Body"), ((-2.4, 0, 2.05), 0.38, 0.42, -12, "Tail1")], "bd")
    bat_wing(d, (0.35, 0.4, 2.6), (-0.05, 1.2, 3.35), (-0.2, 1.95, 4.15), [(-2.0, 3.9, 5.2), (-2.35, 3.0, 3.75), (-2.05, 1.7, 2.85)],
             (-0.75, 0.32, 2.2), bone=0.17, th=0.08, sag=0.3, membrane="gl", bone_role="g", finger_role="gd", pre="f")
    T = schwanz(d, [(-1.7, 0, 1.72), (-2.5, 0, 1.9), (-3.3, 0, 2.35), (-3.9, 0, 2.4), (-4.3, 0, 2.95)], [0.58, 0.46, 0.35, 0.25],
                ["Tail1", "Tail1", "Tail2", "Tail3"])
    v = norm(vsub(T[-1], T[-2]))
    for i, (a, L, r) in enumerate(((0, 1.05, "am"), (34, 0.75, "bd"), (-34, 0.75, "bd"))):   # Glutquaste
        blade(d, f"qu{i}", vadd(T[-1], vmul(v, -0.08)), vadd(T[-1], vmul(rotate_about(v, (0, 1, 0), a), L)), 0.46, (0, 1, 0), 0.22 if i == 0 else 0.15, r, "Tail3")
    return finish(d, never=("f", "q", "t", "ne"))

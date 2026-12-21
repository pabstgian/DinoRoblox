"""Lambflare – Feuer-Insel, Rare, Grösse 3. Stolzer Widderdrache mit einem Kragen aus Rauchwolle.

Erkennungsmerkmal: dichter, geordneter Kragen aus hellen runden Wollflocken um Brust und Halsansatz, grosse eingerollte
Widderhörner, weite glutrote Flügel, Schwanz mit brennender Wollquaste. Gelenke: Neck, Neck2, Wing/WingTip, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.99, 0.58, 0.34),            # g   Apricot (Schuppen)
    light=(1.0, 0.96, 0.93),       # gl  helle Rauchwolle
    dark=(0.82, 0.22, 0.16),       # gd  Glutrot (Zacken, Flughaut)
    darker=(0.45, 0.14, 0.15),     # gdd
    belly=(1.0, 0.88, 0.62),       # b   Bauchplatten, Horn
    belly_dark=(0.97, 0.91, 0.89), # bd  Wolle, zweiter Ton
    mouth=(0.96, 0.48, 0.45),
    eye=(1.0, 0.78, 0.18),         # am  Glut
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


def wolle(d, name, c, x, r, n, breit, off, j, th=0.4, role="gl", tilt=16.0):
    """Ring aus gleichmässigen Flocken um die Achse x, wie Schindeln: die untere Kante steht leicht ab."""
    x = norm(x)
    y = (0, 1, 0)
    z = cross(x, y)
    for i in range(n):
        a = 2 * math.pi * (i + off) / n
        o = vadd(vmul(y, math.cos(a)), vmul(z, math.sin(a)))
        t = cross(o, x)
        o2, x2 = rotate_about(o, t, -tilt), rotate_about(x, t, -tilt)
        d.add(f"{name}{i}", "box", (breit, 2 * math.pi * r / n * 0.98, th), vadd(c, vmul(o, r)), cols(x2, cross(o2, x2), o2), role, j)


def build():
    d = Dino("Lambflare", PAL, "Ceratopsian", 0.54)
    d.joint("Body", "Root", (-0.3, 0, 1.9))
    torso(d, [(-1.5, 0, 1.85), (-0.55, 0, 1.85), (0.45, 0, 2.05), (1.05, 0, 2.55)], [(1.15, 1.15), (0.92, 0.95), (1.2, 1.3), (0.8, 0.84)], n=4)
    N = [(0.9, 0, 2.35), (1.35, 0, 2.95), (1.5, 0, 3.6), (1.8, 0, 4.0)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    hals(d, N, [(0.78, 0.8), (0.66, 0.68), (0.6, 0.62)], ["Neck", "Neck2", "Neck2"])
    # Wollkragen: vier versetzte Flockenringe wie Schindeln
    d.remove(lambda p: p.name in ("tb2", "tb3", "tk3", "nb0"))
    A, B = (0.42, 0, 2.12), (1.3, 0, 3.1)
    v = norm(vsub(B, A))
    d.beam("wk0", vlerp(A, B, -0.05), vlerp(A, B, 0.5), 1.5, 1.5, "bd")
    d.beam("wk1", vlerp(A, B, 0.45), vlerp(A, B, 0.86), 1.14, 1.14, "bd", "Neck")
    for i, (q, r, n, j) in enumerate(((-0.02, 0.82, 10, "Body"), (0.27, 0.79, 9, "Neck"), (0.56, 0.68, 8, "Neck"), (0.84, 0.52, 7, "Neck"))):
        wolle(d, f"wo{i}", vlerp(A, B, q), v, r, n, 0.46, 0.5 * (i % 2), j, role="gl" if i % 2 else "bd")
    k = dhead(d, (1.95, 0, 3.85), pitch(-6), 1.25, parent="Neck2", jaw_open=14, skull=(0.9, 0.92, 0.7), snout=(0.92, 0.54, 0.34),
              bridge=0.72, taper=0.72, nose="flat", brow=None, upper=2, lower=0, tooth=0.11, fang=1.2, jaw=(0.93, 0.16), cheek=False, lip="gd")
    eyes(d, k, 0.92, 1.25, 0.38, 10)
    for i, y in enumerate((-0.2, 0.2)):                                         # kleiner Wollschopf
        k.box(f"sc{i}", (0.34, 0.34, 0.2), (0.12, y, 0.8), "gl", r=yaw(45))
    for sd, s in SIDES:
        # Widderhorn: eine ganze Windung aussen am Kopf
        H = [(math.cos(math.radians(a)) * r - 0.3, s * (0.42 + 0.09 * i), 0.36 + math.sin(math.radians(a)) * r)
             for i, (a, r) in enumerate(((70, 0.5), (130, 0.58), (190, 0.54), (250, 0.46), (315, 0.36)))]
        for i in range(4):
            w = 0.38 - 0.055 * i
            d.beam(f"hho{sd}{i}", k.p(H[i]), k.p(H[i + 1]), w, w, "b" if i < 3 else "gdd", "Head", extend=0.16, up=(0, 1, 0))
        bein(d, sd, s, (-1.3, 0.55, 1.9), (-0.8, 0.75, 1.35), (-1.4, 0.78, 0.65), (-1.2, 0.8, 0.12), 0.68, toes=2)
        bein(d, sd, s, (0.6, 0.58, 1.85), (0.4, 0.75, 1.15), (0.75, 0.76, 0.28), (0.85, 0.76, 0.12), 0.58, ("FrontUpper", "FrontLower", "FrontFoot"), pre="v")
    bat_wing(d, (0.3, 0.5, 2.7), (-0.35, 1.4, 3.6), (-0.3, 2.3, 4.7), [(-1.4, 4.4, 5.9), (-2.5, 4.2, 4.2), (-2.5, 2.7, 2.6)],
             (-1.1, 0.45, 2.2), bone=0.2, th=0.08, sag=0.26, membrane="gd", bone_role="g", finger_role="gdd", pre="f")
    zacken(d, [((-0.4, 0, 2.35), 0.5, 0.56, 5, "Body"), ((-1.3, 0, 2.4), 0.5, 0.56, 0, "Body"), ((-2.2, 0, 2.0), 0.42, 0.48, 25, "Tail1")])
    T = schwanz(d, [(-1.85, 0, 1.8), (-2.7, 0, 1.4), (-3.7, 0, 1.4), (-4.4, 0, 2.1), (-4.5, 0, 2.9)], [0.72, 0.58, 0.46, 0.35, 0.26], ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3"])
    v = norm(vsub(T[-1], T[-2]))
    wolle(d, "wt", T[-1], v, 0.2, 5, 0.4, 0, "Tail3", 0.24, tilt=-14)
    for i, (a, L) in enumerate(((0, 1.25), (30, 0.85), (-30, 0.85))):
        blade(d, f"tf{i}", vadd(T[-1], vmul(v, 0.05)), vadd(T[-1], vmul(rotate_about(v, (0, 1, 0), a), L)), 0.46, (0, 1, 0), 0.2 if i == 0 else 0.13, "am" if i == 0 else "gd", "Tail3")
    return finish(d, never=("w", "hh", "hs", "ha", "f", "t", "ne"))

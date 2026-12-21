"""Sparkdrake – Feuer-Insel, Common, Grösse 2. Quirliger kleiner Zweibeiner mit Blitzen.

Erkennungsmerkmal: aufrecht auf zwei Beinen, gezackte Blitzhörner, Flügel mit leuchtendem Blitzrand, Blitz am Schwanzende.
Gelenke: Neck, ArmUpper/ArmLower, LegUpper/LegLower/Foot, Wing/WingTip, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.62, 0.31, 0.22),            # g   Schokobraun
    light=(1.0, 0.50, 0.08),      # gl  Orange (Flughaut)
    dark=(0.38, 0.16, 0.14),       # gd  Dunkelbraun
    darker=(0.20, 0.08, 0.09),     # gdd
    belly=(1.0, 0.86, 0.56),       # b   Bauch
    belly_dark=(0.93, 0.62, 0.28), # bd
    mouth=(0.95, 0.46, 0.40),
    eye=(1.0, 0.93, 0.25),         # am  Blitzgelb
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


def bolt(d, name, P, w, role, j, y=(0, 1, 0)):
    """Blitz: gezackte Kette, wird dünner, mit Spitze."""
    n = len(P) - 1
    for i in range(n):
        q = w * (1 - 0.25 * i)
        d.beam(f"{name}{i}", P[i], P[i + 1], q, q, role, j, up=y, extend=q * 0.6)
    v = norm(vsub(P[-1], P[-2]))
    d.spike(f"{name}s", w * 0.55, w * 1.7, P[-1], v, role, j)


def build():
    d = Dino("Sparkdrake", PAL, "Raptor", 0.55)
    d.joint("Body", "Root", (-0.4, 0, 1.6))
    torso(d, [(-0.65, 0, 1.3), (-0.3, 0, 1.95), (0.1, 0, 2.7), (0.15, 0, 3.3)], [(1.12, 1.12), (0.84, 0.88), (1.05, 1.06), (0.64, 0.68)], n=4, belly2="bd")
    N = [(0.12, 0, 3.1), (0.2, 0, 3.65), (0.55, 0, 4.1)]
    d.joint("Neck", "Body", N[0])
    hals(d, N, [(0.6, 0.62), (0.54, 0.56)], ["Neck", "Neck"])
    k = dhead(d, (0.7, 0, 3.95), pitch(-2), 1.3, parent="Neck", jaw_open=20, skull=(0.88, 0.98, 0.72), snout=(0.86, 0.5, 0.3),
              bridge=0.6, taper=0.68, nose="flat", brow=None, upper=2, lower=0, tooth=0.11, fang=1.2, jaw=(0.93, 0.15), cheek=False, lip="gd")
    eyes(d, k, 0.98, 1.4, 0.4, 10)
    for sd, s in SIDES:
        bolt(d, f"bh{sd}", [k.p(q) for q in ((-0.1, s * 0.3, 0.64), (-0.38, s * 0.66, 1.02), (-0.42, s * 0.36, 1.24), (-0.8, s * 0.74, 1.62))], 0.3, "am", "Head")
        A, E, H = mirror((0.3, 0.52, 2.75), s), mirror((0.55, 0.85, 2.2), s), mirror((1.05, 0.5, 2.35), s)
        d.joint(f"ArmUpper{sd}", "Body", A), d.joint(f"ArmLower{sd}", f"ArmUpper{sd}", E)
        d.beam(f"au{sd}", A, E, 0.36, 0.42, "g", f"ArmUpper{sd}", extend=0.24)
        d.beam(f"al{sd}", E, H, 0.27, 0.29, "gd", f"ArmLower{sd}", extend=0.12)
        for i in (-1, 1):
            d.spike(f"ak{sd}{i + 1}", 0.14, 0.28, vadd(H, (0.03, 0, i * 0.08)), (1, -0.2 * s, 0.25 * i), "w", f"ArmLower{sd}")
        bein(d, sd, s, (-0.55, 0.55, 1.4), (0.1, 0.8, 1.05), (-0.45, 0.84, 0.5), (-0.2, 0.86, 0.12), 0.7)
    zacken(d, [((-0.12, 0, 3.65), 0.44, 0.52, 80, "Neck"), ((-0.42, 0, 2.95), 0.5, 0.58, 72, "Body"), ((-0.78, 0, 2.2), 0.5, 0.58, 62, "Body")], "gl")
    S, E, W = (-0.2, 0.42, 3.0), (-0.75, 1.2, 3.7), (-0.65, 2.0, 4.6)
    tips, Ro, sag = [(-1.6, 3.9, 5.3), (-2.3, 3.35, 3.5), (-2.0, 2.1, 2.3)], (-0.85, 0.42, 1.95), 0.34
    bat_wing(d, S, E, W, tips, Ro, bone=0.18, th=0.08, sag=sag, inner_sag=0.3, membrane="gl", bone_role="g", finger_role="gd", pre="f")
    for sd, s in SIDES:                                                        # leuchtender Blitzrand
        for i in range(2):
            a, b = tips[i], tips[i + 1]
            m = vlerp(vlerp(a, b, 0.5), W, sag)
            for n, (p, q) in enumerate(((a, m), (m, b))):
                d.beam(f"fb{sd}{i}{n}", mirror(p, s), mirror(q, s), 0.13, 0.13, "am", f"WingTip{sd}", extend=0.1)
    T = schwanz(d, [(-0.95, 0, 1.05), (-1.7, 0, 0.55), (-2.6, 0, 0.5), (-3.3, 0, 1.05)], [0.78, 0.6, 0.44, 0.3], ["Tail1", "Tail1", "Tail2", "Tail3"])
    e = T[-1]
    bolt(d, "tb", [e, vadd(e, (-0.55, 0, 0.5)), vadd(e, (-0.12, 0, 0.72)), vadd(e, (-0.6, 0, 1.3))], 0.32, "am", "Tail3")
    return finish(d, never=("hbh", "bh", "tb", "f", "t", "ne"))

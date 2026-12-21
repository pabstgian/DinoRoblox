"""Flarelet – Feuer-Insel, Common, Grösse 2. Winziger Flugdrache mit Leuchtbauch, schwebt aufrecht in der Luft.

Erkennungsmerkmal: fliegt mit weit gespannten Flügeln, runder Körper mit leuchtendem Bauchstreifen, langer dünner Schwanz mit
Glutspitze. Gelenke: Tail1..3, Wing/WingTip, Arm, LegUpper/LegLower/Foot (baumeln).
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.50, 0.45),            # g   Korallenrot
    light=(1.0, 0.46, 0.52),       # gl  Flughaut, Rosenrot
    dark=(0.70, 0.17, 0.30),       # gd  Himbeerrot
    darker=(0.38, 0.10, 0.20),     # gdd
    belly=(1.0, 0.84, 0.50),       # b
    belly_dark=(1.0, 0.58, 0.12),  # bd  Orange
    mouth=(1.0, 0.55, 0.52), mouth_dark=(0.55, 0.10, 0.18),
    eye=(1.0, 0.86, 0.16),         # am  Leuchtgelb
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
    d = Dino("Flarelet", PAL, "Pterosaur", 0.54)
    B = [(-0.85, 0, 2.0), (-0.35, 0, 2.4), (0.2, 0, 3.0), (0.4, 0, 3.6)]
    d.joint("Body", "Root", (-0.1, 0, 2.7))
    P = torso(d, B, [(0.85, 0.85), (1.2, 1.25), (1.2, 1.25), (0.72, 0.74)], n=4, belly=None)
    for i, (a, b, o, w) in enumerate((((-0.62, 0, 1.98), (-0.02, 0, 2.02), 0, 0.7), ((0.06, 0, 2.05), (0.62, 0, 2.52), 0, 0.94), ((0.67, 0, 2.6), (0.86, 0, 3.2), 0, 0.8))):
        d.beam(f"lb{i}", a, b, w, 0.34, "am")                                   # leuchtender Bauchstreifen
        if i:
            d.beam(f"lo{i}", vlerp(a, b, -0.09), vlerp(a, b, 0.02), w * 0.9, 0.36, "bd")
    N = [(0.38, 0, 3.4), (0.45, 0, 3.85), (0.72, 0, 4.2)]
    d.joint("Neck", "Body", N[0])
    hals(d, N, [(0.62, 0.66), (0.56, 0.58)], ["Neck", "Neck"])
    k = dhead(d, (0.85, 0, 4.05), pitch(-6), 1.2, parent="Neck", jaw_open=20, skull=(0.95, 1.08, 0.86), snout=(0.6, 0.6, 0.34),
              bridge=0.85, taper=0.7, nose="flat", brow=None, upper=2, lower=0, tooth=0.1, fang=1.1, jaw=(0.93, 0.15), cheek=False, lip="gd")
    eyes(d, k, 1.08, 1.55, 0.44, -4)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.1, s * 0.3, 0.82), (-0.35, s * 0.35, 1), 0.85, 0.24, 2, 22, (0, 1, 0), role="gdd", tip_role="b")
        k.blade(f"oh{sd}", (-0.2, s * 0.48, 0.4), (-0.7, s * 1.1, 0.72), 0.44, (0.5, -0.3 * s, 0.9), 0.12, "gd")
        A, E, H = mirror((0.45, 0.55, 3.0), s), mirror((0.75, 0.85, 2.6), s), mirror((1.2, 0.72, 2.6), s)
        d.joint(f"ArmUpper{sd}", "Body", A), d.joint(f"ArmLower{sd}", f"ArmUpper{sd}", E)
        d.beam(f"au{sd}", A, E, 0.36, 0.38, "g", f"ArmUpper{sd}", extend=0.24)
        d.beam(f"al{sd}", E, H, 0.27, 0.27, "gd", f"ArmLower{sd}", extend=0.12)
        for i in (-1, 1):
            d.spike(f"ak{sd}{i + 1}", 0.13, 0.26, vadd(H, (0.03, i * 0.09, 0)), (1, i * 0.2, -0.35), "w", f"ArmLower{sd}")
        bein(d, sd, s, (-0.6, 0.45, 2.1), (-0.15, 0.68, 1.6), (-0.75, 0.7, 1.1), (-0.85, 0.7, 0.85), 0.52, fd=(0.55, 0.1, -1))   # baumeln im Flug
    bat_wing(d, (-0.05, 0.5, 3.3), (-0.5, 1.4, 3.95), (-0.25, 2.35, 4.65), [(-0.9, 4.6, 5.0), (-1.75, 4.1, 3.35), (-1.8, 2.7, 2.35)],
             (-0.8, 0.45, 2.3), bone=0.18, th=0.08, sag=0.28, membrane="gl", bone_role="g", finger_role="gd", pre="f")
    zacken(d, [((-0.3, 0, 3.5), 0.42, 0.5, 50, "Body"), ((-0.82, 0, 2.92), 0.46, 0.54, 45, "Body"), ((-1.2, 0, 2.38), 0.4, 0.46, 40, "Body")])
    T = schwanz(d, [(-0.8, 0, 2.02), (-1.7, 0, 1.25), (-2.7, 0.1, 1.05), (-3.6, 0.05, 1.5), (-4.0, 0, 2.4)], [0.52, 0.44, 0.36, 0.29, 0.22, 0.17],
                ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail3"])
    v = norm(vsub(T[-1], T[-2]))
    e = vadd(T[-1], vmul(v, 0.28))
    gem(d, "gs", e, v, (0, 1, 0), 0.85, 0.24, "am", "Tail3")
    gem(d, "gt", vadd(e, vmul(v, -0.06)), v, (0, 1, 0), 1.08, 0.12, "bd", "Tail3")
    blade(d, "gu", vadd(e, vmul(v, 0.1)), vadd(e, vmul(v, 0.95)), 0.42, (0, 1, 0), 0.16, "am", "Tail3")
    return finish(d, never=("f", "g", "l", "t", "ne"))

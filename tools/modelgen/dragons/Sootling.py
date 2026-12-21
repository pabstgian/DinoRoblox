"""Sootling – Feuer-Insel, Common, Grösse 2. Stämmiger kleiner Russ-Wyvern auf zwei Beinen.

Erkennungsmerkmal: dunkle Russplatten wie Dachziegel vom Nacken bis zum Schwanz, dazwischen glühende Fugen; breit gespannte
Flügel und glühende Schwanzspitze. Gelenke: Neck, Wing/WingTip, LegUpper/LegLower/Foot, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.84, 0.36, 0.24),            # g   Haut Terrakotta
    light=(1.0, 0.50, 0.18),      # gl  Flughaut
    dark=(0.34, 0.32, 0.40),       # gd  Russplatte
    darker=(0.20, 0.18, 0.24),     # gdd Russ dunkel
    belly=(1.0, 0.84, 0.64),       # b
    belly_dark=(0.56, 0.54, 0.63), # bd  Russplatte hell
    mouth=(0.96, 0.52, 0.46),
    eye=(1.0, 0.72, 0.12),         # am  Glut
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
    d = Dino("Sootling", PAL, "Avian", 0.58)
    B = [(-1.0, 0, 1.5), (-0.25, 0, 1.75), (0.5, 0, 2.2), (0.8, 0, 2.75)]
    d.joint("Body", "Root", (-0.2, 0, 1.75))
    P = torso(d, B, [(0.92, 0.95), (0.86, 0.9), (1.02, 1.1), (0.62, 0.66)], n=4, role="am", keel=0.24)      # Glut unter dem Panzer
    d.remove(lambda p: p.name.startswith("tk"))
    for p in d.parts:                                                          # am Hals keine Glut, sonst wirkt es wie eine Weste
        if p.name == "tr3":
            p.role = "gdd"
    N = [(0.7, 0, 2.55), (1.0, 0, 3.1), (1.4, 0, 3.45)]
    d.joint("Neck", "Body", N[0])
    hals(d, N, [(0.74, 0.76), (0.66, 0.68)], ["Neck", "Neck"])
    T = schwanz(d, [(-1.2, 0, 1.42), (-2.1, 0, 0.95), (-3.0, 0, 1.05), (-3.7, 0, 1.75)], [0.72, 0.55, 0.44, 0.3], ["Tail1", "Tail1", "Tail2", "Tail3"])
    d.remove(lambda p: p.name == "ta0"), d.beam("tg", T[0], T[1], 0.66, 0.64, "am", "Tail1", extend=0.2)
    # Russplatten: überlappende dunkle Schalen, in den Fugen leuchtet die Glut
    for i, (a, b, w, h, j) in enumerate(((T[2], T[1], 0.66, 0.62, "Tail1"), (T[1], T[0], 0.86, 0.82, "Tail1"), (P[0], P[1], 1.1, 1.02, "Body"),
                                         (P[1], P[2], 1.12, 1.06, "Body"), (P[2], P[3], 1.24, 1.2, "Body"), (P[3], P[4], 1.04, 1.02, "Body"))):
        x = norm(vsub(b, a))
        z = cross(x, (0, 1, 0))
        u, v, r = vlerp(a, b, 0.07 if i else -0.1), vlerp(a, b, 0.98 if i == 4 else 0.94), "bd" if i % 2 else "gd"
        d.beam(f"ru{i}", vadd(u, vmul(z, 0.06)), vadd(v, vmul(z, 0.06)), w, h, r, j)
        if i > 1:
            d.beam(f"rv{i}", vadd(u, vmul(z, 0.2)), vadd(v, vmul(z, 0.2)), w * 0.66, h * 0.96, r, j)
        t = vadd(vlerp(a, b, 0.5), vmul(z, h * (0.68 if i > 1 else 0.5)))
        zacke = pitch(math.degrees(math.atan2(x[2], x[0])) + 18)
        d.add(f"rz{i}", "wedge", (0.46, 0.2, 0.42), vadd(t, mvec(zacke, (0, 0, 0.14))), zacke, "gdd", j)
    k = dhead(d, (1.5, 0, 3.25), pitch(-3), 1.3, parent="Neck", jaw_open=14, skull=(0.9, 1.08, 0.74), snout=(0.74, 0.7, 0.36),
              bridge=0.7, taper=0.76, nose="flat", brow=None, upper=2, lower=0, tooth=0.11, fang=1.2, jaw=(0.93, 0.18), cheek=False, lip="gd")
    eyes(d, k, 1.08, 1.4, 0.4, 14, "gdd")
    for sd, s in SIDES:                                                        # Hörner: nach hinten, Spitze nach vorne unten gebogen
        k.horn(f"ho{sd}", (-0.15, s * 0.42, 0.6), (-0.8, s * 0.75, 0.35), 1.15, 0.28, 3, 34, (0, -1, 0), role="gdd", tip_role="bd")
        bein(d, sd, s, (-0.55, 0.55, 1.5), (0.0, 0.8, 1.05), (-0.5, 0.84, 0.5), (-0.3, 0.86, 0.12), 0.68, dark="gdd")
    bat_wing(d, (0.15, 0.55, 2.55), (-0.35, 1.5, 3.15), (-0.05, 2.5, 3.6), [(-0.75, 4.5, 3.55), (-1.6, 4.0, 2.2), (-1.85, 2.6, 1.55)],
             (-0.9, 0.5, 1.75), bone=0.2, th=0.09, sag=0.26, membrane="gl", bone_role="gd", finger_role="gdd", pre="f")
    v = norm(vsub(T[-1], T[-2]))
    for i, (a, L) in enumerate(((0, 1.0), (55, 0.6), (-55, 0.6))):             # glühende Speerspitze
        blade(d, f"gs{i}", vadd(T[-1], vmul(v, 0.02)), vadd(T[-1], vmul(rotate_about(v, (0, 1, 0), a), L)), 0.5, (0, 1, 0), 0.24 if i == 0 else 0.16, "am" if i == 0 else "gdd", "Tail3")
    return finish(d, never=("f", "g", "r", "t", "am", "ne"))

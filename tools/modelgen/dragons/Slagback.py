"""Slagback – Feuer-Insel, Common, Grösse 3. Breiter, schwerer Schlackedrache, tief und breitbeinig.

Erkennungsmerkmal: Rücken aus dunklen Schlackeplatten, in den Rissen dazwischen glüht Lava; breite, flach ausgespannte
Gleitflügel, erhobener Kopf mit Seitenhörnern, geschwungener Schwanz mit Schlackekeil.
"""
from dragons._bausteine import *

PAL = palette(
    (0.68, 0.66, 0.70),            # g   Aschgrau
    light=(0.88, 0.86, 0.88),      # gl  helle Asche
    dark=(0.38, 0.36, 0.42),       # gd  Schlacke
    darker=(0.23, 0.21, 0.27),     # gdd
    belly=(0.98, 0.82, 0.62),      # b
    belly_dark=(1.0, 0.45, 0.10),  # bd  Glut-Orange (Flughaut)
    mouth=(0.93, 0.42, 0.36),
    eye=(1.0, 0.78, 0.16),         # am  Lava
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
    d = Dino("Slagback", PAL, "Sprawler", 0.66)
    d.joint("Body", "Root", (-0.4, 0, 1.4))
    P = torso(d, [(-1.6, 0, 1.2), (-0.6, 0, 1.3), (0.55, 0, 1.65), (1.2, 0, 2.05)], [(1.4, 0.98), (1.25, 0.9), (1.65, 1.22), (1.0, 0.92)], n=4)
    d.remove(lambda p: p.name.startswith("tk"))
    N = [(1.05, 0, 1.85), (1.6, 0, 2.4), (2.05, 0, 2.95)]
    d.joint("Neck", "Body", N[0])
    hals(d, N, [(0.94, 0.86), (0.8, 0.72)], ["Neck", "Neck"])
    k = dhead(d, (2.2, 0, 2.75), pitch(-4), 1.35, parent="Neck", jaw_open=13, skull=(0.9, 1.1, 0.64), snout=(0.86, 0.84, 0.36),
              bridge=0.6, taper=0.72, nose="flat", brow=None, upper=2, lower=0, tooth=0.13, fang=1.3, jaw=(0.94, 0.2), cheek=False)
    eyes(d, k, 1.1, 1.2, 0.36, 18, "gdd")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.44, 0.5), (-0.35, s * 1, 0.25), 1.0, 0.27, 2, 40 * s, (0, 0, 1), "gdd", "gl")
        k.fang(f"uz{sd}", k.a["xe"] - 0.3, s * 0.35, 0.0, 0.3, 0.16, down=False, jaw=True, lod=LOD_CORE)      # Hauer von unten
        bein(d, sd, s, (-1.35, 0.7, 1.25), (-0.85, 1.25, 1.15), (-1.45, 1.4, 0.5), (-1.25, 1.42, 0.12), 0.72, toes=2)
        bein(d, sd, s, (0.6, 0.8, 1.6), (0.35, 1.4, 1.2), (0.85, 1.45, 0.3), (1.0, 1.45, 0.12), 0.7, ("FrontUpper", "FrontLower", "FrontFoot"), pre="v")
    bat_wing(d, (0.45, 0.72, 2.15), (0.05, 1.8, 3.1), (0.35, 2.9, 3.75), [(-0.1, 5.2, 4.3), (-1.3, 4.9, 3.0), (-1.7, 3.5, 1.95)],
             (-0.7, 0.66, 1.6), bone=0.24, th=0.1, sag=0.24, inner_sag=0.22, membrane="bd", bone_role="g", finger_role="gd", pre="f")
    T = schwanz(d, [(-2.0, 0, 1.12), (-2.9, 0.1, 0.72), (-3.9, 0.35, 0.65), (-4.7, 0.25, 1.25)], [0.94, 0.72, 0.52, 0.36], ["Tail1", "Tail1", "Tail2", "Tail3"])
    # Schlackeplatten von der Schulter bis zum Schwanz: Lavaschicht, darauf versetzte dunkle Platten, die Risse leuchten
    Q = ((T[2], T[1], 0.72, 0.32, "Tail1"), (T[1], T[0], 0.94, 0.42, "Tail1"), (P[0], P[1], 1.36, 0.5, "Body"), (P[1], P[2], 1.36, 0.52, "Body"),
         (P[2], P[3], 1.6, 0.64, "Body"), (P[3], P[4], 1.24, 0.58, "Body"), (N[0], N[1], 0.9, 0.42, "Neck"))
    for i, (a, b, w, h, j) in enumerate(Q):
        z = cross(norm(vsub(b, a)), (0, 1, 0))
        z = norm((z[0], 0, z[2]))
        d.beam(f"gu{i}", vadd(a, vmul(z, h)), vadd(b, vmul(z, h)), w * 1.04, 0.18, "am", j, up=z, extend=0.05)
        for sd, s in SIDES:
            q = 0.5 + 0.1 * s * (1 if i % 2 else -1)                           # versetzte Fuge
            u, v = (vadd(vlerp(a, b, q + e), vadd(vmul(z, h + 0.11), (0, s * w * 0.33, -0.05))) for e in (-0.38, 0.38))
            d.beam(f"pl{i}{sd}", u, v, w * 0.56, 0.26, "gd" if (i + (s > 0)) % 2 else "gdd", j, up=vadd(z, (0, s * 0.42, 0)))
        if 0 < i < 6:                                                          # niedriger Kamm in einer Linie
            zacke = pitch(math.degrees(math.atan2(b[2] - a[2], b[0] - a[0])) + 18)
            d.add(f"zk{i}", "wedge", (0.66, 0.24, 0.6), vadd(vadd(vlerp(a, b, 0.5), vmul(z, h + 0.1)), mvec(zacke, (0, 0, 0.24))), zacke, "gdd", j)
    v = norm(vsub(T[-1], T[-2]))
    for i, (a, L, r) in enumerate(((0, 1.05, "gdd"), (42, 0.75, "gd"), (-42, 0.75, "gd"))):    # Schlackekeil
        blade(d, f"ke{i}", vadd(T[-1], vmul(v, -0.05)), vadd(T[-1], vmul(rotate_about(v, (0, 1, 0), a), L)), 0.56, (0, 1, 0), 0.3 - 0.06 * (i > 0), r, "Tail3")
    d.beam("kg", vadd(T[-1], vmul(v, -0.16)), vadd(T[-1], vmul(v, 0.04)), 0.48, 0.46, "am", "Tail3")
    return finish(d, never=("f", "t", "ne", "p", "gu"))

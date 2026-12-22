"""Maskerion – Hybrid Templargon + Maskrit (Tempel), Legendary, Grösse 7. Sphinx-Drache: liegt mit gestreckten Vorderbeinen, Brust hoch.

Erkennungsmerkmal: goldene Stirnmaske und links und rechts ein Kopftuch aus Gold- und Lapisstreifen. Lange Federflügel, eng nach hinten
gelegt mit hohen Spitzen, Goldschienen an den Vorderbeinen, der Schwanz trägt einen goldenen Sonnenspiegel.
Gelenke: Neck, Neck2, Mask (an Head), Wing/WingTip, Leg*/Front*, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.16, 0.36, 0.86),            # g   Lapisblau
    light=(1.0, 0.76, 0.22),       # gl  Gold
    dark=(0.10, 0.22, 0.60),       # gd  tiefes Lapis
    darker=(0.07, 0.12, 0.34),     # gdd
    belly=(1.0, 0.93, 0.76),       # b   Kalkstein-Creme
    belly_dark=(0.14, 0.74, 0.72), # bd  Türkis (Federn, Maske)
    mouth=(0.95, 0.42, 0.42),
    teeth=(1.0, 0.96, 0.86),
    eye=(1.0, 0.90, 0.42),         # am  Sonnenlicht
)


def scheibe(d, name, c, n, r, th, role, j, mat=None):
    """Achteck-Scheibe aus 4 Streifen. Rückgabe: Achsen der Scheibe."""
    n = norm(n)
    u = norm(vsub((0, 0, 1), vmul(n, n[2])))
    v = cross(n, u)
    for i in range(4):
        a = math.radians(45 * i)
        w = vadd(vmul(u, math.cos(a) * r), vmul(v, math.sin(a) * r))
        plate(d, f"{name}{i}", vsub(c, w), vadd(c, w), 2 * r * math.tan(math.pi / 8), th, n, role, j, mat=mat)
    return u, v


def build():
    d = Dino("Maskerion", PAL, "Sauropod", 1.0)
    d.joint("Body", "Root", (-0.5, 0, 1.5))
    torso(d, [(-2.3, 0, 1.0), (-1.1, 0, 1.2), (0.35, 0, 1.95), (0.85, 0, 2.95)], [(1.5, 1.3), (1.25, 1.1), (1.75, 1.7), (1.05, 1.1)], n=5,
          belly="b", belly2="gl", keel=0.2)
    for i, (x, z) in enumerate(((-0.75, 2.05), (-1.6, 1.75))):                       # Rückenzacken
        blade(d, f"rz{i}", (x + 0.2, 0, z - 0.2), (x - 0.5, 0, z + 0.5), 0.6, (0, 1, 0), 0.18, "gl")
    # Hals: aufrecht, leichter S-Schwung
    N = smooth([(0.75, 0, 2.75), (1.15, 0, 3.6), (1.05, 0, 4.5), (1.45, 0, 5.2)], 4)
    J = ["Neck", "Neck", "Neck2", "Neck2"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    for i in range(4):
        a, b, w = N[i], N[i + 1], (1.0, 0.86, 0.76, 0.72)[i]
        f = norm(cross((0, 1, 0), vsub(b, a)))
        d.beam(f"ne{i}", a, b, w * 0.94, w, "g", J[i], up=f, extend=0.28 * w)
        o = vmul(f, w * 0.5)
        d.beam(f"nb{i}", vadd(a, o), vadd(b, o), w * 0.64, 0.16, "b" if i % 2 else "gl", J[i], up=f)
    k = dhead(d, (1.6, 0, 4.95), pitch(-5), 1.36, parent="Neck2", jaw_open=11, skull=(0.95, 0.86, 0.66), snout=(1.02, 0.54, 0.33), bridge=0.6,
              taper=0.76, nose="bump", brow=16, eye=1.2, upper=3, lower=2, tooth=0.13, fang=1.3, cheek=False, top="gl", lip="gl", under="b",
              jaw=(0.95, 0.18))
    # goldene Stirnmaske
    d.joint("Mask", "Head", k.p((0.2, 0, 0.7)))
    n0 = len(d.parts)
    k.box("ma", (0.6, 0.8, 0.14), (0.24, 0, 0.74), "gl", r=pitch(6))
    k.box("mb", (0.72, 0.42, 0.1), (0.86, 0, 0.53), "gl", r=pitch(-25))
    k.box("mc", (0.95, 0.13, 0.1), (0.66, 0, 0.66), "bd", r=pitch(-21))
    k.box("mg", (0.24, 0.24, 0.12), (0.4, 0, 0.84), "am", r=mmul(pitch(-4), yaw(45)))
    k.blade("mk", (0.2, 0, 0.78), (-0.45, 0, 1.4), 0.6, (0, 1, 0), 0.16, "bd")
    for sd, s in SIDES:
        k.blade(f"mw{sd}", (0.44, s * 0.4, 0.62), (0.0, s * 0.62, 1.02), 0.3, (0.6, s * 0.7, 0.3), 0.12, "gl")
    for p in d.parts[n0:]:
        p.joint = "Mask"
    # Kopftuch: Streifen, die vom Hinterkopf schräg nach aussen und unten fallen
    k.box("kt", (0.42, 0.98, 0.16), (-0.24, 0, 0.72), "gl")
    for sd, s in SIDES:
        for i, w in enumerate((0.72, 0.92, 1.08, 1.16, 1.1, 0.95)):
            z = 0.58 - 0.27 * i
            a, b = k.p((-0.26, s * 0.36, z)), k.p((-0.72, s * w, z - 0.16))
            plate(d, f"ks{sd}{i}", a, b, 0.27 * 1.36, 0.2 if i % 2 == 0 else 0.15, k.dir((0.8, 0.5 * s, 0.0)), "gl" if i % 2 == 0 else "gd", "Head")
        k.horn(f"ho{sd}", (-0.2, s * 0.24, 0.72), (-0.9, s * 0.35, 0.4), 1.25, 0.2, 2, 18, (0, -1, 0), "b", "gl", 0.55)
    for sd, s in SIDES:
        # Vorderbeine: nach vorne auf den Boden gestreckt
        H, E, F = (0.45, 0.8 * s, 2.0), (0.35, 1.05 * s, 0.5), (2.35, 1.0 * s, 0.3)
        ju, jl, jf = f"FrontUpper{sd}", f"FrontLower{sd}", f"FrontFoot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, E), d.joint(jf, jl, F)
        d.beam(f"vo{sd}", vadd(H, (0.05, 0, 0.35)), vadd(vlerp(H, E, 0.55), (0, 0, 0)), 0.66, 1.0, "g", ju, up=(1, 0, 0), extend=0.1)
        d.beam(f"vp{sd}", vlerp(H, E, 0.3), vadd(E, (-0.12, 0, 0)), 0.58, 0.66, "g", ju, up=(1, 0, 0), extend=0.3)
        gem(d, f"vg{sd}", vadd(H, (0.0, 0.36 * s, 0.05)), (0, 0, 1), norm((0, s, 0.12)), 0.8, 0.16, "gl", ju)
        d.beam(f"vu{sd}", vadd(E, (-0.3, 0, 0)), F, 0.6, 0.62, "g", jl)
        for i, (t, r, q) in enumerate(((0.38, "gl", 0.74), (0.6, "bd", 0.7), (0.8, "gl", 0.7))):         # Armreifen
            d.box(f"vr{sd}{i}", (0.36 if i != 1 else 0.24, q, q), vadd(vlerp(E, F, t), (0, 0, 0.02)), r, jl, rot=pitch(-6))
        d.box(f"vf{sd}", (0.8, 0.72, 0.42), vadd(F, (0.38, 0, -0.08)), "g", jf)
        for i in range(3):
            d.box(f"vt{sd}{i}", (0.34, 0.2, 0.3), vadd(F, (0.88, (i - 1) * 0.24, -0.13)), "gd", jf)
            d.spike(f"vc{sd}{i}", 0.18, 0.4, vadd(F, (1.02, (i - 1) * 0.24, -0.14)), (1, 0, -0.15), "w", jf)
        # Hinterbeine: untergeschlagen
        H, K, F = (-2.0, 0.75 * s, 1.0), (-1.1, 1.1 * s, 0.95), (-1.5, 1.2 * s, 0.2)
        ju, jl, jf = f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
        d.box(f"ke{sd}", (1.55, 0.7, 1.2), (-1.8, 0.9 * s, 0.85), "g", ju, rot=pitch(16))
        d.box(f"kf{sd}", (1.15, 0.8, 1.0), (-1.78, 0.9 * s, 0.86), "g", ju, rot=pitch(16 + 45))
        gem(d, f"kg{sd}", (-1.76, 1.32 * s, 0.95), (1, 0, 0.3), (0, s, 0), 0.8, 0.14, "gl", ju)
        d.beam(f"us{sd}", K, F, 0.5, 0.5, "g", jl, up=(1, 0, 0), extend=0.15)
        d.box(f"fu{sd}", (1.1, 0.64, 0.34), vadd(F, (0.45, 0, -0.02)), "gd", jf)
        for i in range(3):
            d.spike(f"fc{sd}{i}", 0.19, 0.42, vadd(F, (0.95, (i - 1) * 0.2, -0.06)), (1, 0, -0.12), "w", jf)
    # Federflügel: eng nach hinten gelegt, Spitzen hoch
    S, W = (0.25, 0.75, 2.75), (0.35, 1.45, 4.0)
    u = norm((-0.3, 0.5, 0.8))
    v = (-0.92, 0.22, -0.2)
    v = norm(vsub(v, vmul(u, dot(u, v))))
    n = cross(u, v)

    def vec(a):
        a = math.radians(a)
        return vadd(vmul(u, math.cos(a)), vmul(v, math.sin(a)))
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", mirror(S, s)), d.joint(jt, jw, mirror(W, s))
        d.beam(f"wa{sd}", mirror(vsub(S, (0.1, 0, 0.25)), s), mirror(W, s), 0.5, 0.56, "g", jw, extend=0.2)
        d.beam(f"wb{sd}", mirror(vlerp(S, W, 0.55), s), mirror(vlerp(S, W, 0.8), s), 0.6, 0.66, "gl", jw)
        gem(d, f"wk{sd}", mirror(W, s), (0, 0, 1), mirror(n, s), 0.95, 0.62, "gl", jt)
        for i, (a, L) in enumerate(((22, 4.7), (38, 4.8), (54, 4.7), (70, 4.4), (86, 3.9), (103, 3.2))):       # Schwungfedern
            p = vadd(vadd(W, vmul(vsub(S, W), 0.09 * i)), vmul(n, 0.07 * (i % 2)))
            feather(d, f"wf{sd}{i}", mirror(p, s), mirror(vec(a), s), mirror(n, s), L, 1.12, 0.1, "g" if i % 2 == 0 else "bd", "gl", jt, body=0.72)
        for i, (a, L) in enumerate(((30, 2.3), (56, 2.3), (82, 2.1), (108, 1.8))):                             # Deckfedern
            p = vadd(vadd(W, vmul(vsub(S, W), 0.12 * i)), vmul(n, 0.05 * (i % 2)))
            e = vadd(p, vmul(vec(a), L))
            r = "gl" if i % 2 else "gd"
            plate(d, f"wd{sd}{i}", mirror(p, s), mirror(vlerp(p, e, 0.62), s), 0.98, 0.3, mirror(n, s), r, jt)
            blade(d, f"we{sd}{i}", mirror(vlerp(p, e, 0.61), s), mirror(e, s), 0.98, mirror(n, s), 0.3, r, jt)
    # Schwanz: liegt nach hinten, hebt sich zur Seite und trägt den Sonnenspiegel
    T = smooth([(-2.6, 0, 0.9), (-3.7, 0, 0.5), (-4.7, -0.5, 0.7), (-5.1, -0.9, 1.7), (-4.9, -1.1, 2.7)], 5)
    J = [f"Tail{i}" for i in (1, 2, 3, 3, 4)]
    for i, t in enumerate((0, 1, 2, 4)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    tube(d, "ta", T, [(0.95, 0.9), (0.76, 0.7), (0.58, 0.54), (0.44, 0.42), (0.34, 0.34)], "g", J, up=(0.3, 0, 1))
    for i, w in ((1, 0.86), (3, 0.54)):
        d.beam(f"tr{i}", vlerp(T[i], T[i + 1], 0.35), vlerp(T[i], T[i + 1], 0.65), w, w * 0.94, "gl", J[i], up=(0.3, 0, 1))
    c, nr = vadd(T[5], (0.05, 0, 0.75)), norm((0.7, -0.7, 0.1))
    e1, e2 = scheibe(d, "sp", c, nr, 0.85, 0.2, "gl", "Tail4")
    scheibe(d, "sq", c, nr, 0.56, 0.3, "am", "Tail4")
    for i in range(8):
        a = math.radians(45 * i + 22.5)
        o = vadd(vmul(e1, math.cos(a)), vmul(e2, math.sin(a)))
        blade(d, f"sr{i}", vadd(c, vmul(o, 0.75)), vadd(c, vmul(o, 1.3)), 0.4, nr, 0.14, "gl" if i % 2 else "bd", "Tail4")
    return finish(d, never=("ks", "kt", "hm", "wf", "wd", "sp", "ne", "ta", "vu", "vf"))

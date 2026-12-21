"""Lavafang – Hybrid Eis + Feuer, Legendary, Grösse 7. Vorne Basalt und Lava, hinten Gletschereis.

Erkennungsmerkmal: drei hoch getragene Schwänze (Mitte Lava, aussen Eis). Wolfs-Hauch: hohe Läufe, erhobener Kopf, Magma-Mähne aus
wenigen geordneten Klingen. Gelenke: Neck, Neck2, Wing/WingTip L/R, Tail1..3 (Mitte), TailB1/2 (links), TailC1/2 (rechts).
"""
from dragons._bausteine import *

PAL = palette(
    (0.29, 0.25, 0.31),            # g   Basalt
    light=(0.50, 0.84, 1.0),       # gl  Gletschereis
    dark=(1.0, 0.36, 0.10),        # gd  Lavarot
    darker=(0.15, 0.12, 0.17),     # gdd Kohle
    belly=(0.92, 0.98, 1.0),       # b   Reifweiss
    belly_dark=(1.0, 0.66, 0.14),  # bd  Lavagelb
    mouth=(0.95, 0.36, 0.30),
    eye=(0.36, 0.95, 1.0),         # am  Eisblick
)


def lauf(d, sd, s, names, P, w, pre, main, dark, nail):
    """Schlanker Lauf: Schenkel, Unterschenkel, Mittelfuss, Pfote mit 3 Krallen (P = Hüfte, Knie, Ferse, Fuss)."""
    H, K, A, F = (mirror(p, s) for p in P)
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    fw = (1, 0, 0)
    d.beam(f"{pre}t{sd}", vadd(H, (0, 0, w * 0.25)), vlerp(H, K, 0.75), w, w * 1.5, main, ju, up=fw, extend=w * 0.15)
    d.beam(f"{pre}u{sd}", vlerp(H, K, 0.4), K, w * 0.8, w * 1.0, main, ju, up=fw, extend=w * 0.25)
    d.beam(f"{pre}s{sd}", K, A, w * 0.6, w * 0.7, main, jl, up=fw, extend=w * 0.25)
    d.beam(f"{pre}m{sd}", A, F, w * 0.54, w * 0.54, dark, jf, up=fw, extend=w * 0.2)
    d.box(f"{pre}p{sd}", (w * 1.15, w * 0.95, w * 0.4), vadd(F, (w * 0.3, 0, 0)), dark, jf)
    for i in range(3):
        d.spike(f"{pre}k{sd}{i}", w * 0.28, w * 0.62, vadd(F, (w * 0.82, (i - 1) * w * 0.32, -w * 0.05)), (1, 0, -0.25), nail, jf)


def build():
    d = Dino("Lavafang", PAL, "Sauropod", 0.68)
    d.joint("Body", "Root", (-0.2, 0, 3.2))
    # Rumpf: vorne Basalt, ab der Taille Eis
    B = smooth([(-2.0, 0, 3.0), (-0.8, 0, 3.05), (0.6, 0, 3.3), (1.4, 0, 3.8)], 5)
    for i, ((w, h), r, u) in enumerate((((1.25, 1.25), "gl", "b"), ((1.05, 1.05), "gl", "b"), ((1.25, 1.35), "g", "bd"), ((1.6, 1.75), "g", "bd"), ((1.2, 1.35), "g", "bd"))):
        a, b = B[i], B[i + 1]
        d.beam(f"ru{i}", a, b, w, h, r, extend=0.18 * h)
        d.beam(f"rv{i}", a, b, w * 0.72, h * 1.12, r, extend=0.08 * h)
        x = norm(vsub(b, a))
        o = vmul((x[2], 0, -x[0]), h * 0.56)
        d.beam(f"bk{i}", vadd(a, o), vadd(b, o), w * 0.56, 0.16, u, extend=0.03)
    for sd, s in SIDES:
        P = ((0.3, 0.8 * s, 3.55), (-0.1, 0.78 * s, 3.3), (0.12, 0.76 * s, 3.0), (-0.3, 0.64 * s, 2.75))
        for q in range(3):                                      # Lavariss an der Flanke
            plate(d, f"lr{sd}{q}", P[q], P[q + 1], 0.2, 0.12, (0, s, 0), "gd")
    for i, (x, z, L, r) in enumerate(((0.35, 4.1, 0.95, "gd"), (-0.45, 3.75, 0.85, "gd"), (-1.2, 3.6, 0.75, "b"), (-1.9, 3.55, 0.65, "b"))):
        blade(d, f"rz{i}", (x, 0, z - 0.2), (x - 0.55, 0, z + L), 0.7, (0, 1, 0), 0.24, r)
    # Hals mit Magma-Mähne
    N = [(1.2, 0, 3.8), (2.0, 0, 4.7), (2.3, 0, 5.8)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    tube(d, "ne", N, [(1.05, 1.15), (0.86, 0.95)], "g", ["Neck", "Neck2"], up=(-1, 0, 0.5))
    for i, (t, L, W, r) in enumerate(((0.35, 2.3, 1.25, "gd"), (0.95, 2.0, 1.15, "bd"), (1.6, 1.7, 1.0, "gd"))):   # drei Lagen, je links/rechts/oben
        q = min(1, int(t))
        c, u, j = vlerp(N[q], N[q + 1], t - q), norm(vsub(N[q + 1], N[q])), ("Neck", "Neck2")[q]
        h = (0.56, 0.5, 0.42)[i]
        bk = norm(cross(u, (0, 1, 0)))
        bk = bk if bk[0] < 0 else vmul(bk, -1)                  # Nackenseite
        for sd, s in SIDES:
            p = vadd(c, vadd((0, s * h * 0.9, 0), vmul(bk, -0.05)))
            v = norm(vadd(vadd(vmul(u, -0.75), vmul(bk, 0.55)), (0, 0.42 * s, 0)))
            blade(d, f"ma{i}{sd}", p, vadd(p, vmul(v, L)), W, norm(vadd((0, s, 0), vmul(bk, 0.35))), 0.24, r, j)
        p = vadd(c, vmul(bk, h * 0.8))
        blade(d, f"mb{i}", p, vadd(p, vmul(norm(vadd(vmul(u, -0.45), bk)), L * 0.8)), W, (0, 1, 0), 0.24, r, j)
    for i in range(2):
        f = norm(cross((0, 1, 0), vsub(N[i + 1], N[i])))
        o = vmul(f, (0.6, 0.49)[i])
        d.beam(f"nb{i}", vadd(N[i], o), vadd(N[i + 1], o), (0.7, 0.56)[i], 0.16, "bd", ["Neck", "Neck2"][i], up=f)
    k = dhead(d, (2.45, 0, 5.7), pitch(2), 1.3, parent="Neck2", jaw_open=22, skull=(0.95, 0.9, 0.68), snout=(1.2, 0.56, 0.38), bridge=0.42, taper=0.78,
              nose="bump", brow=24, eye=1.2, eye_z=0.56, upper=3, lower=2, cheek=False, fang=1.7, tooth=0.15, top="gdd", lip="gd", under="gd")
    for sd, s in SIDES:                                         # Hörner aus Eis: spitz und steil wie aufgestellte Ohren
        k.horn(f"ho{sd}", (-0.18, s * 0.32, 0.6), (-0.45, s * 0.42, 1), 1.35, 0.36, 2, -14, (0, 1, 0), "gl", "b", taper=0.55)
        k.blade(f"bb{sd}", (0.05, s * 0.45, 0.2), (-0.7, s * 0.95, -0.1), 0.42, (0.5, s, 0.2), 0.12, "gd")
    # Schwingen: flach und weit, spitz wie eine Sense
    S, E, W = (0.7, 0.65, 4.1), (0.1, 2.3, 5.2), (1.1, 4.1, 5.5)
    tips = [(-0.3, 8.0, 6.7), (-1.9, 6.4, 5.0), (-2.2, 4.0, 3.9)]
    bat_wing(d, S, E, W, tips, (-1.0, 0.55, 3.45), bone=0.27, sag=0.2, inner_sag=0.2, membrane="gd", membrane2="bd", bone_role="g", finger_role="gdd", claw="gl", th=0.08)
    for sd, s in SIDES:
        for i, t in enumerate(tips):                            # Eisspitzen
            v = norm(vsub(t, W))
            blade(d, f"wz{sd}{i}", mirror(vadd(t, vmul(v, -0.35)), s), mirror(vadd(t, vmul(v, 0.95)), s), 0.42, mirror((0.4, -0.3, 0.85), s), 0.16, "gl", f"WingTip{sd}")
        lauf(d, sd, s, ("LegUpper", "LegLower", "Foot"), ((-1.75, 0.6, 2.95), (-1.3, 0.72, 1.85), (-2.15, 0.74, 0.98), (-1.85, 0.74, 0.16)), 0.76, "l", "gl", "b", "gdd")
        lauf(d, sd, s, ("FrontUpper", "FrontLower", "FrontFoot"), ((0.95, 0.66, 3.1), (0.75, 0.78, 1.85), (1.05, 0.78, 0.8), (1.1, 0.78, 0.16)), 0.74, "v", "g", "gdd", "gl")
        P = ((1.2, 1.05 * s, 3.2), (0.8, 1.06 * s, 2.95), (1.1, 1.08 * s, 2.65), (0.75, 1.08 * s, 2.35))
        for q in range(3):                                      # Lavariss am Vorderschenkel
            plate(d, f"lq{sd}{q}", P[q], P[q + 1], 0.2, 0.14, (0, s, 0), "gd", f"FrontUpper{sd}")
    # drei hoch getragene Schwänze
    for nm, pre, y, up, r, (c1, c2) in (("Tail", "ta", 0.0, 1.0, "g", ("gd", "bd")), ("TailB", "tb", 1.0, 0.0, "gl", ("b", "gl")), ("TailC", "tc", -1.0, 0.0, "gl", ("b", "gl"))):
        P = smooth([(-2.15, 0.32 * y, 3.1), (-3.3, 0.85 * y, 2.85), (-4.5, 1.7 * y, 3.4 + 0.3 * up), (-5.2, 2.4 * y, 4.7 + 0.7 * up), (-5.0, 2.75 * y, 6.0 + 1.1 * up)], 5)
        js = [f"{nm}1", f"{nm}1", f"{nm}2", f"{nm}2", f"{nm}3" if y == 0 else f"{nm}2"]
        d.joint(f"{nm}1", "Body", P[0]), d.joint(f"{nm}2", f"{nm}1", P[2])
        if y == 0:
            d.joint(f"{nm}3", f"{nm}2", P[4])
        tube(d, pre, P, [(0.74, 0.72), (0.62, 0.6), (0.52, 0.52), (0.42, 0.42), (0.34, 0.34)], r, js)
        v = norm(vsub(P[5], P[4]))
        m = vadd(P[5], vmul(v, 0.55))
        blade(d, f"{pre}q", m, vadd(P[5], vmul(v, -0.5)), 1.0, (-0.5, 0.86, 0), 0.3, c1, js[4])
        blade(d, f"{pre}r", vadd(m, vmul(v, -0.02)), vadd(P[5], vmul(v, 2.2)), 1.0, (-0.5, 0.86, 0), 0.3, c2, js[4])
        for i in (2, 3):                                        # Zacken aussen am Bogen
            x = norm(vsub(P[i + 1], P[i - 1]))
            o = norm((-x[2], 0, x[0]))
            o = o if o[0] < 0 else vmul(o, -1)
            blade(d, f"{pre}f{i}", vadd(P[i], vmul(o, 0.12)), vadd(P[i], vadd(vmul(o, 0.8), vmul(x, 0.35))), 0.5, (0, 1, 0), 0.16, c1, js[i])
    for p in d.parts:                                           # glühende Fesseln vorne
        if p.name[:2] == "vm":
            p.role = "gd"
    d.parts = [p for p in d.parts if p.name not in ("hshL", "hshR", "hbrt")]
    return finish(d, neon_names=("lr", "lq", "vm", "ma1", "mb1", "tar"), keep=160, first=("hut", "hlt", "bk"),
                  never=("ru", "rv", "vt", "lt", "vu", "lu", "vs", "ls", "ne", "hsna", "hsk", "hjw", "lp", "vp", "lm", "vm", "w", "ta", "tb", "tc"))

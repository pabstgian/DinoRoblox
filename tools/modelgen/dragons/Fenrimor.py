"""Fenrimor – Eis-Insel, Legendary, Grösse 7. Schlanker Frostdrache mit drei Schwänzen und Sturmschwingen aus Eis.

Erkennungsmerkmal: drei nach hinten gefächerte Schwänze mit Eisklingen. Dazu helle Frostmähne in zwei klaren Lagen, hohe Läufe und
lange, nach hinten gepfeilte Flügel: Flughaut, aus deren Rand eine Reihe geordneter Eis-Schwungfedern wächst.
Gelenke: Tail1..3 (Mitte), TailB1/2 (links), TailC1/2 (rechts), Wing/WingTip L/R.
"""
from dragons._bausteine import *

PAL = palette(
    (0.36, 0.46, 0.76),            # g   Nachtblau
    light=(0.80, 0.91, 1.0),       # gl  Frostmähne
    dark=(0.28, 0.37, 0.74),       # gd  Mitternacht
    darker=(0.10, 0.13, 0.30),     # gdd
    belly=(0.60, 0.70, 0.90),      # b   Brustfell graublau
    belly_dark=(0.38, 0.86, 0.96), # bd  Ketteneis
    mouth=(0.86, 0.32, 0.48),
    eye=(0.45, 1.0, 1.0),
)


def paw_leg(d, sd, s, names, P, w, pre, toes=3):
    """Hundebein: Oberschenkel, Unterschenkel, Mittelfuss, Pfote. P = 4 Punkte (Hüfte, Knie, Ferse, Pfote)."""
    H, K, A, F = (mirror(p, s) for p in P)
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    fw = (1, 0, 0)
    d.beam(f"{pre}t{sd}", vadd(H, (0, 0, w * 0.2)), K, w, w * 1.5, "g", ju, up=fw, extend=w * 0.3)
    d.beam(f"{pre}s{sd}", K, A, w * 0.62, w * 0.8, "g", jl, up=fw, extend=w * 0.3)
    d.beam(f"{pre}m{sd}", A, F, w * 0.52, w * 0.55, "gd", jf, up=fw, extend=w * 0.2)
    d.box(f"{pre}p{sd}", (w * 1.15, w * 0.95, w * 0.42), vadd(F, (w * 0.3, 0, 0)), "gd", jf)
    for i in range(toes):
        d.spike(f"{pre}k{sd}{i}", w * 0.25, w * 0.5, vadd(F, (w * 0.8, (i - (toes - 1) / 2) * w * 0.3, -w * 0.06)), (1, 0, -0.25), "w", jf)


def build():
    d = Dino("Fenrimor", PAL, "Sauropod", 0.7)
    d.joint("Body", "Root", (-0.2, 0, 3.0))
    d.box("ch", (1.9, 1.35, 1.65), (0.75, 0, 3.0), "g", rot=pitch(6))
    d.box("ch2", (1.4, 1.55, 1.15), (0.75, 0, 3.05), "g", rot=pitch(6))
    d.box("wa", (1.7, 0.95, 1.1), (-0.75, 0, 3.05), "g", rot=pitch(-3))
    d.box("hi", (1.3, 1.2, 1.25), (-1.7, 0, 2.95), "g", rot=pitch(-10))
    d.box("ra", (3.6, 0.55, 0.3), (-0.5, 0, 3.68), "gd")
    for i, (x, z, w) in enumerate(((1.25, 2.3, 0.85), (0.72, 2.13, 0.9), (0.15, 2.2, 0.8), (-0.42, 2.42, 0.7), (-1.0, 2.46, 0.66))):   # Bauchplatten
        d.box(f"bk{i}", (0.52, w, 0.26), (x, 0, z), "b", rot=pitch((-14, 0, 14, 4, -4)[i]))
    for i, (x, L) in enumerate(((0.6, 1.15), (0.0, 1.1), (-0.75, 0.95), (-1.45, 0.8))):   # Rückeneis
        blade(d, f"rz{i}", (x, 0, 3.72), (x - 0.55, 0, 3.8 + L), 0.66, (0, 1, 0), 0.22, "gl" if i % 2 else "bd")
    # Hals mit Mähne
    N = [(1.3, 0, 3.3), (1.95, 0, 4.2), (2.3, 0, 5.15)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    tube(d, "ne", N, [(1.05, 1.2), (0.85, 0.95)], "g", ["Neck", "Neck2"])
    ax = norm((0.62, 0, 0.78))
    mane(d, "ma", (1.5, 0, 3.5), ax, (0, 0, 1), 0.6, 1.6, 7, 0.95, ("gl", "b"), "Neck", back=1.1, th=0.16, arc=(-2, 182), stretch=1.1)
    mane(d, "mb", (2.02, 0, 4.4), ax, (0, 0, 1), 0.46, 1.35, 7, 0.9, ("gl", "b"), "Neck2", back=0.95, th=0.16, arc=(0, 180), stretch=1.1)
    for i, (p, q) in enumerate(((N[0], N[1]), (N[1], N[2]))):      # Kehlplatten
        f = norm(cross((0, 1, 0), norm(vsub(q, p))))
        w = (1.2, 0.95)[i]
        d.beam(f"nb{i}", vadd(p, vmul(f, w * 0.53)), vadd(q, vmul(f, w * 0.53)), w * 0.56, 0.16, "b", ["Neck", "Neck2"][i], up=f)
    # Kopf
    k = dhead(d, (2.45, 0, 5.1), pitch(-6), 1.3, parent="Neck2", jaw_open=20, skull=(0.95, 0.92, 0.7), snout=(1.15, 0.6, 0.4),
              bridge=0.42, taper=0.82, nose="bump", brow=24, eye=1.15, eye_z=0.56, upper=3, lower=2, cheek=False, fang=1.5, tooth=0.15)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.22, s * 0.42, 0.5), (-1, s * 0.55, 0.35), 1.75, 0.3, 3, 17, (0, -1, 0), "bd", "w")
        for i, (z, L) in enumerate(((0.2, 0.72),)):     # Backenbart
            k.blade(f"bb{sd}{i}", (0.1, s * 0.46, z), (-0.5 - 0.1 * i, s * 0.86, z - 0.3 - 0.1 * i), 0.36, (0.5, s, 0.2), 0.12, "gl")
    # Schwingen: gepfeilter Arm, Haut, daraus eine Reihe Eis-Schwungfedern
    S, E, W = (0.6, 0.6, 3.75), (-0.35, 2.1, 5.5), (0.45, 4.2, 6.6)
    tips = [(-0.5, 7.2, 7.5), (-1.7, 6.7, 6.0), (-2.4, 5.2, 4.7), (-2.4, 3.2, 3.8)]
    root = (-1.3, 0.5, 3.2)
    bat_wing(d, S, E, W, tips, root, bone=0.25, sag=0.04, inner_sag=0.05, membrane="gd", membrane2="gd", bone_role="g", finger_role="bd", claw="gl", th=0.08)
    rand = tips + [root]
    for sd, s in SIDES:
        n = 0
        for i in range(4):
            for t in ((0.0, 0.5) if i < 3 else (0.0, 0.42)):
                a = vlerp(rand[i], rand[i + 1], t)
                o = vlerp(W, E, 0.0 if i < 3 else 0.9 * t + 0.1)
                v = norm(vsub(a, o))
                L = 1.75 if t == 0 else 1.35
                a = vadd(a, vmul(v, -0.45))
                nr = norm(cross(vsub(rand[i + 1], rand[i]), v))
                blade(d, f"we{sd}{n}", mirror(vadd(a, vmul(nr, 0.05)), s), mirror(vadd(a, vmul(v, L)), s), 0.72, mirror(nr, s), 0.12, "gl" if n % 2 else "bd", f"WingTip{sd}" if i < 3 else f"Wing{sd}")
                n += 1
    # hohe Läufe
    for sd, s in SIDES:
        paw_leg(d, sd, s, ("LegUpper", "LegLower", "Foot"), ((-1.75, 0.55, 2.8), (-1.3, 0.66, 1.75), (-2.15, 0.68, 0.95), (-1.85, 0.68, 0.17)), 0.72, "l")
        paw_leg(d, sd, s, ("FrontUpper", "FrontLower", "FrontFoot"), ((1.15, 0.62, 2.7), (0.95, 0.72, 1.7), (1.2, 0.72, 0.75), (1.25, 0.72, 0.17)), 0.68, "v")
    # drei lange Drachenschwänze, gefächert, jeder mit Eisklinge
    for nm, y, up in (("Tail", 0.0, 1.0), ("TailB", 1.0, 0.25), ("TailC", -1.0, 0.25)):
        P = smooth([(-2.1, 0.3 * y, 3.0), (-3.3, 0.75 * y, 2.45), (-4.8, 1.5 * y, 1.9 + 0.35 * up), (-6.2, 2.3 * y, 1.9 + 0.75 * up),
                    (-7.3, 2.9 * y, 2.4 + 1.15 * up)], 5)
        js = [f"{nm}1", f"{nm}1", f"{nm}2", f"{nm}2", f"{nm}3" if y == 0 else f"{nm}2"]
        d.joint(f"{nm}1", "Body", P[0]), d.joint(f"{nm}2", f"{nm}1", P[2])
        if y == 0:
            d.joint(f"{nm}3", f"{nm}2", P[4])
        pre = {"Tail": "ta", "TailB": "tb", "TailC": "tc"}[nm]
        tube(d, pre, P, [(0.74, 0.72), (0.62, 0.6), (0.5, 0.5), (0.4, 0.4), (0.3, 0.3)], "g", js)
        v = norm(vsub(P[5], P[4]))
        sd = norm(cross(v, (0, 1, 0)))
        for i, (o, L) in enumerate(((0, 1.9), (0.8, 1.1))):       # Eisklinge mit zwei Widerhaken
            u = norm(vadd(v, vmul(sd, o)))
            blade(d, f"{pre}q{i}", vadd(P[5], vmul(v, -0.2)), vadd(P[5], vmul(u, L)), 0.62 if i == 0 else 0.42, (0, 1, 0), 0.24, "gl" if i else "bd", js[4])
        for i in (2,):                                    # Zacken auf der Aussenseite
            x = norm(vsub(P[i + 1], P[i - 1]))
            up_ = norm(cross(x, (0, 1, 0)))
            up_ = up_ if up_[2] > 0 else vmul(up_, -1)
            blade(d, f"{pre}f{i}", vadd(P[i], vmul(up_, 0.15)), vadd(P[i], vadd(vmul(up_, 0.85), vmul(x, 0.0))), 0.5, (0, 1, 0), 0.16, "gl", js[i])
    return finish(d, neon_names=(), keep=160, first=("hbb", "hut", "hlt", "bk"), never=("ch", "wa", "hi", "vt", "lt", "vs", "ls", "ne", "hsna", "hsk", "hjw", "lp", "vp", "lm", "vm", "w", "ta", "tb", "tc"))

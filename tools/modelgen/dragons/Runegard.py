"""Runegard – Limited, Secret, Grösse 9. Schwarzer Steinwächter mit rot und golden glühenden Runen.

Erkennungsmerkmal: gewaltige Vorderpranken an sichtbaren Unterarmen, in deren Fugen es glüht, ein Schritt nach vorne, Kopf angriffslustig gesenkt.
Schwingen aus fünf lückenlos verbundenen Steinplatten mit je einer Rune, mächtige nach vorne gebogene Stierhörner, Keulenschwanz.
Gelenke zusätzlich: FrontUpper/FrontLower/FrontFoot, Wing/WingTip, Neck, Neck2, Tail1..4, TailClub.
"""
from dragons._bausteine import *

PAL = palette(
    (0.25, 0.23, 0.29),            # g   schwarzer Stein
    light=(0.50, 0.48, 0.58),      # gl  Steinkante hell
    dark=(0.34, 0.32, 0.40),       # gd  Schiefer
    darker=(0.13, 0.12, 0.16),     # gdd Obsidian
    belly=(0.74, 0.70, 0.76),      # b   heller Stein
    belly_dark=(1.0, 0.17, 0.10),  # bd  rote Runenglut (leuchtet)
    mouth=(0.95, 0.30, 0.20), teeth=(1.0, 0.94, 0.80),
    eye=(1.0, 0.76, 0.16),         # am  goldene Runen (leuchten)
)
RUNEN = {                          # Striche (von, bis) in einer Raute -1..1 (längs, quer)
    "A": (((-0.9, 0), (0.9, 0)), ((0.9, 0), (0.25, 0.6)), ((0.9, 0), (0.25, -0.6))),
    "B": (((-0.8, 0), (0, 0.6)), ((0, 0.6), (0.8, 0)), ((0.8, 0), (0, -0.6)), ((0, -0.6), (-0.8, 0))),
    "C": (((-0.9, 0), (0.9, 0)), ((-0.35, 0), (0.25, 0.6)), ((0.2, 0), (0.8, -0.6))),
    "D": (((-0.8, 0.45), (0, -0.35)), ((0, -0.35), (0.8, 0.45))),
}


def rune(d, name, c, u, n, sc, kind, role, j, th=0.2, w=0.2):
    """Leuchtende Rune: c Mitte, u Längsrichtung, n Flächen-Normale, sc halbe Länge."""
    u = norm(u)
    v = norm(cross(n, u))
    for i, (a, b) in enumerate(RUNEN[kind]):
        A, B = (vadd(c, vadd(vmul(u, q[0] * sc), vmul(v, q[1] * sc))) for q in (a, b))
        e = vmul(norm(vsub(B, A)), w * 0.35)
        plate(d, f"{name}{i}", vsub(A, e), vadd(B, e), w, th, n, role, j)


def quader(d, name, a, b, w, h, role, j, up=(0, 0, 1), w2=1.12, h2=0.78, ext=0.2):
    """Kantiger Felsblock von a nach b aus zwei verschachtelten Quadern."""
    d.beam(name + "a", a, b, w, h, role, j, up=up, extend=ext)
    d.beam(name + "b", a, b, w * w2, h * h2, role, j, up=up, extend=ext * 0.2)


def build():
    d = Dino("Runegard", PAL, "Sprawler", 0.36)
    d.joint("Body", "Root", (-0.4, 0, 3.2))
    torso(d, [(-2.7, 0, 2.5), (-1.4, 0, 2.75), (0.5, 0, 3.5), (1.7, 0, 3.9)], [(1.7, 1.6), (1.45, 1.3), (2.7, 2.4), (1.6, 1.6)],
          n=5, role="g", belly="b", keel=0.22)
    for i, (x, z, h, w) in enumerate(((0.75, 4.75, 1.25, 1.0), (-0.45, 4.1, 1.15, 0.9), (-1.6, 3.45, 0.95, 0.8))):   # Steinkamm
        blade(d, f"za{i}", (x + 0.15, 0, z - 0.35), (x - 0.7, 0, z + h), w, (0, 1, 0), 0.42, "gl", "Body")
    # Hals und gesenkter Kopf
    N = [(1.6, 0, 3.9), (2.6, 0, 4.7), (3.5, 0, 5.0), (4.2, 0, 4.95)]
    J = ["Neck", "Neck2", "Neck2"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    for i, w in enumerate((1.5, 1.3, 1.15)):
        d.beam(f"ne{i}", N[i], N[i + 1], w * 1.05, w, "g" if i % 2 == 0 else "gd", J[i], extend=0.3)
        blade(d, f"nz{i}", vadd(vlerp(N[i], N[i + 1], 0.7), (0, 0, w * 0.35)), vadd(vlerp(N[i], N[i + 1], 0.2), (-0.45, 0, w * 0.5 + 0.75)), 0.75, (0, 1, 0), 0.32, "gl", J[i])
    k = dhead(d, (4.35, 0, 4.7), pitch(-8), 1.75, parent="Neck2", jaw_open=20, skull=(0.95, 0.98, 0.64), snout=(0.92, 0.7, 0.4),
              bridge=0.7, taper=0.84, nose="bump", brow=24, eye=1.05, upper=3, lower=2, tooth=0.17, fang=1.5, jaw=(1.02, 0.26),
              lip="gl", under="b", top="gl", cheek=False)
    for sd, s in SIDES:                                          # Stierhörner: seitlich heraus, nach vorne oben
        H = smooth([k.p(q) for q in ((-0.15, 0.35 * s, 0.45), (-0.45, 1.0 * s, 0.5), (-0.4, 1.6 * s, 0.95), (0.0, 1.8 * s, 1.65), (0.6, 1.55 * s, 2.3))], 6)
        for i, w in enumerate((0.78, 0.74, 0.64, 0.52, 0.4)):
            d.beam(f"ho{sd}{i}", H[i], H[i + 1], w, w, ("gdd", "bd", "b", "b", "b")[i], "Head", extend=0.14)
        d.spike(f"ho{sd}s", 0.36, 1.0, H[5], vsub(H[6], H[5]), "am", "Head")

    # Schwingen aus Steinplatten
    S, E, W, R = (0.3, 0.95, 4.5), (-0.6, 2.2, 5.9), (0.3, 3.5, 7.2), (-2.0, 0.7, 3.4)
    P = [(-0.3, 4.6, 12.2), (-1.1, 7.2, 11.8), (-1.9, 9.0, 10.0), (-2.8, 9.5, 7.8), (-3.7, 8.7, 6.4), (-4.3, 6.9, 5.4)]        # Plattenspitzen
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        S_, E_, W_, R_ = (mirror(p, s) for p in (S, E, W, R))
        d.joint(jw, "Body", S_), d.joint(jt, jw, W_)
        quader(d, f"wu{sd}", S_, E_, 0.72, 0.72, "gd", jw)
        d.beam(f"wv{sd}", E_, W_, 0.62, 0.62, "gd", jw, extend=0.2)
        d.box(f"wk{sd}", (0.95, 0.95, 0.95), W_, "gl", jt, rot=rot(roll(45), pitch(35)))
        for i in range(5):                                       # Platte = Viereck Handgelenk, Kante, Spitze, Kante
            a, b = P[i], P[i + 1]
            u = norm(vsub(vlerp(a, b, 0.5), W))
            t = vadd(vlerp(a, b, 0.42), vmul(u, 0.95))
            a, b, t = (mirror(p, s) for p in (vlerp(W, a, 0.86), vlerp(W, b, 0.86), t))
            n = norm(cross(vsub(a, W_), vsub(b, W_)))
            r, th = (("gd", 0.34), ("g", 0.24))[i % 2]
            tri(d, f"wm{sd}{i}", W_, a, b, th, r, jt)
            tri(d, f"wn{sd}{i}", a, b, t, th, r, jt)
            rune(d, f"wr{sd}{i}", vlerp(W_, vlerp(a, b, 0.5), 0.72), vsub(vlerp(a, b, 0.5), W_), n, 0.85, "ACBCA"[i], "am" if i % 2 == 0 else "bd", jt, th=0.46)
        e = mirror(vlerp(W, P[5], 0.86), s)
        tri(d, f"wx{sd}", W_, e, E_, 0.28, "gd", jw)
        tri(d, f"wy{sd}", E_, e, R_, 0.24, "g", jw)
        tri(d, f"wz{sd}", E_, R_, S_, 0.24, "g", jw)

    # Vorderpranken: Schulterfels, Oberarm, mächtiger Unterarm mit Glutfugen, Pranke; links vorne
    for sd, s in SIDES:
        x = 0.9 if s > 0 else -0.35
        H, E, C, F = (0.7, 1.45 * s, 3.7), (0.45 + x * 0.35, 2.05 * s, 2.6), (1.15 + x, 2.15 * s, 1.35), (1.4 + x, 2.15 * s, 0.5)
        ju, jl, jf = f"FrontUpper{sd}", f"FrontLower{sd}", f"FrontFoot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, E), d.joint(jf, jl, C)
        fw = (1, 0, 0)
        f = Frame(vadd(H, (0.05, 0.66 * s, 0.5)), rot(roll(-12 * s), pitch(24)))
        d.box(f"sf{sd}", (1.85, 0.62, 1.75), (0, 0, 0), "gd", ju, frame=f)
        rune(d, f"sr{sd}", f.p((0, 0.32 * s, 0)), f.dir((0, 0, 1)), f.dir((0, 1, 0)), 0.62, "B", "am", ju, th=0.16, w=0.19)
        d.beam(f"oa{sd}", vadd(H, (0, 0, 0.2)), E, 1.15, 1.35, "g", ju, up=fw, extend=0.3)
        blade(d, f"oz{sd}", vadd(E, (-0.3, 0, 0.1)), vadd(E, (-1.45, 0.1 * s, 0.75)), 0.9, (0, 1, 0), 0.36, "gl", jl)
        d.beam(f"ua{sd}", E, vlerp(E, C, 0.36), 1.25, 1.35, "g", jl, up=fw)
        d.box(f"uk{sd}", (1.0, 1.15, 0.8), vadd(E, (-0.1, 0, 0.15)), "g", jl)
        d.beam(f"ug{sd}", vlerp(E, C, 0.36), vlerp(E, C, 0.62), 1.3, 1.4, "bd", jl, up=fw)
        d.beam(f"ub{sd}", vlerp(E, C, 0.6), vadd(C, (0.1, 0, -0.3)), 1.55, 1.7, "gd", jl, up=fw)
        d.box(f"fa{sd}", (1.75, 1.75, 0.82), vadd(F, (0.05, 0, -0.08)), "g", jf)
        for i in range(3):
            y = (i - 1) * 0.6
            d.box(f"fi{sd}{i}", (0.85, 0.5, 0.6), vadd(F, (1.1, y, -0.2)), "gl", jf, rot=yaw(9 * (i - 1)))
            d.spike(f"fk{sd}{i}", 0.4, 0.8, vadd(F, (1.45, y * 1.1, -0.27)), (1, 0.16 * (i - 1), -0.12), "w", jf)
        drake_leg(d, sd, s, (-2.4, 0.85, 2.7), (-2.4, 1.15, 1.6), (-2.5 - 0.35 * s, 1.25, 0.22), 1.35, dark="gd", nail="w", claw=0.34, toes=2)
    rune(d, "br", (2.12, 0, 3.25), (0.55, 0, 1), (1, 0, -0.55), 0.75, "B", "bd", "Body", th=0.3)
    # Keulenschwanz
    T = smooth([(-2.9, 0, 2.5), (-4.4, 0, 1.7), (-6.2, -0.5, 1.4), (-7.8, -1.5, 1.7), (-8.8, -2.6, 2.5)], 5)
    J = ["Tail1", "Tail2", "Tail3", "Tail3", "Tail4"]
    for i, t in enumerate((0, 1, 2, 4)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    for i in range(5):
        w = 1.35 - 0.17 * i
        d.beam(f"ta{i}", T[i], T[i + 1], w, w, "gd" if i % 2 else "g", J[i], extend=0.25)
        if 0 < i < 4:
            p = vadd(vlerp(T[i], T[i + 1], 0.5), (0, 0, w * 0.35))
            blade(d, f"tz{i}", p, vadd(p, (-0.5, 0, 0.75)), 0.7, (0, 1, 0), 0.3, "gl", J[i])
    C = vadd(T[5], (-0.5, -0.5, 0.5))
    d.joint("TailClub", "Tail4", T[5])
    d.box("kr", (0.9, 0.9, 0.3), T[5], "bd", "TailClub", rot=pitch(42))
    ball(d, "ke", C, 1.15, "g", "TailClub", simple=True, rot=pitch(42))
    for i, v in enumerate(((0, 1, 0.1), (0, -1, 0.1), (-1, 0, 0.35), (1, 0, 0.0), (-0.2, 0, 1))):
        d.spike(f"kz{i}", 0.75, 1.15, vadd(C, vmul(norm(v), 0.85)), v, "gl", "TailClub")
    return finish(d, neon=("am", "bd"), never=("ho", "wm", "wn", "wr", "ke", "ug"))

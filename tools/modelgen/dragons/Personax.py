"""Personax – Tempel-Insel, Mythic, Grösse 8. Schlanker Wyvern, stützt sich auf die Flügelhände, 4 Masken kreisen um ihn.

Erkennungsmerkmal: 2 Beine, die Flügel sind die Arme (Handgelenke am Boden, die purpurrote Flughaut steht wie ein Zelt
nach hinten), langer S-Hals, Knochenmaske im Gesicht, vier verschiedene Masken schweben im Kreis.
Gelenke: Wing/WingTip, Neck, Neck2, Neck3, Tail1..4, Mask1..4 (schweben, an Body).
"""
from dragons._bausteine import *

PAL = palette(
    (0.27, 0.29, 0.42),            # g   Nachtblau-Grau
    light=(0.93, 0.26, 0.28),      # gl  Purpurrot (Flughaut)
    dark=(0.17, 0.18, 0.28),       # gd  dunkel
    darker=(0.10, 0.10, 0.17),     # gdd
    belly=(0.10, 0.68, 0.62),      # b   Türkis (Maske, Bemalung)
    belly_dark=(0.96, 0.72, 0.24), # bd  Gold
    mouth=(0.95, 0.45, 0.45),
    mouth_dark=(0.55, 0.12, 0.18),
    teeth=(0.98, 0.94, 0.84),      # w   Knochenweiss (Masken, Hörner)
    eye=(1.0, 0.84, 0.28),
)


def mask(d, name, c, yw, face, paint, trim, kind, j, sc=1.0):
    """Schwebende Maske. kind: 0 zornig, 1 lachend, 2 traurig, 3 Fratze mit Zähnen."""
    f = Frame(c, yaw(yw))

    def b(n, size, at, role, r=IDENT, shape="box"):
        d.box(name + n, vmul(size, sc), vmul(at, sc), role, j, frame=f, rot=r, shape=shape)
    b("a", (0.2, 0.92, 1.05), (0, 0, 0.12), face)
    b("w", (0.2, 0.6, 0.4), (0, 0, -0.55), face)
    b("s", (0.24, 1.12, 0.18), (-0.02, 0, 0.7), trim)
    b("n", (0.2, 0.16, 0.4), (0.12, 0, 0.0), trim)
    tilt = (-20, 14, 22, -12)[kind]
    for sd, s in SIDES:
        b(f"e{sd}", (0.08, 0.32, 0.17), (0.1, 0.24 * s, 0.24), "k", roll(-tilt * s))
        b(f"r{sd}", (0.12, 0.38, 0.1), (0.1, 0.25 * s, 0.46), paint, roll(-tilt * s))
        a, t = f.p(vmul((0, 0.42 * s, 0.75), sc)), f.p(vmul(((-0.1, 0.8 * s, 1.35), (0, 0.55 * s, 1.5), (0, 1.05 * s, 0.75), (0, 0.72 * s, 1.25))[kind], sc))
        blade(d, f"{name}h{sd}", a, t, 0.3 * sc, f.dir((1, 0, 0)), 0.14 * sc, trim, j)
    if kind == 1:
        b("m", (0.08, 0.5, 0.14), (0.1, 0, -0.36), "k")
    elif kind == 2:
        b("m", (0.08, 0.24, 0.24), (0.1, 0, -0.42), "k", roll(45))
    else:
        b("m", (0.08, 0.44, 0.2), (0.1, 0, -0.42), "k")
        b("z", (0.1, 0.36, 0.07), (0.12, 0, -0.42), "w")


def build():
    d = Dino("Personax", PAL, "Avian", 0.82)
    d.joint("Body", "Root", (-0.4, 0, 2.7))
    f = Frame((-0.2, 0, 2.85), pitch(24))
    d.box("ch", (1.35, 1.15, 1.2), (0.55, 0, 0), "g", frame=f)
    d.box("cs", (1.0, 1.35, 0.8), (0.55, 0, 0.05), "g", frame=f)
    d.box("bo", (1.3, 0.86, 0.9), (-0.55, 0, 0), "gd", frame=f)
    d.box("hi", (0.8, 1.0, 0.8), (-1.15, 0, -0.02), "g", frame=f)
    for i in range(4):                                         # helle Bauchplatten
        d.box(f"bp{i}", (0.32, 0.72 - 0.08 * i, 0.14), (0.95 - 0.42 * i, 0, -0.62 if i < 2 else -0.5), "w", frame=f)
    for i in range(4):
        a = f.p((0.85 - 0.6 * i, 0, 0.55 if i < 2 else 0.4))
        blade(d, f"rz{i}", a, vadd(a, f.dir((-0.5, 0, 0.55))), 0.5, (0, 1, 0), 0.12, "gl" if i % 2 else "bd")
    # langer S-Hals
    N = [(0.8, 0, 3.3), (1.5, 0, 3.75), (1.7, 0, 4.55), (1.75, 0, 5.35)]
    for i in range(3):
        d.joint(f"Neck{i + 1}" if i else "Neck", ("Body", "Neck", "Neck2")[i], N[i])
    jn = ("Neck", "Neck2", "Neck3")
    for i, w in enumerate((0.72, 0.58, 0.5)):
        x = norm(vsub(N[i + 1], N[i]))
        z = (-x[2], 0, x[0])
        m = vlerp(N[i], N[i + 1], 0.5)
        d.beam(f"ne{i}", N[i], N[i + 1], w, w, "g", jn[i], up=z, extend=0.22)
        d.add(f"nb{i}", "box", (0.62, w * 0.62, 0.12), vadd(m, vmul(z, -w * 0.52)), cols(x, (0, 1, 0), z), "w", jn[i])
        a = vadd(m, vmul(z, w * 0.42))
        blade(d, f"nz{i}", a, vadd(a, vadd(vmul(z, 0.5), vmul(x, -0.4))), 0.42, (0, 1, 0), 0.1, "gl" if i % 2 == 0 else "bd", jn[i])
    # Kopf: schmal, weisse Knochenmaske über Stirn und Schnauze, lange dünne Hörner
    k = dhead(d, (1.8, 0, 5.2), pitch(-8), 1.22, parent="Neck3", jaw_open=15, skull=(0.92, 0.78, 0.62), snout=(1.12, 0.48, 0.32), bridge=0.55,
              taper=0.66, nose="flat", brow=24, eye=1.15, upper=4, lower=3, tooth=0.12, fang=1.4, cheek=False, top="w", lip="gdd", under="w",
              socket="gdd")
    k.box("ms", (1.0, 0.36, 0.09), (1.08, 0, 0.4), "w", r=pitch(-7))
    k.box("mg", (0.1, 0.2, 0.2), (0.62, 0, 0.62), "am", r=rot(pitch(-30), roll(45)))
    for sd, s in SIDES:
        k.box(f"mw{sd}", (0.5, 0.06, 0.2), (0.3, s * 0.41, 0.1), "w", r=pitch(-8))
        k.box(f"mt{sd}", (0.3, 0.07, 0.07), (0.34, s * 0.425, 0.1), "gl", r=pitch(-8))
        k.horn(f"ho{sd}", (-0.1, s * 0.26, 0.56), (-0.8, s * 0.25, 0.75), 1.9, 0.2, 4, 15, (0, -1, 0), "w", "bd")
        k.blade(f"oh{sd}", (-0.2, s * 0.36, 0.25), (-0.95, s * 0.8, 0.3), 0.4, (0.2, 0.3 * s, 1), 0.08, "gl")
    # Beine: schlank, geduckt
    for sd, s in SIDES:
        stump_leg(d, sd, s, (-1.15, 0.5, 2.4), (-0.7, 0.78, 1.35), (-1.35, 0.8, 0.12), 0.62, dark="gdd", foot=1.25, nail="w", claw=0.32)
    # Flügelarme: Ellbogen hoch, Handgelenk mit Krallen am Boden, Finger nach hinten oben
    bat_wing(d, (0.45, 0.55, 3.3), (0.0, 1.75, 4.45), (1.0, 2.35, 0.55), [(-1.6, 4.1, 5.0), (-2.5, 3.6, 3.4), (-2.7, 2.6, 1.9)],
             (-1.2, 0.45, 2.5), bone=0.24, th=0.07, sag=0.12, inner_sag=0.22, membrane="gl", bone_role="g", finger_role="gd", claw="w")
    for sd, s in SIDES:
        W = (1.0, 2.35 * s, 0.55)
        d.box(f"hd{sd}", (0.62, 0.5, 0.34), vadd(W, (0.12, 0, -0.36)), "gd", f"WingTip{sd}")
        for i in range(3):
            d.spike(f"hc{sd}{i}", 0.17, 0.5, vadd(W, (0.36, (i - 1) * 0.18, -0.4)), (1, (i - 1) * 0.3, -0.15), "w", f"WingTip{sd}")
        E = (0.0, 1.75 * s, 4.45)
        d.box(f"eg{sd}", (0.44, 0.44, 0.24), E, "bd", f"Wing{sd}", rot=rot(pitch(30), roll(20 * s)))
        blade(d, f"ez{sd}", vadd(E, (-0.05, 0, 0.1)), vadd(E, (-0.55, 0.2 * s, 0.75)), 0.3, (0, 1, 0), 0.12, "w", f"Wing{sd}")
    # Schwanz: lang und dünn, Sichel aus Knochen am Ende
    T = [(-1.45, 0, 2.3), (-2.4, 0, 1.75), (-3.4, 0, 1.45), (-4.4, 0, 1.5), (-5.3, 0, 1.95), (-5.95, 0, 2.75)]
    J = ["Tail1", "Tail2", "Tail3", "Tail3", "Tail4"]
    for i, t in enumerate((0, 1, 2, 4)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    tube(d, "ta", T, [(0.66, 0.64), (0.5, 0.48), (0.38, 0.38), (0.3, 0.3), (0.22, 0.22)], "g", J, role2="gd")
    for i in range(3):
        a = vadd(vlerp(T[i], T[i + 1], 0.6), (0, 0, 0.2 - 0.04 * i))
        blade(d, f"tz{i}", a, vadd(a, (-0.45, 0, 0.42)), 0.4, (0, 1, 0), 0.1, "gl" if i % 2 else "bd", J[i])
    blade(d, "te", T[-1], (-5.55, 0, 4.0), 0.72, (0, 1, 0), 0.14, "w", "Tail4")
    blade(d, "tf", T[-1], (-6.75, 0, 3.2), 0.5, (0, 1, 0), 0.14, "bd", "Tail4")
    # vier Masken im Kreis
    for i, (p, yw, fc, pt, tr, kd) in enumerate((((2.9, 2.35, 3.6), 18, "w", "gl", "bd", 0), ((2.9, -2.35, 3.6), -18, "bd", "b", "w", 1),
                                                 ((-0.9, 2.3, 6.6), 40, "b", "w", "bd", 2), ((-0.9, -2.3, 6.6), -40, "gl", "bd", "w", 3))):
        d.joint(f"Mask{i + 1}", "Body", p)
        mask(d, f"m{i}", p, yw, fc, pt, tr, kd, f"Mask{i + 1}", 1.15)
    return finish(d, never=("m0", "m1", "m2", "m3"))

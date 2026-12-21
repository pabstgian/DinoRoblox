"""Lanternis – Feuer-Insel, Rare, Grösse 4. Laternen-Festdrache, der sich mit gespreizten Fächerflügeln aufrichtet.

Erkennungsmerkmal: die Brust ist ein leuchtender Papierlampion mit Goldreifen, dahinter schlanke Taille und kräftige Hüfte;
grosse Flügel wie rot-goldene Faltfächer, Geweih und Barteln, Quaste am Schwanz.
Gelenke: Wing/WingTip L/R, LegUpper/LegLower/Foot L/R, Neck, Neck2, Tail1..3, Tassel.
"""
from dragons._bausteine import *

PAL = palette(
    (0.90, 0.13, 0.13),            # g   Lampionrot
    light=(1.0, 0.45, 0.10),       # gl  Orange (leuchtet im Lampion)
    dark=(0.66, 0.06, 0.12),       # gd  Dunkelrot
    darker=(0.40, 0.04, 0.10),     # gdd
    belly=(1.0, 0.88, 0.50),       # b   Gold hell
    belly_dark=(0.97, 0.68, 0.16), # bd  Gold
    mouth=(1.0, 0.55, 0.42),
    eye=(1.0, 0.84, 0.28),         # am  Kerzenlicht
)


def build():
    d = Dino("Lanternis", PAL, "Pterosaur", 0.58)
    d.joint("Body", "Root", (0, 0, 2.9))
    # Hüfte und Taille
    torso(d, [(-1.35, 0, 1.95), (-0.75, 0, 2.2), (-0.05, 0, 2.75), (0.5, 0, 3.25)], [(1.15, 1.15), (1.2, 1.2), (0.9, 0.85), (1.1, 1.05)], n=4, belly="b")
    # Lampion als Brust: Papierfalten quer zur Körperachse, dazwischen Goldreifen
    f = Frame((0.72, 0, 3.42), pitch(42))
    for i, (x, w, r, m) in enumerate(((-0.78, 1.6, "g", None), (-0.42, 2.2, "gl", "Neon"), (0, 2.5, "am", "Neon"), (0.42, 2.2, "gl", "Neon"),
                                      (0.78, 1.6, "g", None))):
        for q, a in enumerate((0, 60, 120)):                                   # Sechseck
            d.box(f"pa{i}{q}", (0.38 - 0.012 * q, w, w * 0.578), (x, 0, 0), r, "Body", rot=roll(a), frame=f, material=m)
    for i, (x, w) in enumerate(((-0.62, 2.1), (-0.21, 2.56), (0.21, 2.56), (0.62, 2.1))):
        for q, a in enumerate((0, 60, 120)):
            d.box(f"re{i}{q}", (0.11 - 0.012 * q, w, w * 0.578), (x, 0, 0), "bd", "Body", rot=roll(a), frame=f)
    # Hals: S-Bogen aus dem Lampion, Festkopf
    N = smooth([(1.15, 0, 3.85), (1.75, 0, 4.4), (1.8, 0, 5.15), (2.15, 0, 5.7)], 4)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    J = ["Neck", "Neck", "Neck2", "Neck2"]
    W = (1.0, 0.82, 0.72, 0.66)
    tube(d, "ne", N, [(w, w) for w in W], "g", J, up=(-1, 0, 0.4), extend=0.16)
    for i in range(4):
        a, b, w = N[i], N[i + 1], W[i]
        v = norm(vsub(b, a))
        o = cross((0, 1, 0), v)                                                # nach vorne unten
        d.beam(f"nb{i}", vadd(a, vmul(o, w * 0.5)), vadd(b, vmul(o, w * 0.5)), w * 0.62, 0.14, "b", J[i], up=o)
        m = vadd(vlerp(a, b, 0.5), vmul(o, -w * 0.42))
        blade(d, f"nz{i}", m, vadd(m, vadd(vmul(o, -0.62), vmul(v, -0.4))), 0.5, (0, 1, 0), 0.16, "bd", J[i])
    k = dhead(d, (2.4, 0, 5.55), pitch(-4), 1.12, parent="Neck2", jaw_open=16, skull=(0.9, 0.92, 0.68), snout=(0.95, 0.6, 0.36),
              bridge=0.7, taper=0.82, nose="bump", brow=14, eye=1.3, eye_z=0.56, upper=3, lower=1, fang=1.2, jaw=(0.94, 0.18), lip="bd", cheek=False)
    xe = k.a["xe"]
    for sd, s in SIDES:
        k.box(f"bb{sd}", (0.56, 0.2, 0.14), (0.24, s * 0.36, 0.82), "bd", r=pitch(-16))
        antler(d, f"ge{sd}", k.p((-0.12, s * 0.28, 0.64)), (-0.95, 0.4 * s, 0.6), 1.5, 0.2, "bd", "b", side=s, twigs=2)
        k.blade(f"oh{sd}", (-0.15, s * 0.42, 0.38), (-0.8, s * 0.9, 0.42), 0.36, (0.3, 0, 1), 0.1, "gl")
        a = k.p((xe - 0.14, s * 0.26, 0.2))
        whisker(d, f"ba{sd}", smooth([a, vadd(a, (0.2, s * 0.5, 0.1)), vadd(a, (-0.35, s * 0.95, -0.35)), vadd(a, (-0.95, s * 1.15, -0.25))], 2), 0.11, "bd")

    # Fächerflügel: vom Handgelenk aus gefaltetes Papier, rot-gold im Wechsel
    S, sp, ch = (0.75, 0.5, 4.2), norm((-0.12, 0.8, 0.58)), norm((-0.82, -0.05, -0.55))
    at = lambda u, v: vadd(S, vadd(vmul(sp, u), vmul(ch, v)))
    wr = at(2.1, -0.75)
    tips = [vadd(wr, vadd(vmul(sp, L * math.cos(math.radians(a))), vmul(ch, L * math.sin(math.radians(a)))))
            for a, L in ((-8, 3.2), (17, 3.2), (42, 3.1), (67, 2.95), (92, 2.75))]
    bat_wing(d, S, at(1.0, -0.6), wr, tips, (-0.35, 0.4, 2.95), bone=0.18, th=0.07, sag=0.1, inner_sag=0.3, membrane="b", membrane2="gl",
             bone_role="g", finger_role="gd", claw="w", pre="f")
    for sd, s in SIDES:                                                        # Goldknöpfe an den Fächerstäben
        for i, t in enumerate(tips[:1]):
            d.box(f"fk{sd}{i}", (0.2, 0.2, 0.2), mirror(t, s), "bd", f"WingTip{sd}", rot=rot(yaw(45), roll(45)))
        drake_leg(d, sd, s, (-0.95, 0.5, 2.0), (-0.6, 0.72, 1.2), (-0.65, 0.78, 0.13), 0.78, dark="gd", toes=2, claw=0.34, foot=1.1)
    # Schwanz mit Quaste
    T = smooth([(-1.35, 0, 1.95), (-2.4, 0, 1.3), (-3.7, 0, 1.05), (-4.8, 0, 1.75), (-5.15, 0, 2.9)], 6)
    J = ["Tail1"] * 2 + ["Tail2"] * 2 + ["Tail3"] * 2
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2]), d.joint("Tail3", "Tail2", T[4])
    tube(d, "ta", T, [(w, w * 0.96) for w in (0.92, 0.74, 0.58, 0.46, 0.36, 0.28)], "g", J)
    for i in range(5):
        a, b = T[i], T[i + 1]
        o = cross((0, 1, 0), norm(vsub(a, b)))                                 # Schwanzrücken
        o = vmul(o, -1) if o[2] < -0.05 else o
        m = vadd(vlerp(a, b, 0.5), vmul(o, 0.34 - 0.05 * i))
        blade(d, f"tz{i}", m, vadd(m, vadd(vmul(o, 0.6), vmul(norm(vsub(b, a)), 0.35))), 0.5 - 0.04 * i, (0, 1, 0), 0.16, "bd", J[i])
    e = vadd(T[-1], (-0.05, 0, 0.1))
    d.joint("Tassel", "Tail3", e)
    d.box("qk", (0.44, 0.44, 0.44), e, "bd", "Tassel", rot=rot(yaw(45), roll(45)))
    for i, (v, L) in enumerate((((-1, 0, 0.35), 1.3), ((-1, 0, -0.45), 1.2), ((-0.75, 0.6, 0), 1.05), ((-0.75, -0.6, 0), 1.05))):   # Quaste weht nach hinten
        v = norm(v)
        blade(d, f"qf{i}", vadd(e, vmul(v, 0.1)), vadd(e, vmul(v, L)), 0.5, (0, 1, 0) if i < 2 else (0.1, 0, 1), 0.2, "gl" if i < 2 else "b", "Tassel")
    return finish(d, never=("pa", "ge", "q", "f"))

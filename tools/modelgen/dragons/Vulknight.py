"""Vulknight – Feuer-Insel, Legendary, Grösse 7. Aufrechter Drachenritter in Stahl- und Goldrüstung.

Erkennungsmerkmal: Drachenkopf unter offenem Helm mit rotem Federbusch, Drachenschild am linken Arm, rote Flügel, der
Schwanz läuft als brennende Lanze rechts nach vorne. Gelenke: ArmUpper/ArmLower/Hand, Shield, Wing/WingTip, Tail1..3, Lance.
"""
from dragons._bausteine import *

PAL = palette(
    (0.52, 0.57, 0.67),            # g   Stahl
    light=(0.88, 0.91, 0.97),      # gl  Silber
    dark=(0.27, 0.25, 0.34),       # gd  Obsidianhaut
    darker=(0.14, 0.13, 0.18),     # gdd
    belly=(0.98, 0.82, 0.48),      # b   Gold hell
    belly_dark=(0.82, 0.57, 0.22), # bd  Gold
    mouth=(0.90, 0.17, 0.15),      # p   Flughaut, Federbusch
    mouth_dark=(0.55, 0.08, 0.10),
    eye=(1.0, 0.95, 0.74),         # am  Weissglut
)


def build():
    d = Dino("Vulknight", PAL, "BigTheropod", 1.0)
    d.joint("Body", "Root", (0, 0, 2.6))
    d.box("hu", (1.15, 1.35, 0.8), (-0.05, 0, 2.4), "gd")
    d.box("tl", (0.9, 1.05, 0.6), (0.03, 0, 2.95), "gd")
    d.box("br", (1.25, 1.7, 1.3), (0.05, 0, 3.65), "g")
    for i in range(2):                                           # Bauchschuppen zwischen Brust und Gürtel
        d.box(f"bu{i}", (0.2, 0.72, 0.26), (0.5, 0, 2.78 + 0.26 * i), "bd" if i else "b")
    for sd, s in SIDES:                                          # Kielbrust aus zwei schrägen Platten
        d.box(f"kb{sd}", (0.18, 0.88, 1.05), (0.72, 0.4 * s, 3.72), "gl", rot=yaw(-14 * s))
        for i in range(2):                                       # Schurzplatten
            y = 0.28 + 0.44 * i
            d.box(f"sz{sd}{i}", (0.14, 0.46, 0.72 - 0.1 * i), (0.62 - 0.14 * i, y * s, 2.1), "g" if i % 2 else "gl", rot=pitch(14))
    d.box("gu", (1.22, 1.45, 0.2), (0.0, 0, 2.55), "bd")
    gem(d, "em", (0.88, 0, 3.8), (0, 0, 1), (1, 0, 0), 0.62, 0.14, "am")            # Glutherz
    # Hals (sichtbar, mit Schuppen) und Kopf
    N = [(0.05, 0, 4.2), (0.2, 0, 4.75), (0.5, 0, 5.3)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    tube(d, "ne", N, [(0.74, 0.76), (0.64, 0.66)], "gd", ["Neck", "Neck2"])
    tube(d, "nu", [vadd(p, (0.32, 0, -0.1)) for p in N], [(0.5, 0.14), (0.42, 0.14)], "b", ["Neck", "Neck2"])
    d.box("kr", (1.0, 1.08, 0.24), (0.08, 0, 4.34), "bd", "Neck")
    k = dhead(d, (0.65, 0, 5.15), pitch(-6), 1.2, parent="Neck2", jaw_open=18, skull=(0.95, 0.84, 0.64), snout=(1.0, 0.58, 0.34),
              bridge=0.7, taper=0.78, brow=None, eye=1.1, eye_z=0.5, upper=4, lower=3, fang=1.5, main="gd", top="g", lip="bd",
              under="b", cheek=False)
    # Offener Helm: Kalotte, Stirnschiene, Nasensteg, Wangenklappen
    k.box("hl", (0.86, 0.94, 0.26), (0.05, 0, 0.74), "gl")
    k.box("hb", (0.26, 0.96, 0.66), (-0.32, 0, 0.36), "g")
    k.box("hn", (0.62, 0.17, 0.09), (0.78, 0, 0.54), "gl", r=pitch(-22))
    for sd, s in SIDES:
        k.box(f"hs{sd}", (0.56, 0.16, 0.13), (0.34, s * 0.42, 0.63), "bd", r=pitch(-16))
        k.blade(f"vu{sd}", (-0.15, s * 0.47, 0.22), (0.4, s * 0.49, -0.16), 0.4, (0, 1, 0), 0.1, "gl")
        k.horn(f"ho{sd}", (-0.1, s * 0.4, 0.7), (-0.6, s * 0.7, 0.4), 1.25, 0.25, 3, 24, (0, -1, 0), "bd", "b", 0.5)
    for i, (x, z, a, L) in enumerate(((0.2, 0.86, 78, 0.85), (-0.05, 0.86, 105, 1.1), (-0.28, 0.8, 132, 1.25), (-0.4, 0.55, 158, 1.15))):
        v = (math.cos(math.radians(a)), 0, math.sin(math.radians(a)))
        k.blade(f"fb{i}", (x, 0, z - 0.05), (x + v[0] * L, 0, z + v[2] * L), 0.5, (0, 1, 0), 0.2, "p" if i % 2 == 0 else "pd")
    # Flügel, steil hinter dem Rücken aufgestellt
    bat_wing(d, (-0.5, 0.5, 4.1), (-1.15, 1.35, 5.2), (-1.05, 2.1, 6.3), [(-1.5, 4.7, 6.8), (-2.1, 4.2, 4.8), (-1.9, 2.6, 3.4)], (-0.6, 0.45, 3.1),
             bone=0.2, sag=0.26, membrane="p", bone_role="g", finger_role="gd", claw="b")
    # Beine mit Beinschienen
    for sd, s in SIDES:
        stump_leg(d, sd, s, (-0.05, 0.5, 2.3), (0.3, 0.68, 1.25), (-0.15, 0.72, 0.14), 0.72, main="gd", dark="g", nail="b", knee=False)
        d.box(f"bs{sd}", (0.22, 0.6, 0.75), (0.32, 0.7 * s, 0.75), "gl", f"LegLower{sd}", rot=pitch(22))
        blade(d, f"bk{sd}", (0.45, 0.68 * s, 1.15), (0.75, 0.68 * s, 1.7), 0.5, (1, 0, -0.4), 0.16, "bd", f"LegLower{sd}")
        for i, (z, w, r) in enumerate(((4.38, 0.95, "gl"), (4.12, 0.84, "g"))):       # Schulterplatten
            d.box(f"sp{sd}{i}", (w, 0.62 - 0.05 * i, 0.24), (0.02, (1.12 + 0.1 * i) * s, z), r, rot=roll(-20 * s))
        blade(d, f"sd{sd}", (0.1, 1.2 * s, 4.4), (0.1, 1.75 * s, 4.95), 0.46, (0.2, -s, 0.6), 0.18, "bd")
    # Arme: links Schild vor dem Körper, rechts greift die Lanze
    arms = {"L": ((0.05, 1.12, 3.95), (0.25, 1.5, 3.05), (1.1, 1.45, 3.1)), "R": ((0.05, -1.12, 3.95), (-0.25, -1.65, 3.1), (0.6, -1.72, 2.85))}
    for sd, s in SIDES:
        A, E, H = arms[sd]
        d.joint(f"ArmUpper{sd}", "Body", A), d.joint(f"ArmLower{sd}", f"ArmUpper{sd}", E), d.joint(f"Hand{sd}", f"ArmLower{sd}", H)
        d.beam(f"au{sd}", A, E, 0.44, 0.46, "gd", f"ArmUpper{sd}", extend=0.15)
        d.beam(f"al{sd}", E, H, 0.44, 0.46, "g", f"ArmLower{sd}", extend=0.12)
        d.box(f"ah{sd}", (0.4, 0.44, 0.44), H, "gd", f"Hand{sd}")
    # Drachenschild (oben breit, unten spitz), leicht nach aussen gedreht
    d.joint("Shield", "HandL", (1.25, 1.45, 3.1))
    f = Frame((1.42, 1.6, 3.0), yaw(24))
    X = f.dir((1, 0, 0))
    d.box("sa", (0.16, 1.6, 1.25), (0, 0, 0.3), "gl", "Shield", frame=f)
    tri(d, "sb", f.p((0, 0.8, -0.32)), f.p((0, -0.8, -0.32)), f.p((0, 0, -1.55)), 0.16, "gl", "Shield")
    d.box("sc", (0.2, 1.28, 0.95), (0.02, 0, 0.31), "gdd", "Shield", frame=f)
    tri(d, "se", f.p((0.02, 0.64, -0.16)), f.p((0.02, -0.64, -0.16)), f.p((0.02, 0, -1.22)), 0.2, "gdd", "Shield")
    gem(d, "sg", f.p((0.14, 0, 0.1)), f.dir((0, 0, 1)), X, 0.66, 0.12, "am", "Shield")
    for i, (a, b) in enumerate((((0.14, 0.26, 0.2), (0.14, 0.58, 0.72)), ((0.14, -0.26, 0.2), (0.14, -0.58, 0.72)), ((0.14, 0, -0.2), (0.14, 0, -0.95)))):
        blade(d, f"sh{i}", f.p(a), f.p(b), 0.3, X, 0.1, "am", "Shield")                              # Flammenwappen
    # Schwanz: hinten herum nach rechts, wird zur Lanze
    T = [(-0.5, 0, 2.35), (-1.45, -0.15, 1.7), (-2.35, -0.75, 1.6), (-2.5, -1.6, 2.1), (-1.6, -1.98, 2.55), (-0.5, -1.92, 2.72)]
    tj = ["Tail1", "Tail2", "Tail2", "Tail3", "Tail3"]
    for i in range(3):
        d.joint(f"Tail{i + 1}", "Body" if i == 0 else f"Tail{i}", T[(0, 1, 3)[i]])
    tube(d, "ta", T, [(0.8, 0.78), (0.66, 0.64), (0.54, 0.54), (0.46, 0.46), (0.4, 0.4)], "gd", tj)
    for i in range(3):
        q = vadd(vlerp(T[i], T[i + 1], 0.45), (0, 0, 0.3 - 0.03 * i))
        blade(d, f"tz{i}", q, vadd(q, (-0.3, -0.1 * i, 0.5)), 0.42, norm(cross((0, 0, 1), vsub(T[i + 1], T[i]))), 0.15, "bd", tj[i])
    d.joint("Lance", "Tail3", T[-1])
    v = norm((1, 0.0, 0.16))
    p = lambda t: vadd(T[-1], vmul(v, t))  # noqa: E731
    d.beam("la0", p(-0.1), p(1.3), 0.3, 0.3, "bd", "Lance")
    d.beam("la1", p(1.3), p(1.5), 0.95, 0.95, "gl", "Lance")                                          # Handschutz
    for i, (a, b, w) in enumerate(((1.45, 2.4, 0.5), (2.4, 3.3, 0.38), (3.3, 4.1, 0.27))):
        d.beam(f"lb{i}", p(a), p(b), w, w, "gl" if i % 2 else "g", "Lance", extend=0.03)
    d.spike("le", 0.28, 1.1, p(4.05), v, "am", "Lance")
    for i, a in enumerate((90, 210, 330)):                                                              # Flammen um die Spitze
        o = vadd(vmul((0, 1, 0), math.cos(math.radians(a))), vmul((0, 0, 1), math.sin(math.radians(a))))
        blade(d, f"lf{i}", p(4.15), vadd(p(3.3), vmul(o, 0.55)), 0.3, norm(cross(v, o)), 0.09, "am" if i == 0 else "p", "Lance")
    return finish(d, never=("fb", "wm", "wf", "la", "lb", "sa", "sc", "hhl", "hho", "ne", "ta"))

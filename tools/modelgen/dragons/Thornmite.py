"""Thornmite – Hybrid Eis + Tempel, Rare, Grösse 3. Kleiner gepanzerter Dornendrache aus Moos und Eis.

Erkennungsmerkmal: Dornenranke als hoch gebogener Schwanz mit Eisdornen. Käfer-Hauch: kurze weisse Schulterdeckel, darunter
kommen flach ausgebreitete Eisflügel heraus. Geduckt, Hüfte höher als die Schulter. Gelenke: Neck, Wing/WingTip L/R, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.52, 0.70, 0.26),            # g   Moosgrün
    light=(0.62, 0.90, 1.0),       # gl  Eisblau
    dark=(0.30, 0.48, 0.20),       # gd  Ranke
    darker=(0.18, 0.29, 0.16),     # gdd dunkles Moos
    belly=(0.96, 0.99, 1.0),       # b   Reifweiss
    belly_dark=(0.84, 0.76, 0.56), # bd  Tempelstein
    mouth=(0.94, 0.46, 0.52),
    eye=(0.30, 0.95, 1.0),         # am  Eislicht
)


def build():
    d = Dino("Thornmite", PAL, "Armored", 0.46)
    d.joint("Body", "Root", (-0.3, 0, 1.8))
    torso(d, [(-1.6, 0, 2.05), (-0.6, 0, 1.85), (0.65, 0, 1.6), (1.35, 0, 1.95)], [(1.3, 1.2), (1.05, 0.95), (1.6, 1.35), (1.0, 1.0)], n=3, belly="bd", belly2="b")
    # Hals und Kopf
    N = [(1.15, 0, 1.85), (1.8, 0, 2.5), (2.05, 0, 3.15)]
    d.joint("Neck", "Body", N[0])
    tube(d, "ne", N, [(0.95, 0.98), (0.82, 0.84)], "g", "Neck", up=(-1, 0, 0.6))
    for i in range(2):
        f = norm(cross((0, 1, 0), vsub(N[i + 1], N[i])))
        o = vmul(f, 0.5 - 0.08 * i)
        d.beam(f"nb{i}", vadd(N[i], o), vadd(N[i + 1], o), 0.56, 0.14, "b", "Neck", up=f, extend=0.03)
        if i == 0:
            blade(d, f"nz{i}", vadd(vlerp(N[i], N[i + 1], 0.5), vmul(o, -0.8)), vadd(vlerp(N[i], N[i + 1], 0.4), vmul(o, -2.1)), 0.5, (0, 1, 0), 0.16, "gl", "Neck")
    k = dhead(d, (2.2, 0, 2.95), pitch(-6), 1.25, parent="Neck", jaw_open=15, skull=(0.95, 0.94, 0.7), snout=(0.9, 0.62, 0.36), bridge=0.6,
              taper=0.8, nose="flat", brow=14, eye=1.25, eye_z=0.55, round_eye=True, upper=1, lower=0, fang=1.2, top="b", lip="gd", under="b", cheek=False)
    xe = k.a["xe"]
    crystal(d, "nh", k.p((xe - 0.28, 0, 0.3)), k.dir((0.3, 0, 1)), 0.62, 0.24, "gl", "Head", cut=0.7)       # Nasenhorn
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.36, 0.6), (-0.7, s * 0.55, 0.75), 1.25, 0.25, 2, -20, (0, 1, 0), "bd", "gl")
        k.blade(f"oh{sd}", (-0.2, s * 0.42, 0.26), (-0.8, s * 1.0, 0.1), 0.42, (0.3, 0, 1), 0.1, "gd")
        # Schulterdeckel: kurz, gewölbt, weiss mit Eisrücken
        f = Frame((0.72, 0.62 * s, 2.25), rot(yaw(-14 * s), pitch(-14), roll(-34 * s)))
        d.box(f"sa{sd}", (1.15, 0.85, 0.3), (-0.1, 0.12 * s, 0), "b", frame=f)
        d.box(f"sb{sd}", (0.8, 0.55, 0.26), (-0.1, 0.12 * s, 0.17), "gl", frame=f)
        d.box(f"sc{sd}", (0.95, 0.6, 0.28), (-0.1, 0.62 * s, -0.24), "b", frame=f, rot=roll(-42 * s))
    # Eisflügel, flach zur Seite gespannt, Arm = Ranke
    S, E, W = (0.25, 0.5, 2.25), (-0.3, 1.5, 3.45), (0.35, 2.6, 4.2)
    tips = [(-0.5, 5.1, 5.5), (-2.2, 4.9, 3.9), (-2.7, 3.2, 2.6)]
    bat_wing(d, S, E, W, tips, (-1.2, 0.45, 2.3), bone=0.21, th=0.07, sag=0.26, membrane="gl", membrane2="b", bone_role="gd", finger_role="gd", claw="b", inner_sag=0.22)
    for sd, s in SIDES:                                        # Dornen an der Ranke
        for i, (a, b, t) in enumerate(((S, E, 0.6), (E, W, 0.45))):
            d.spike(f"wd{sd}{i}", 0.22, 0.6, mirror(vlerp(a, b, t), s), (0.9, 0.15 * s, 0.35), "b", f"Wing{sd}")
    # Beine: tief und breit
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.25, 0.72, 1.85), (-1.25, 0.95, 1.05), (-1.25, 1.02, 0.14), 0.88, dark="b", nail="gl", toes=2, claw=0.36)
        drake_leg(d, sd, s, (0.75, 0.75, 1.45), (0.75, 1.0, 0.85), (1.0, 1.08, 0.13), 0.78, names=("FrontUpper", "FrontLower", "FrontFoot"), pre="v",
                  dark="b", nail="gl", toes=2, claw=0.36, front=True)
    # Schwanz = Dornenranke, hoch gebogen
    T = smooth([(-1.9, 0, 2.1), (-3.1, 0, 2.0), (-4.1, 0, 2.7), (-4.5, 0, 4.0), (-3.9, 0, 5.2)], 5)
    J = ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3"]
    for i in range(3):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[2 * i])
    tube(d, "ta", T, [(0.9, 0.86), (0.72, 0.68), (0.56, 0.54), (0.42, 0.4), (0.3, 0.3)], "g", J, role2="gd")
    for i in range(1, 5):                                      # Dornen aussen am Bogen, abwechselnd links und rechts
        x = norm(vsub(T[i + 1], T[i - 1]))
        o = norm(cross((0, 1, 0), x))
        o = o if dot(o, vsub(T[i], (-2.6, 0, 4.2))) > 0 else vmul(o, -1)
        if i < 3:
            o = vmul(o, -1)
        d.spike(f"td{i}", 0.36 - 0.03 * i, 0.95 - 0.06 * i, vadd(T[i], vmul(o, 0.12)), vadd(o, (0, 0.55 * (1 if i % 2 else -1), 0)), "gl", J[i])
    v = norm(vsub(T[5], T[4]))
    crystal(d, "te", vadd(T[5], vmul(v, -0.1)), v, 1.5, 0.46, "gl", "Tail3", tip_role="b", cut=0.7)
    for sd, s in SIDES:
        d.spike(f"tf{sd}", 0.26, 0.75, T[5], vadd(v, (0, 0.95 * s, -0.2)), "b", "Tail3")
    weg = {"hshL", "hshR", "hbrt", "hto", "wclL", "wclR"}          # Kleinkram sparen (Rare: schlicht)
    d.parts = [p for p in d.parts if p.name not in weg]
    return finish(d, never=("sa", "sc", "ta", "te"))

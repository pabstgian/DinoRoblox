"""Crevator – Eis-Insel, Epic, Grösse 6. Aufgerichteter Grabdrache mit Kupferflügeln und Schaufelklauen.

Erkennungsmerkmal: breite Schaufelhände mit je vier Eisklauen, seitlich tief gehalten. Dazu dicke Plattenbrust, kurzes
Nasenhorn aus Eis, weit nach hinten geöffnete Kupferflügel und eine Doppelpickel-Schwanzspitze.
Gelenke: ArmUpper, ArmLower, Hand (L/R), Wing/WingTip L/R, Neck, Neck2, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.48, 0.55, 0.74),            # g   Schieferblau
    light=(0.60, 0.92, 1.0),       # gl  Klareis
    dark=(0.31, 0.36, 0.55),       # gd  dunkle Schuppen
    darker=(0.17, 0.20, 0.35),     # gdd
    belly=(0.94, 0.96, 1.0),       # b   Schneeweiss
    belly_dark=(0.96, 0.62, 0.20), # bd  Kupfer
    mouth=(0.95, 0.45, 0.52),
    eye=(0.25, 0.95, 1.0),         # am  Eislicht
)


def build():
    d = Dino("Crevator", PAL, "BigTheropod", 0.86)
    d.joint("Body", "Root", (-0.2, 0, 2.7))
    torso(d, [(-0.85, 0, 2.3), (-0.2, 0, 2.85), (0.4, 0, 3.8), (0.75, 0, 4.75)], [(1.5, 1.4), (1.3, 1.25), (2.05, 1.75), (1.1, 1.15)], n=5, belly=None)
    # Plattenbrust: breite Querplatten, die der Bauchlinie folgen
    for i, (x, z, w, a) in enumerate(((1.22, 4.42, 1.1, -26), (1.3, 3.82, 1.45, -6), (1.02, 3.2, 1.35, 22), (0.62, 2.72, 1.1, 40), (0.15, 2.3, 0.95, 52))):
        d.box(f"bp{i}", (0.32 + 0.03 * (i % 2), w, 0.55), (x, 0, z), "b", rot=pitch(-a))
    N = smooth([(0.65, 0, 4.6), (1.05, 0, 5.4), (1.25, 0, 6.15), (1.9, 0, 6.6)], 4)
    J = ["Neck", "Neck", "Neck2", "Neck2"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    for i, w in enumerate((1.1, 0.96, 0.87, 0.8)):
        a, b = N[i], N[i + 1]
        t = norm(vsub(b, a))
        f = norm(cross((0, 1, 0), t))
        d.beam(f"ne{i}", a, b, w * 0.94, w, "g", J[i], up=(-1, 0, 0.6), extend=0.3 * w)
        d.beam(f"nb{i}", vadd(a, vmul(f, w * 0.53)), vadd(b, vmul(f, w * 0.53)), w * 0.62, 0.16, "b", J[i], up=f)
        p = vadd(vlerp(a, b, 0.5), vmul(f, -w * 0.42))
        blade(d, f"nz{i}", p, vadd(p, vadd(vmul(f, -0.85), vmul(t, -0.4))), 0.56, (0, 1, 0), 0.2, "gl", J[i])
    k = dhead(d, (2.02, 0, 6.35), pitch(-8), 1.45, parent="Neck2", jaw_open=17, skull=(0.95, 0.94, 0.7), snout=(1.05, 0.64, 0.38), bridge=0.7,
              taper=0.8, nose="bump", brow=20, eye=1.1, eye_z=0.55, upper=4, lower=2, tooth=0.14, fang=1.3, cheek=False, lip="bd")
    xe = k.a["xe"]
    k.box("pf", (0.34, 0.36, 0.14), (xe - 0.36, 0, 0.46), "bd")   # kurzes Pickelhorn, nach hinten oben gebogen
    k.horn("pi", (xe - 0.36, 0, 0.48), (0.5, 0, 1), 0.72, 0.25, 2, -20, (0, 1, 0), "gl", "b")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.34, 0.58), (-0.9, s * 0.45, 0.35), 1.75, 0.3, 3, -14, (0, 1, 0), "gdd", "gl")
        k.blade(f"wz{sd}", (-0.1, s * 0.44, 0.2), (-0.8, s * 0.85, 0.05), 0.42, (0.2, 0.4 * s, 1), 0.12, "gd")
    # Eiszacken von den Schultern bis zur Hüfte
    for i, (x, z, L, dx) in enumerate(((-0.05, 5.0, 0.95, -0.7), (-0.4, 4.2, 1.15, -1.0), (-0.8, 3.45, 1.0, -1.3), (-1.2, 2.85, 0.85, -1.2))):
        crystal(d, f"es{i}", (x + 0.1, 0, z - 0.1), (dx, 0, 1), L, 0.42, "gl", "Body", tip_role="b", cut=0.5)
    for sd, s in SIDES:
        # Arme seitlich nach unten, Schaufel zeigt nach vorne unten
        S, E, W = (mirror(p, s) for p in ((0.55, 1.05, 4.1), (0.2, 1.9, 3.15), (1.15, 2.2, 2.55)))
        ju, jl, jh = f"ArmUpper{sd}", f"ArmLower{sd}", f"Hand{sd}"
        d.joint(ju, "Body", S), d.joint(jl, ju, E), d.joint(jh, jl, W)
        d.beam(f"au{sd}", S, E, 0.74, 0.8, "g", ju, extend=0.3)
        d.beam(f"al{sd}", E, W, 0.6, 0.64, "g", jl, extend=0.3)
        blade(d, f"ae{sd}", vadd(E, (0.1, 0, 0)), vadd(E, (-0.75, 0.25 * s, 0.2)), 0.45, (0, 1, 0), 0.2, "gl", jl)
        v = norm(mirror((0.9, 0.12, -0.45), s))
        n = norm(mirror((0.35, -0.55, 0.8), s))
        n = norm(vsub(n, vmul(v, dot(n, v))))
        u = cross(n, v)
        hf = Frame(vadd(W, vmul(v, 0.32)), cols(u, n, v), (1.25, 1.1, 1.25))
        d.box(f"hp{sd}", (1.05, 0.34, 0.66), (0, 0, 0.05), "g", jh, frame=hf)
        d.box(f"hq{sd}", (0.7, 0.38, 0.86), (0, 0, 0), "gd", jh, frame=hf)
        d.box(f"hb{sd}", (1.12, 0.42, 0.15), (0, 0, 0.36), "bd", jh, frame=hf)
        for i in range(4):
            q = i - 1.5
            a = math.radians(11 * q)
            b = hf.p((q * 0.27, 0, 0.42))
            w = hf.dir((math.sin(a), 0, math.cos(a)))
            blade(d, f"hs{sd}{i}", b, vadd(b, vmul(w, 1.2 - 0.12 * abs(q))), 0.4, n, 0.24, "gl" if i % 2 else "b", jh)
        drake_leg(d, sd, s, (-0.75, 0.8, 2.35), (-0.45, 1.05, 1.4), (-0.15, 1.1, 0.18), 1.12, foot=1.2, claw=0.28, dark="gdd", nail="gl")
    # Kupferflügel: an der Schulter, weit nach hinten aufgeschlagen
    bat_wing(d, (0.15, 0.8, 4.65), (-0.95, 1.95, 6.0), (-0.75, 3.3, 7.3), [(-2.3, 5.9, 8.4), (-3.7, 5.9, 6.2), (-3.9, 4.1, 4.2)], (-1.25, 0.6, 3.0),
             bone=0.27, th=0.08, sag=0.24, inner_sag=0.22, membrane="bd", bone_role="gd", finger_role="gdd", claw="gl")
    # langer Schwanz mit Doppelpickel
    T = smooth([(-0.95, 0, 2.2), (-2.1, 0, 1.45), (-3.4, 0, 0.85), (-4.7, 0, 0.85), (-5.7, 0, 1.6)], 6)
    J = ["Tail1", "Tail1", "Tail2", "Tail3", "Tail3", "Tail4"]
    for i, a in enumerate((0, 2, 3, 5)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[a])
    Q = (1.2, 0.98, 0.8, 0.64, 0.5, 0.38)
    tube(d, "ta", T, [(w, w) for w in Q], "g", J)
    for i in range(5):
        blade(d, f"tz{i}", vadd(vlerp(T[i], T[i + 1], 0.75), (0, 0, Q[i] * 0.4)), vadd(vlerp(T[i], T[i + 1], 0.2), (-0.1, 0, Q[i] * 0.4 + 0.75 - 0.06 * i)), 0.55, (0, 1, 0), 0.2, "gl", J[i])
    e, v = T[-1], norm(vsub(T[6], T[5]))
    o = norm(cross(v, (0, 1, 0)))
    o = o if o[2] > 0 else vmul(o, -1)
    d.beam("tf", vadd(e, vmul(v, -0.25)), vadd(e, vmul(v, 0.2)), 0.5, 0.5, "bd", "Tail4")
    blade(d, "tp", vadd(e, vmul(o, 0.1)), vadd(e, vadd(vmul(o, 1.35), vmul(v, 0.35))), 0.5, (0, 1, 0), 0.22, "gl", "Tail4")
    blade(d, "tq", vadd(e, vmul(o, -0.1)), vadd(e, vadd(vmul(o, -1.35), vmul(v, 0.35))), 0.5, (0, 1, 0), 0.22, "gl", "Tail4")
    blade(d, "tr", e, vadd(e, vmul(v, 0.8)), 0.36, (0, 1, 0), 0.2, "b", "Tail4")
    return finish(d, never=("hs", "hpi", "hho", "tp", "tq"))

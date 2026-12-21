"""Glaciakhan – Eis-Insel, Secret, Grösse 10. Frostkaiser: vorne aufgerichteter Drache, hinten langer Haischwanz.

Erkennungsmerkmal: U-förmiger Umriss: vorne der Kaiser mit waagrecht vorgestrecktem Dreizack, hinten steigt der Haileib
mit riesiger Sichelflosse wieder hoch; vier Eisflügel, Eiskrone als Strahlenfächer, gefrorener Mantel.
Gelenke zusätzlich: Trident (an HandR), HandL/HandR, Wing/WingTip (grosse Flügel), Wing2/WingTip2 (untere Segel), Tail1..5.
"""
from dragons._bausteine import *

PAL = palette(
    (0.88, 0.94, 1.0),             # g   Schneeweiss
    light=(0.58, 0.88, 1.0),       # gl  Eisblau
    dark=(0.36, 0.60, 0.92),       # gd  Gletscherblau
    darker=(0.13, 0.22, 0.52),     # gdd Tiefblau
    belly=(1.0, 0.86, 0.50),       # b   Kaisergold
    belly_dark=(0.24, 0.34, 0.80), # bd  Königsblau (Mantel)
    mouth=(0.75, 0.40, 0.72),
    eye=(0.25, 0.98, 1.0),         # am  Leuchteis
)


def build():
    d = Dino("Glaciakhan", PAL, "BigTheropod", 0.8)
    d.joint("Body", "Root", (0, 0, 2.4))
    # Rumpf steigt aus dem Haileib auf
    d.box("pel", (1.5, 1.6, 1.2), (0.0, 0, 2.15), "g", rot=pitch(20))
    d.box("abd", (1.05, 1.3, 1.2), (0.12, 0, 3.05), "g", rot=pitch(-4))
    d.box("che", (1.4, 2.2, 1.3), (0.15, 0, 4.15), "g", rot=pitch(-8))
    d.box("chb", (1.2, 1.6, 0.5), (0.05, 0, 4.8), "gl")
    fr = Frame((0.15, 0, 4.15), pitch(-8))
    for sd, s in SIDES:
        d.box(f"bp{sd}", (0.18, 0.84, 0.66), (0.7, 0.46 * s, 0.14), "gl", frame=fr, rot=yaw(10 * s))
        d.box(f"ab{sd}", (0.14, 0.48, 0.8), (0.62, 0.27 * s, 3.1), "gl")
    gem(d, "hz", fr.p((0.86, 0, 0.0)), (0, 0, 1), (1, 0, 0), 0.62, 0.18, "b")
    gem(d, "hy", fr.p((0.95, 0, 0.0)), (0, 0, 1), (1, 0, 0), 0.38, 0.18, "am")
    d.box("gu", (1.3, 1.55, 0.26), (0.1, 0, 2.62), "b")
    # gefrorener Mantel: Eiskragen und Umhang mit Eiszapfen
    mane(d, "kg", (0.05, 0, 4.85), (0.35, 0, 1), (-1, 0, 0.35), 0.75, 1.25, 9, 0.95, ("gl", "g"), "Body", back=0.35, th=0.24, stretch=0.85)
    for i in (1, 2, 3):
        y = (i - 2) * 0.85
        a, m = (-0.55, y * 0.85, 4.65), (-1.15 + 0.1 * abs(i - 2), y * 1.35, 3.0)
        plate(d, f"um{i}", a, m, 0.95, 0.14, (-1, 0, 0.3), "bd")
        blade(d, f"uz{i}", vlerp(a, m, 0.97), (-1.55 + 0.15 * abs(i - 2), y * 1.6, 1.95 + 0.2 * abs(i - 2)), 0.92, (-1, 0, 0.3), 0.14,
              "bd" if i % 2 else "gd")
    # Hals und Kopf
    N = [(0.3, 0, 4.85), (0.65, 0, 5.45), (1.0, 0, 5.8)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    tube(d, "ne", N, [(0.85, 0.85), (0.7, 0.7)], "gd", ["Neck", "Neck2"], up=(1, 0, 0))
    k = dhead(d, (1.15, 0, 5.65), pitch(-6), 1.2, parent="Neck2", jaw_open=14, skull=(0.95, 0.9, 0.66), snout=(1.15, 0.6, 0.35),
              bridge=0.7, taper=0.74, brow=22, eye=1.1, upper=5, lower=3, tooth=0.15, fang=1.3, top="gd", lip="gdd", jaw=(0.94, 0.2),
              cheek=False)
    k.box("cr", (0.96, 1.0, 0.18), (0.08, 0, 0.72), "b")            # Eiskrone: Strahlenfächer
    k.box("cg", (0.1, 0.24, 0.24), (0.58, 0, 0.72), "am", r=roll(45))
    for i in range(7):
        a = math.radians(-66 + 22 * i)
        o = (-0.28, math.sin(a), math.cos(a))
        L = (0.85, 1.05, 1.3, 1.65, 1.3, 1.05, 0.85)[i]
        k.blade(f"kr{i}", (-0.05, math.sin(a) * 0.36, 0.55 + 0.2 * math.cos(a)), (-0.05 + o[0] * L, o[1] * (0.3 + L), 0.6 + o[2] * L), 0.34,
                (1, 0, 0.28), 0.16, "am" if i % 2 else "gl")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.2, s * 0.4, 0.32), (-0.9, s * 0.6, -0.05), 1.05, 0.24, 2, 20 * s, (0, 0, -1), "gdd", "gl")
    k.blade("bart", (1.0, 0, -0.18), (0.78, 0, -1.05), 0.36, (0, 1, 0), 0.16, "gl", jaw=True)
    # Arme: rechts stösst der Dreizack nach vorne, links befehlende Klaue
    for sd, s, S, E, W in (("L", 1, (0.15, 1.3, 4.45), (0.2, 2.2, 3.7), (1.2, 2.15, 4.15)),
                           ("R", -1, (0.15, -1.3, 4.45), (-0.05, -2.2, 3.6), (1.0, -2.05, 3.25))):
        ju, jl, jh = f"ArmUpper{sd}", f"ArmLower{sd}", f"Hand{sd}"
        d.joint(ju, "Body", S), d.joint(jl, ju, E), d.joint(jh, jl, W)
        d.box(f"sp{sd}", (1.05, 0.8, 0.4), (0.1, 1.45 * s, 4.75), "bd", rot=roll(-18 * s))
        d.box(f"sq{sd}", (1.12, 0.16, 0.46), (0.1, 1.82 * s, 4.6), "b", rot=roll(-18 * s))
        d.beam(f"au{sd}", S, E, 0.62, 0.66, "g", ju, extend=0.2)
        d.beam(f"al{sd}", E, W, 0.54, 0.58, "g", jl, extend=0.15)
        d.beam(f"ac{sd}", vlerp(E, W, 0.45), vlerp(E, W, 0.82), 0.68, 0.72, "gd", jl)
        blade(d, f"ae{sd}", E, vadd(E, (-0.95, 0.15 * s, 0.4)), 0.5, (0, 1, 0), 0.14, "gl", jl)       # Armflosse
        d.box(f"ha{sd}", (0.5, 0.5, 0.5), vadd(W, (0.1, 0, 0)), "gd", jh)
        for i in range(3):
            v = (1, (i - 1) * 0.35, 0.35) if s > 0 else (0.5, 1, 0.1)
            q = vadd(W, (0.3, (i - 1) * 0.17, 0.1)) if s > 0 else vadd(W, (0.18 * (i - 1) + 0.1, 0.18, 0.12))
            d.spike(f"fi{sd}{i}", 0.17, 0.5 if s > 0 else 0.3, q, v, "gdd", jh)
    H = (1.1, -2.05, 3.25)
    v = norm((0.9, 0.0, 0.34))
    u = norm(cross((0, 1, 0), v))
    u = vmul(u, -1) if u[2] < 0 else u
    d.joint("Trident", "HandR", H)
    d.beam("ts", vadd(H, vmul(v, -2.5)), vadd(H, vmul(v, 2.6)), 0.2, 0.2, "b", "Trident")
    for i, t in enumerate((0.8,)):
        d.beam(f"tr{i}", vadd(H, vmul(v, t)), vadd(H, vmul(v, t + 0.16)), 0.32, 0.32, "gdd", "Trident")
    d.spike("tu", 0.3, 0.6, vadd(H, vmul(v, -2.45)), vmul(v, -1), "gl", "Trident")
    B = vadd(H, vmul(v, 2.55))
    d.box("tq", (0.42, 0.42, 0.42), B, "am", "Trident", rot=rot(pitch(45), roll(45)))
    d.beam("tb", vadd(B, vmul(u, 0.75)), vadd(B, vmul(u, -0.75)), 0.24, 0.24, "b", "Trident", up=v)
    for i, (o, L) in enumerate(((0.0, 1.9), (0.72, 1.45), (-0.72, 1.45))):
        a = vadd(B, vmul(u, o))
        m = vadd(a, vmul(v, L * 0.5))
        plate(d, f"tp{i}", a, m, 0.26, 0.18, (0, 1, 0), "gl", "Trident")
        blade(d, f"tt{i}", m, vadd(a, vmul(v, L)), 0.5, (0, 1, 0), 0.2, "am" if i == 0 else "gl", "Trident")
    # Eisflügel: grosses Paar hoch aufgestellt, zweites Paar als Segel darunter
    bat_wing(d, (-0.5, 0.6, 4.6), (-1.3, 1.6, 5.8), (-1.7, 2.6, 7.0), [(-3.2, 3.9, 8.6), (-4.0, 4.0, 6.7), (-3.7, 3.0, 5.0)],
             (-1.0, 0.6, 3.9), bone=0.2, sag=0.34, membrane="gl", membrane2="gl", bone_role="gd", finger_role="gd", claw="am", th=0.08)
    for sd, s in SIDES:
        S, W, A, B2, Q = (mirror(p, s) for p in ((-0.55, 0.7, 3.7), (-1.1, 2.4, 3.9), (-2.2, 4.4, 3.8), (-2.6, 3.0, 2.6), (-1.0, 0.8, 2.7)))
        jw, jt = f"Wing2{sd}", f"WingTip2{sd}"
        d.joint(jw, "Body", S), d.joint(jt, jw, W)
        d.beam(f"za{sd}", S, W, 0.24, 0.24, "gd", jw, extend=0.12)
        d.beam(f"zb{sd}", W, A, 0.15, 0.15, "gd", jt, extend=0.1)
        d.beam(f"zc{sd}", W, B2, 0.12, 0.12, "gd", jt, extend=0.05)
        tri(d, f"zd{sd}", W, A, B2, 0.08, "gd", jt)
        tri(d, f"ze{sd}", W, B2, Q, 0.08, "gl", jw)
        tri(d, f"zf{sd}", W, Q, S, 0.08, "gl", jw)
    # zwei starke Vorderbeine tragen den Kaiser
    for sd, s in SIDES:
        stump_leg(d, sd, s, (0.2, 0.75, 2.0), (0.6, 1.0, 1.2), (0.3, 1.05, 0.17), 0.95, dark="gd", nail="gdd", foot=1.15, claw=0.32)
    # Haileib: dick, dann im Bogen hoch zur Sichelflosse
    T = smooth([(-0.4, 0, 2.05), (-2.0, 0, 1.35), (-3.7, 0, 1.0), (-5.3, 0, 1.4), (-6.5, 0, 2.6), (-7.1, 0, 4.1)], 7)
    J = ["Tail1", "Tail1", "Tail2", "Tail3", "Tail3", "Tail4", "Tail5"]
    for nm, par, i in (("Tail1", "Body", 0), ("Tail2", "Tail1", 2), ("Tail3", "Tail2", 3), ("Tail4", "Tail3", 5), ("Tail5", "Tail4", 6)):
        d.joint(nm, par, T[i])
    for i, w in enumerate((1.6, 1.65, 1.45, 1.2, 0.92, 0.68, 0.48)):
        a, b = T[i], T[i + 1]
        z = norm(cross(norm(vsub(b, a)), (0, -1, 0)))
        z = vmul(z, -1) if z[2] < 0 or (abs(z[2]) < 0.5 and z[0] > 0) else z
        o = vmul(z, w * 0.2)
        d.beam(f"ha{i}", vadd(a, o), vadd(b, o), w * 0.96, w * 0.62, "gd", J[i], up=z, extend=w * 0.3)       # dunkler Rücken
        o = vmul(z, -w * 0.22)
        d.beam(f"hb{i}", vadd(a, o), vadd(b, o), w * 0.8, w * 0.5, "g", J[i], up=z, extend=w * 0.26)       # heller Bauch
    for i, (t, h, w) in enumerate(((2, 1.7, 1.5), (4, 0.75, 0.7))):                                     # Rückenflossen
        q = vlerp(T[t], T[t + 1], 0.4)
        r = (0.6, 0.35)[i]
        blade(d, f"rf{i}", vadd(q, (0.15, 0, r - 0.1)), vadd(q, (-0.75 * h * 0.8, 0, r + h)), w, (0, 1, 0), 0.24, "gdd", J[t])
    for sd, s in SIDES:                                          # Kiemen und Brustflossen
        for i in range(2):
            x = -1.35 - 0.3 * i
            d.beam(f"ki{sd}{i}", (x, s * 0.8, 1.95 - 0.14 * i), (x - 0.08, s * 0.82, 1.35 - 0.12 * i), 0.1, 0.12, "am", "Tail1", up=(1, 0, 0))
        a = (-2.9, s * 0.6, 0.95)
        blade(d, f"bf{sd}", a, (-3.9, s * 2.3, 0.45), 1.0, (0.1, 0, 1), 0.14, "gd", "Tail2")
    e, vv = T[-1], norm(vsub(T[-1], T[-2]))
    for i, (tip, r) in enumerate((((-2.2, 0, 2.3), "gdd"), ((1.5, 0, 1.9), "gdd"))):                      # Sichelflosse
        tri(d, f"sf{i}", vadd(e, vmul(vv, -1.0)), vadd(e, vmul(vv, 0.55)), vadd(e, tip), 0.24, r, "Tail5")
    return finish(d, never=("hkr", "hcr", "ts", "tb", "tp", "wcl", "wmc"))

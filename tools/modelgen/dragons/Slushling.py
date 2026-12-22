"""Slushling – Hybrid Frostling + Cindercub, Common. Drachenbaby mitten im Hüpfer, Vorderpfoten hoch, runder Bauch.

Erkennungsmerkmal: dicker Kragen aus schmelzendem Schnee, der in Zapfen über den runden Bauch tropft. Ein Eiszapfenhorn links, ein
Kohlehorn rechts, kohlegraue Beine mit Glutpfoten, Flämmchen in einer Eistüte am Schwanz, Flügel oben weiss und unten glutrot.
Gelenke: Neck, Wing/WingTip, ArmUpper/ArmLower, Leg*, Tail1, Tail2, Flame.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.97, 0.90),             # g   Cremeweiss
    light=(0.55, 0.88, 1.0),       # gl  Eis
    dark=(0.36, 0.33, 0.40),       # gd  Kohle
    darker=(0.20, 0.17, 0.24),     # gdd dunkle Kohle
    belly=(1.0, 0.84, 0.62),       # b   Bauch Aprikose
    belly_dark=(1.0, 0.30, 0.14),  # bd  Glutrot
    mouth=(1.0, 0.48, 0.50),
    teeth=(1.0, 1.0, 1.0),         # w   Schnee
    eye=(1.0, 0.60, 0.10),         # am  Glut
)


def eyes(d, k, W, e=1.6, z=0.4):
    """Grosse Kinderaugen um die vordere Schädelkante, mit Glanzpunkt."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.36 * e, 0.24 * e, 0.34 * e), (x + 0.02 - 0.18 * e, s * (y + 0.02 - 0.12 * e), z), "gdd")
        k.box(f"av{sd}", (0.28 * e, 0.19 * e, 0.27 * e), (x + 0.045 - 0.14 * e, s * (y + 0.045 - 0.095 * e), z), "am")
        k.box(f"aw{sd}", (0.17 * e, 0.12 * e, 0.24 * e), (x + 0.065 - 0.085 * e, s * (y + 0.07 - 0.06 * e), z), "k")
        k.box(f"ax{sd}", (0.07 * e, 0.07 * e, 0.07 * e), (x + 0.08 - 0.05 * e, s * (y + 0.085 - 0.04 * e), z + 0.07 * e), "w")


def pyra(d, name, base, v, w, h, role, j):
    """Echte vierseitige Pyramide aus 4 Eck-Keilen."""
    R0 = rot_to_dir(v)
    for i in range(4):
        d.add(f"{name}{i}", "pyramid", (w / 2, w / 2, h), vadd(base, vmul(norm(v), h / 2)), mmul(R0, yaw(90 * i)), role, j)


def build():
    d = Dino("Slushling", PAL, "Raptor", 0.56)
    d.joint("Body", "Root", (-0.1, 0, 2.3))
    C = (-0.1, 0, 2.35)
    ball(d, "ku", C, 1.2, "g", stretch=(1.0, 0.98, 1.08), rot=pitch(-20))
    # runder Bauch
    d.box("ba", (0.42, 0.92, 1.62), (0.98, 0, 2.05), "b", rot=pitch(-10))
    d.box("bb", (0.4, 1.5, 0.98), (0.95, 0, 2.05), "b", rot=pitch(-10))
    # Hals und Kopf
    d.joint("Neck", "Body", (0.25, 0, 3.3))
    d.beam("ha", (0.1, 0, 3.0), (0.5, 0, 4.2), 1.15, 1.1, "g", "Neck")
    k = dhead(d, (0.65, 0, 4.1), pitch(-6), 1.62, jaw_open=24, skull=(0.95, 0.96, 0.78), snout=(0.72, 0.58, 0.36), bridge=0.6, taper=0.8, nose="bump",
              brow=None, eye=1.0, upper=1, lower=0, fang=1.0, cheek=False, top="g", lip="gd", under="b")
    d.remove(lambda p: p.name in ("hroof", "hju", "hbrt"))
    for p in d.parts:
        if p.name == "hno":
            p.role = "gd"
    eyes(d, k, 0.96, 1.5, 0.42)
    # Eiszapfenhorn links, Kohlehorn rechts
    a = k.p((-0.1, 0.32, 0.72))
    v = k.dir((-0.45, 0.42, 1.0))
    crystal(d, "ze", a, v, 1.75, 0.46, "gl", "Head", tip_role="w", spin=20, cut=0.5)
    k.horn("ko", (-0.1, -0.32, 0.72), (-0.35, -0.5, 1.0), 0.95, 0.31, 2, -14, (0, 1, 0), "gd", "bd")
    # Schneekragen: runde Wulst, darunter Tropfzapfen
    N, up = (0.22, 0, 3.32), norm((0.3, 0, 1))
    X = norm(cross((0, 1, 0), up))
    for i in range(8):
        g = math.radians(45 * i)
        o = vadd(vmul(X, math.cos(g)), (0, math.sin(g), 0))
        t = norm(cross(up, o))
        nn = norm(vadd(o, vmul(up, 0.42)))
        c = vadd(N, vmul(o, 1.12))
        dn = norm(vsub(vmul(nn, dot(nn, up)), up))
        L = (1.3, 1.2, 1.35, 1.1, 1.0, 1.1, 1.35, 1.2)[i]
        blade(d, f"sz{i}", vadd(c, vmul(up, -0.02)), vadd(vadd(c, vmul(o, 0.2)), vmul(dn, L)), 1.0, nn, 0.24, "w" if i % 2 == 0 else "gl", "Neck")
        d.add(f"sw{i}", "box", (1.06, 0.5, 0.5 + 0.03 * (i % 2)), vadd(c, vmul(o, -0.02)), cols(t, o, up), "w", "Neck")
    # Flügel: obere Hälfte weiss, untere glutrot
    S, W = (-0.45, 0.8, 3.2), (-0.8, 2.35, 5.0)
    T1, T2, T3 = (-2.5, 3.35, 4.95), (-2.6, 2.6, 3.4), (-1.9, 1.25, 2.6)
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        M = lambda p: mirror(p, s)  # noqa: E731
        d.joint(jw, "Body", M(S)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(vadd(S, (0.1, -0.3, -0.25))), M(W), 0.3, 0.3, "gd", jw, extend=0.1)
        d.spike(f"wc{sd}", 0.2, 0.42, M(W), M((0.2, 0.25, 1)), "gd", jt)
        d.beam(f"wf{sd}", M(W), M(T2), 0.17, 0.17, "gd", jt, extend=0.05)
        tri(d, f"wm{sd}", M(W), M(T1), M(T2), 0.13, "w", jt)
        tri(d, f"wn{sd}", M(vlerp(S, W, 0.9)), M(T2), M(T3), 0.11, "bd", jw)
        tri(d, f"wo{sd}", M(vlerp(S, W, 0.9)), M(T3), M(S), 0.09, "bd", jw)
    # Vorderpfoten hoch
    for sd, s in SIDES:
        A, B, F = ((0.5, 0.85, 2.85), (1.35, 1.4, 2.55), (1.75, 1.5, 3.35)) if s > 0 else ((0.5, 0.85, 2.85), (1.4, 1.4, 2.35), (2.0, 1.45, 2.95))
        A, B, F = (mirror(p, s) for p in (A, B, F))
        d.joint(f"ArmUpper{sd}", "Body", A), d.joint(f"ArmLower{sd}", f"ArmUpper{sd}", B)
        d.beam(f"aa{sd}", A, B, 0.5, 0.54, "gd", f"ArmUpper{sd}", extend=0.16)
        d.beam(f"ab{sd}", B, F, 0.44, 0.46, "gd", f"ArmLower{sd}", extend=0.14)
        v = norm(vsub(F, B))
        d.beam(f"ac{sd}", F, vadd(F, vmul(v, 0.4)), 0.62, 0.54, "am", f"ArmLower{sd}")
        for i in (-1, 1):
            d.spike(f"ad{sd}{i + 1}", 0.2, 0.36, vadd(F, vadd(vmul(v, 0.34), (0.05, 0.16 * i, 0))), vadd(v, (0.2, 0.1 * i, 0)), "gdd", f"ArmLower{sd}")
    # Hinterbeine: links gestreckt auf den Zehen, rechts nach hinten weggekickt
    for sd, s in SIDES:
        if s > 0:
            H, K, A, F, fd = (-0.3, 0.8, 2.0), (-0.25, 0.98, 1.35), (-0.75, 1.0, 0.85), (-0.55, 1.0, 0.3), (1, 0, -0.12)
        else:
            H, K, A, F, fd = (-0.3, -0.8, 2.0), (-0.5, -0.98, 1.3), (-1.35, -1.0, 1.05), (-1.95, -1.0, 0.95), (-0.35, 0, -1)
        fd = norm(fd)
        ju, jl, jf = f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
        d.box(f"la{sd}", (1.1, 0.7, 1.1), vlerp(H, K, 0.3), "gd", ju, rot=pitch(20))
        d.beam(f"lb{sd}", vlerp(K, H, 0.3), A, 0.52, 0.6, "gd", jl, extend=0.1)
        d.beam(f"lc{sd}", A, F, 0.44, 0.46, "gd", jf, extend=0.14)
        up = norm(cross(fd, (0, 1, 0)))
        d.beam(f"ld{sd}", vadd(F, vmul(fd, -0.2)), vadd(F, vmul(fd, 0.62)), 0.68, 0.34, "am", jf, up=up)
        for i in (-1, 1):
            d.spike(f"le{sd}{i + 1}", 0.2, 0.36, vadd(F, vadd(vmul(fd, 0.56), (0, 0.18 * i, 0))), vadd(fd, (0, 0.1 * i, 0)), "gdd", jf)
    # Eiszacken auf dem Rücken
    for i, (x, z, L) in enumerate(((-1.02, 2.95, 0.75), (-1.3, 2.25, 0.62))):
        blade(d, f"rz{i}", (x + 0.15, 0, z), (x - L * 0.8, 0, z + L * 0.55), 0.7, (0, 1, 0), 0.24, "gl")
    # Schwanz mit Eistüte und Flämmchen
    P = bez((-1.0, 0, 1.75), (-1.9, 0, 1.15), (-2.75, 0, 1.5), (-2.95, 0, 2.5), 4)
    d.joint("Tail1", "Body", P[0]), d.joint("Tail2", "Tail1", P[2])
    for i in range(4):
        w = 0.78 - 0.13 * i
        d.beam(f"ta{i}", P[i], P[i + 1], w, w, "g", "Tail1" if i < 2 else "Tail2", extend=0.14)
    e = P[4]
    v = norm((-0.12, 0, 1))
    pyra(d, "tu", vadd(e, vmul(v, 0.95)), vmul(v, -1), 1.05, 1.25, "gl", "Tail2")
    d.add("tr", "box", (1.12, 1.12, 0.24), vadd(e, vmul(v, 1.0)), rot_to_dir(v), "w", "Tail2")
    d.joint("Flame", "Tail2", vadd(e, vmul(v, 1.1)))
    f = vadd(e, vmul(v, 1.05))
    for i, (y, x, L, r) in enumerate(((0, 0.0, 1.35, "am"), (1, 0.0, 1.15, "bd"))):
        blade(d, f"fl{i}", f, vadd(f, vmul(v, L)), 0.84 - 0.16 * i, (0, 1, 0) if i == 0 else (1, 0, 0.12), 0.34, r, "Flame")
    return finish(d, neon_names=("fl", "wn", "wo"), never=("ku", "hau", "hsk", "hsn", "sw", "sz", "wm", "wn", "wo", "tu", "l", "a"))

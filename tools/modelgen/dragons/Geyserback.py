"""Geyserback – Hybrid Fumadrake + Rimeboar (Feuer + Eis), Epic, Grösse 6. Bulliger Rammdrache, Kopf tief, hoher Buckel.

Erkennungsmerkmal: drei gestufte Sinterbecken mit aquablauem Wasser auf dem Buckel, aus jedem schiesst heisses Wasser mit Dampfwolke (statt der
Kamine des Fumadrake). Seitliche Hauer vom Rimeboar, Nasenhöcker, kurze breite Lederflügel mit weissem Kalkrand, Kalkkeule.
Gelenke: Neck, Neck2, Wing/WingTip, Leg*/Front*, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.96, 0.68, 0.24),            # g   Ocker
    light=(1.0, 0.82, 0.46),       # gl  heller Ocker
    dark=(0.74, 0.40, 0.14),       # gd  Lederbraun
    darker=(0.40, 0.20, 0.10),     # gdd Dunkelbraun
    belly=(1.0, 0.98, 0.94),       # b   Kalkweiss
    belly_dark=(0.86, 0.80, 0.70), # bd  Kalk Schatten
    mouth=(0.92, 0.36, 0.38),
    eye=(0.24, 0.92, 0.95),        # am  Aquablau
)


def eyes(d, k, W, e=1.2, z=0.36, ring="gdd"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.075 * e, s * (y + 0.065 - 0.045 * e), z), "k")


def becken(d, i, c, r, h, tilt=0.0):
    """Sechseckiges Sinterbecken: weisser Rand, dunklerer Fuss, leuchtendes Wasser, Dampfsäule."""
    for t in range(3):
        R0 = yaw(60 * t + 30)
        w = 2 * r * math.tan(math.radians(30))
        d.box(f"be{i}{t}", (2 * r, w, h + 0.02 * t), c, "b", rot=R0)
        d.box(f"bw{i}{t}", (2 * r * 0.78, w * 0.78, h + 0.1 + 0.02 * t), vadd(c, (0, 0, 0.02)), "am", rot=R0)


def build():
    d = Dino("Geyserback", PAL, "Ceratopsian", 0.77)
    d.joint("Body", "Root", (-0.2, 0, 3.0))
    torso(d, [(-2.7, 0, 2.55), (-1.3, 0, 3.1), (0.2, 0, 3.55), (1.5, 0, 3.0), (2.3, 0, 2.7)], [(1.7, 1.5), (2.3, 2.2), (2.6, 2.7), (2.1, 2.1), (1.5, 1.5)], n=5, belly="b", keel=0.2)
    # Hals kurz und dick nach vorne, Kopf tief wie ein Rammbock
    N = [(2.0, 0, 2.85), (2.9, 0, 2.95), (3.6, 0, 2.75)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    for i, (w, h) in enumerate(((1.45, 1.5), (1.2, 1.25))):
        d.beam(f"ne{i}", N[i], N[i + 1], w, h, "g", ("Neck", "Neck2")[i], extend=0.4)
        d.beam(f"nb{i}", vadd(N[i], (0, 0, -h * 0.5)), vadd(N[i + 1], (0, 0, -h * 0.5)), w * 0.62, 0.18, "b", ("Neck", "Neck2")[i])
    k = dhead(d, (3.75, 0, 2.35), pitch(-10), 1.62, parent="Neck2", jaw_open=12, skull=(0.95, 1.0, 0.72), snout=(1.0, 0.68, 0.4), bridge=0.65, taper=0.82,
              nose="bump", brow=20, eye=1.1, upper=2, lower=0, fang=0, cheek=False, top="gd", lip="b", under="b", jaw=(0.95, 0.22))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "hsktop"))
    eyes(d, k, 1.0, 1.15, 0.4)
    k.box("st", (0.62, 0.86, 0.22), (0.12, 0, 0.75), "gd", r=pitch(-6))                      # Stirnplatte zum Rammen
    xe = k.a["xe"]
    k.blade("nh", (xe - 0.3, 0, 0.42), (xe - 0.12, 0, 1.12), 0.55, (0, 1, 0), 0.3, "b")      # Nasenhöcker
    k.blade("ni", (xe - 0.75, 0, 0.48), (xe - 0.68, 0, 0.86), 0.4, (0, 1, 0), 0.26, "b")
    for sd, s in SIDES:                                          # zwei Hauer seitlich, weiter Bogen
        A = smooth([(0.72, s * 0.34, -0.02), (0.85, s * 0.8, -0.12), (1.3, s * 1.02, 0.08), (1.72, s * 0.95, 0.62)], 3)
        for i in range(3):
            q = (0.3 - 0.05 * i) * 1.62
            d.beam(f"ha{sd}{i}", k.p(A[i]), k.p(A[i + 1]), q, q, "b", "Head", extend=0.12)
        blade(d, f"hs{sd}", k.p(A[3]), k.p((1.72, s * 0.85, 1.08)), 0.32, k.dir((0, 1, 0)), 0.3, "b", "Head")
        k.blade(f"oh{sd}", (-0.12, s * 0.46, 0.5), (-0.85, s * 0.95, 0.55), 0.46, (0.3, 0, 1), 0.14, "gl")
    # Sinterbecken in drei Stufen
    B = (((0.25, 0, 5.3), 1.0, 0.85), ((-1.15, 0.22, 4.55), 0.98, 0.8), ((-2.45, -0.18, 3.75), 0.88, 0.75))
    for i, (c, r, h) in enumerate(B):
        becken(d, i, c, r, h)
        L = (2.1, 1.7, 1.35)[i]
        b = vadd(c, (0, 0, h / 2))
        e = vadd(b, (-0.12 * L, 0, L))
        d.beam(f"da{i}", b, vlerp(b, e, 0.7), 0.34 * r, 0.34 * r, "am", "Body", up=(1, 0, 0))
        ball(d, f"db{i}", vlerp(b, e, 0.82), 0.6 * r, "b", stretch=(1.1, 1.1, 0.85), rot=yaw(20 * i), simple=True)       # Dampfwolke
        d.box(f"dc{i}", (0.62 * r,) * 3, vadd(e, (-0.32 * r, 0, 0.42 * r)), "b", rot=rot(roll(45), pitch(35)))
    # breite kurze Lederflügel mit Kalkrand
    Sh, E, W, Ro = (1.35, 0.95, 3.85), (0.95, 2.0, 4.75), (1.35, 3.1, 5.35), (-0.5, 1.1, 2.9)
    T = [(0.75, 5.1, 6.7), (-1.1, 5.2, 4.6), (-1.9, 3.7, 2.8)]
    sag, isag = 0.2, 0.22
    bat_wing(d, Sh, E, W, T, Ro, bone=0.26, th=0.1, sag=sag, membrane="gd", bone_role="g", finger_role="gdd", claw="b", inner_sag=isag)
    M = [T[0], vlerp(vlerp(T[0], T[1], 0.5), W, sag), T[1], vlerp(vlerp(T[1], T[2], 0.5), W, sag), T[2], vlerp(vlerp(T[2], Ro, 0.5), E, isag), Ro]
    for sd, s in SIDES:
        for i in range(4):
            d.beam(f"wr{sd}{i}", mirror(M[i], s), mirror(M[i + 1], s), 0.26, 0.26, "b", f"WingTip{sd}" if i < 4 else f"Wing{sd}", extend=0.12)
    drake_legs4(d, -1.9, 1.35, 0.95, 2.3, 1.2, toes=2, claw=0.32, dark="gdd", nail="b", foot=1.05)
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)
    # Schwanz mit Kalkkeule
    T = smooth([(-3.0, 0, 2.5), (-4.1, 0, 2.0), (-5.2, 0, 2.1), (-6.0, 0, 2.9)], 4)
    J = ["Tail1", "Tail1", "Tail2", "Tail3"]
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2]), d.joint("Tail3", "Tail2", T[3])
    for i, w in enumerate((1.25, 1.0, 0.8, 0.64)):
        d.beam(f"ta{i}", T[i], T[i + 1], w, w, "g", J[i], extend=0.25 * w)
    v = norm(vsub(T[4], T[3]))
    c = vadd(T[4], vmul(v, 0.55))
    ball(d, "ke", c, 0.74, "b", "Tail3", rot=rot_x_to_dir(v), simple=True)
    d.add("kr", "box", (0.3, 0.95, 0.95), vadd(T[4], vmul(v, -0.2)), rot_x_to_dir(v), "bd", "Tail3")
    return finish(d, neon_names=("db", "dc"), never=("be", "bw", "da", "db", "dc", "wm", "wr", "ta", "ne", "ke", "ha", "tr", "tk"))

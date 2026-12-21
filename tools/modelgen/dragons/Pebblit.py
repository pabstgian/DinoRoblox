"""Pebblit – Tempel-Insel, Common, Grösse 2. Gedrungener Gleiter mit einem Rückenkamm aus Pflastersteinen.

Erkennungsmerkmal: grosse runde Kiesel in einer Reihe vom Nacken bis zur Kieselkeule am Schwanz. Breite, flach ausgebreitete
Terrakotta-Flügel, spitze Steinhörner, breiter Schädel. Tief geduckt, startbereit.
"""
from dragons._bausteine import *

PAL = palette(
    (0.95, 0.60, 0.35),            # g   Terrakotta hell (Haut)
    light=(0.86, 0.86, 0.81),      # gl  Kiesel hell
    dark=(0.60, 0.63, 0.66),       # gd  Kiesel mittel
    darker=(0.74, 0.38, 0.24),     # gdd Terrakotta dunkel
    belly=(1.0, 0.89, 0.68),       # b   Sand
    belly_dark=(0.45, 0.66, 0.32), # bd  Moos
    mouth=(0.93, 0.48, 0.48),
    eye=(0.35, 0.95, 0.80),        # am  Jadegrün
)


def stone(d, name, c, n, size, role, j="Body"):
    """Kiesel hochkant auf der Mittellinie: zwei gekreuzte Quader (Achteck von der Seite). n = Richtung nach aussen."""
    z = norm(n)
    R0 = cols(cross((0, 1, 0), z), (0, 1, 0), z)
    a, b, h = size
    d.add(name + "a", "box", (a, b, h * 0.66), c, R0, role, j)
    d.add(name + "b", "box", (a * 0.66, b * 0.96, h), c, R0, role, j)


def wing(d, S, E, W, tips, root, bone, th, sag, roles, arm="g", fin="gd", claw=None, inner=None, names=("Wing", "WingTip"), pre="w"):
    """Schlichter Flughautflügel (weniger Teile als bat_wing). inner = Bogen hinten am Körper (None = gerade Kante)."""
    for sd, s in SIDES:
        a, e, w, r = (mirror(p, s) for p in (S, E, W, root))
        T = [mirror(p, s) for p in tips]
        jw, jt = names[0] + sd, names[1] + sd
        d.joint(jw, "Body", a), d.joint(jt, jw, w)
        d.beam(f"{pre}up{sd}", a, e, bone * 1.5, bone * 1.5, arm, jw, extend=bone)
        d.beam(f"{pre}fo{sd}", e, w, bone * 1.2, bone * 1.2, arm, jw, extend=bone * 1.1)
        if claw:
            v = norm(vsub(w, e))
            d.spike(f"{pre}cl{sd}", bone * 1.1, bone * 3.2, vadd(w, vmul(v, bone * 0.2)), vadd(v, (0.6, 0, 0.3)), claw, jt)
        for i, t in enumerate(T):
            d.beam(f"{pre}fi{sd}{i}", w, t, bone * 0.75, bone * 0.75, fin, jt, extend=0.04)
        F = []
        for i in range(len(T) - 1):
            m = vlerp(vlerp(T[i], T[i + 1], 0.5), w, sag)
            F += [(w, T[i], m, roles[i % len(roles)], jt), (w, m, T[i + 1], roles[i % len(roles)], jt)]
        q, l = roles[(len(T) - 1) % len(roles)], T[-1]
        F.append((w, l, e, q, jw))
        if inner is None:
            F.append((e, l, r, q, jw))
        else:
            m = vlerp(vlerp(l, r, 0.5), e, inner)
            F += [(e, l, m, q, jw), (e, m, r, q, jw)]
        F.append((e, r, a, q, jw))
        for i, (p1, p2, p3, c, j) in enumerate(F):
            tri(d, f"{pre}m{sd}{i}", p1, p2, p3, th, c, j)


def claws(d, w, n=2, role="w", feet=("Foot", "FrontFoot")):
    """Kurze Krallen direkt an den Füssen (drake_leg mit toes=0), spart die Zehenteile."""
    for p in [p for p in d.parts if p.name[1:3] == "fo" and p.joint[:-1] in feet]:
        for i in range(n):
            y = (i / (n - 1) - 0.5) * p.size[1] * 0.62
            d.spike(f"{p.name}c{i}", w * 0.34, w * 0.62, vadd(p.pos, (p.size[0] * 0.46, y, -0.02)), (1, 0.5 * y / w, -0.2), role, p.joint)


def slim(d, *names):
    """Unsichtbare oder winzige Kopfteile weglassen (Common bleibt schlicht)."""
    d.remove(lambda p: p.name.startswith(names))


def build():
    d = Dino("Pebblit", PAL, "Armored", 0.6)
    d.joint("Body", "Root", (-0.2, 0, 1.2))
    torso(d, [(-1.25, 0, 1.12), (-0.5, 0, 1.05), (0.4, 0, 1.2), (1.0, 0, 1.5)], [(1.1, 0.92), (0.95, 0.8), (1.38, 1.14), (1.0, 0.92)], n=4, keel=0.13)
    # Hals nach vorne, Kopf über dem Rücken
    N = [(0.9, 0, 1.45), (1.45, 0, 1.8), (1.75, 0, 2.3)]
    d.joint("Neck", "Body", N[0])
    tube(d, "ne", N, [(0.76, 0.74), (0.64, 0.64)], "g", "Neck")
    d.beam("nb", (1.35, 0, 1.38), (1.85, 0, 1.78), 0.46, 0.13, "b", "Neck", up=(0.7, 0, -0.7), extend=0.1)
    # Steinkamm: Nacken, Schulter, Rücken, Hüfte, Schwanz
    for i, (x, z, a, nx, j) in enumerate(((1.22, 2.22, 0.56, -0.75, "Neck"), (0.62, 2.06, 0.8, -0.35, "Body"), (-0.2, 1.86, 0.92, 0.0, "Body"),
                                          (-1.05, 1.78, 0.82, 0.1, "Body"))):
        stone(d, f"sk{i}", (x, 0, z), (nx, 0, 1), (a, 0.4 + 0.12 * (a > 0.6), a * 0.95), "gl" if i % 2 else "gd", j)
    k = dhead(d, (1.85, 0, 2.15), pitch(-3), 1.03, parent="Neck", jaw_open=13, skull=(0.86, 1.04, 0.68), snout=(0.72, 0.7, 0.34),
              bridge=0.8, taper=0.74, nose="bump", brow=6, eye=1.25, eye_x=0.22, eye_z=0.46, round_eye=True, socket="gdd", top="gdd",
              upper=2, lower=0, tooth=0.12, fang=1.4, jaw=(0.94, 0.17), cheek=False)
    for sd, s in SIDES:                                        # spitze Steinhörner: nach aussen, dann hoch
        k.horn(f"ho{sd}", (-0.12, s * 0.42, 0.6), (-0.45, s * 0.8, 0.35), 1.0, 0.25, 2, 34 * s, (1, 0, 0), role="gl", tip_role="gd", taper=0.6)
        k.blade(f"oh{sd}", (-0.2, s * 0.46, 0.3), (-0.8, s * 0.85, 0.2), 0.36, (0.3, 0, 1), 0.1, "gdd")
    # breite Gleitflügel
    wing(d, (0.72, 0.55, 1.65), (0.5, 1.3, 2.45), (0.95, 2.15, 3.15), [(0.2, 3.9, 3.75), (-1.1, 3.3, 2.7)], (-0.45, 0.5, 1.4),
         0.18, 0.07, 0.22, ("bd", "b"), "gdd", "gdd", "gl", 0.22)
    drake_legs4(d, -1.1, 0.5, 0.56, 1.2, 0.62, toes=0, stance=1.22, dark="gdd")
    claws(d, 0.62, 2, "gl")
    # Schwanz mit Kieselkeule
    T = smooth([(-1.45, 0, 1.1), (-2.2, 0, 0.8), (-3.0, 0, 0.8), (-3.75, 0, 1.3)], 4)
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2])
    tube(d, "ta", T, [(0.76, 0.7), (0.6, 0.54), (0.46, 0.42), (0.34, 0.34)], "g", ["Tail1", "Tail1", "Tail2", "Tail2"])
    for i, t in enumerate((0, 1)):
        q = vlerp(T[t], T[t + 1], 0.55)
        stone(d, f"sk{i + 4}", vadd(q, (0, 0, 0.34 - 0.08 * i)), (0.25, 0, 1), (0.66 - 0.14 * i, 0.42 - 0.06 * i, 0.64 - 0.14 * i), "gl" if i else "gd", "Tail1")
    e = vadd(T[4], (-0.12, 0, 0.1))
    stone(d, "ke", e, (0.7, 0, 1), (0.8, 0.62, 0.78), "gl", "Tail2")
    d.spike("kd", 0.3, 0.42, vadd(e, (-0.26, 0, 0.18)), (-1, 0, 0.7), "gd", "Tail2")
    slim(d, "hjb", "hroof", "hju")
    return finish(d, never=("sk", "ke"))

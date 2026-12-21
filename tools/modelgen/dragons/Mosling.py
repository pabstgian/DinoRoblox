"""Mosling – Tempel-Insel, Common, Grösse 2. Moos-Drachenbaby mit zwei grossen Blattflügeln.

Erkennungsmerkmal: Flügel wie zwei grosse Seerosenblätter (Arm und Finger sind die Zweige und Blattadern), Mooskamm vom Nacken bis zur Hüfte, Moosflecken an den Schenkeln,
Farnwedel am Schwanz. Steht stolz auf vier Beinen, Kopf hoch, grosse Augen.
"""
from dragons._bausteine import *

PAL = palette(
    (0.60, 0.80, 0.42),            # g   Hellgrün
    light=(0.82, 0.93, 0.50),      # gl  Blatt hell
    dark=(0.28, 0.54, 0.26),       # gd  Moos
    darker=(0.36, 0.25, 0.17),     # gdd Zweigbraun
    belly=(0.98, 0.94, 0.76),      # b   Creme
    belly_dark=(0.56, 0.78, 0.30), # bd  Blatt mittel
    mouth=(0.93, 0.50, 0.52),
    eye=(1.0, 0.80, 0.30),
)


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
    d = Dino("Mosling", PAL, "Ceratopsian", 0.62)
    d.joint("Body", "Root", (-0.2, 0, 1.4))
    torso(d, [(-1.1, 0, 1.2), (-0.45, 0, 1.28), (0.3, 0, 1.45), (0.75, 0, 1.85)], [(1.0, 0.95), (0.92, 0.88), (1.2, 1.2), (0.92, 0.9)], n=4, keel=0.14)
    # kurzer Hals, Moosbüschel im Nacken
    N = [(0.62, 0, 1.75), (1.0, 0, 2.25), (1.15, 0, 2.8)]
    d.joint("Neck", "Body", N[0])
    tube(d, "ne", N, [(0.72, 0.74), (0.6, 0.62)], "g", "Neck")
    for i, (x, z, w) in enumerate(((0.92, 2.75, 0.62), (0.5, 2.2, 0.7))):
        blade(d, f"mm{i}", (x, 0, z), (x - 0.72, 0, z + 0.3), w, (0, 1, 0), 0.24, "gd", "Neck")
    k = dhead(d, (1.2, 0, 2.75), pitch(-4), 1.2, parent="Neck", jaw_open=12, skull=(0.84, 0.94, 0.74), snout=(0.74, 0.56, 0.32),
              bridge=0.75, taper=0.72, nose="flat", brow=None, eye=1.35, eye_x=0.22, eye_z=0.5, round_eye=True, upper=2, lower=0,
              tooth=0.1, fang=1.3, jaw=(0.94, 0.15), cheek=False, top="gd", socket="gdd")
    k.blade("nh", (0.98, 0, 0.28), (1.02, 0, 0.62), 0.24, (0, 1, 0), 0.14, "gdd")                     # kleines Nasenhorn
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.26, 0.68), (-0.8, s * 0.3, 0.75), 0.95, 0.21, 2, -22, (0, 1, 0), role="gdd", tip_role="b")
        k.blade(f"oh{sd}", (-0.1, s * 0.4, 0.42), (-0.6, s * 1.0, 0.5), 0.44, (0.3, 0, 1), 0.1, "gl")
    # Rückenkamm aus Moosblättern
    for i, (x, z, L) in enumerate(((-0.35, 1.75, 0.6), (-1.0, 1.65, 0.6))):
        blade(d, f"rz{i}", (x, 0, z - 0.12), (x - 0.42, 0, z + L), 0.6, (0, 1, 0), 0.2, "gd")
    # Blattflügel: Hautrand nach aussen gewölbt = Blattlappen
    wing(d, (0.35, 0.5, 1.95), (0.0, 1.05, 2.75), (0.2, 1.65, 3.4), [(-0.35, 2.75, 4.25), (-1.55, 2.95, 3.35), (-1.6, 2.0, 2.3)],
         (-0.7, 0.42, 1.65), 0.16, 0.07, -0.16, ("gl", "bd"), "gdd", "gd")
    drake_legs4(d, -0.95, 0.42, 0.46, 1.25, 0.58, toes=0, scale="gd")
    claws(d, 0.58)
    # Schwanz: schwungvoll nach oben, Farnwedel
    T = smooth([(-1.3, 0, 1.2), (-2.1, 0, 0.85), (-2.95, 0, 0.95), (-3.55, 0, 1.55)], 4)
    J = ["Tail1", "Tail1", "Tail2", "Tail2"]
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2])
    tube(d, "ta", T, [(0.72, 0.68), (0.54, 0.5), (0.38, 0.36), (0.26, 0.26)], "g", J)
    for i, (y, L) in enumerate(((0, 1.15), (0.75, 0.95), (-0.75, 0.95))):
        v = norm((-0.75, y * 0.55, 0.8 - 0.7 * abs(y) * (y > 0) + 0.5 * (y < 0)))
        blade(d, f"fa{i}", vadd(T[4], vmul(v, -0.14)), vadd(T[4], vmul(v, L)), 0.5, norm((0.5, 0.8 if y <= 0 else -0.8, 0.4)), 0.12, "gd" if i else "gl", "Tail2")
    slim(d, "vsc", "hbrt", "hjb", "hroof", "hju", "hutL0", "hutR0")
    return finish(d, never=("wfi",))

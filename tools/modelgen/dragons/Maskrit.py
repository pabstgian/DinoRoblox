"""Maskrit – Tempel-Insel, Common, Grösse 3. Flinker Drache auf zwei Beinen mit bemalter Holzmaske.

Erkennungsmerkmal: eine kleine Holzmaske sitzt wie ein Helm über Stirn und Schnauze (gelber Nasenstreifen, rote Brauen, drei Federn
im Nacken), die eigenen Augen schauen durch. Türkise Flughautflügel, lange Greifarme, Pfeilschwanz.
Gelenk: Mask (an Head) = die ganze Maske (klappt herunter, wächst bei der Grusel-Maske).
"""
from dragons._bausteine import *

PAL = palette(
    (0.42, 0.78, 0.44),            # g   Frischgrün
    light=(1.0, 0.78, 0.26),       # gl  Sonnengelb (Bemalung, Federn)
    dark=(0.82, 0.52, 0.27),       # gd  Holz
    darker=(0.44, 0.25, 0.15),     # gdd dunkles Holz
    belly=(0.99, 0.95, 0.82),      # b   Creme, weisse Farbe
    belly_dark=(0.12, 0.64, 0.64), # bd  Türkis (Flughaut, Zacken)
    mouth=(0.93, 0.32, 0.28),      # p   Rot (Bemalung, Feder)
    mouth_dark=(0.58, 0.15, 0.17),
    eye=(1.0, 0.80, 0.28),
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
    d = Dino("Maskrit", PAL, "Raptor", 0.72)
    d.joint("Body", "Root", (-0.3, 0, 1.8))
    torso(d, [(-0.95, 0, 1.5), (-0.4, 0, 1.72), (0.25, 0, 2.15), (0.55, 0, 2.7)], [(0.9, 0.9), (0.76, 0.76), (1.02, 1.08), (0.76, 0.78)], n=4, keel=0.13)
    # S-Hals
    N = smooth([(0.45, 0, 2.55), (0.75, 0, 3.05), (0.8, 0, 3.55), (1.1, 0, 3.95)], 3)
    d.joint("Neck", "Body", N[0])
    tube(d, "ne", N, [(0.58, 0.6), (0.5, 0.52), (0.46, 0.48)], "g", "Neck")
    d.beam("nb", vadd(N[0], (0.36, 0, 0.0)), vadd(N[1], (0.28, 0, 0)), 0.38, 0.12, "b", "Neck", up=(1, 0, 0), extend=0.1)
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-0.55, 0.42, 1.55), (-0.45, 0.52, 0.95), (-0.3, 0.55, 0.12), 0.68, toes=0, dark="g", foot=1.15)
        A, B, H = (0.42, 0.5 * s, 2.1), (0.4, 0.78 * s, 1.6), (0.95, 0.72 * s, 1.45)                # lange Greifarme
        d.joint(f"ArmUpper{sd}", "Body", A)
        d.beam(f"ar{sd}", A, B, 0.27, 0.27, "g", f"ArmUpper{sd}", extend=0.15)
        d.beam(f"as{sd}", B, H, 0.22, 0.22, "g", f"ArmUpper{sd}", extend=0.12)
        for i in range(2):
            d.spike(f"hc{sd}{i}", 0.13, 0.3, vadd(H, (0.02, (i - 0.5) * 0.16, 0)), (1, 0, -0.5), "w", f"ArmUpper{sd}")
    claws(d, 0.68, 2)
    # Flügel halb offen: hohes Handgelenk, Finger hängen wie ein Umhang nach aussen
    wing(d, (0.15, 0.42, 2.5), (-0.45, 1.1, 3.0), (-0.3, 1.85, 4.05), [(-1.0, 3.55, 3.9), (-2.05, 2.75, 2.4)],
         (-0.75, 0.36, 1.9), 0.17, 0.06, 0.24, ("bd",), "g", "g", "b", 0.3)
    # Schwanz mit Pfeilspitze und Zacken
    P = smooth([(-1.1, 0, 1.45), (-2.0, 0, 1.05), (-2.95, 0, 0.95), (-3.8, 0, 1.5)], 4)
    d.joint("Tail1", "Body", P[0]), d.joint("Tail2", "Tail1", P[2])
    tube(d, "ta", P, [(0.64, 0.62), (0.48, 0.46), (0.34, 0.33), (0.23, 0.23)], "g", ["Tail1", "Tail1", "Tail2", "Tail2"])
    for i, (x, z, j) in enumerate(((-0.15, 2.32, "Body"), (-0.95, 1.92, "Body"), (-1.75, 1.4, "Tail1"))):
        blade(d, f"tz{i}", (x + 0.1, 0, z - 0.15), (x - 0.35, 0, z + 0.42), 0.46, (0, 1, 0), 0.13, "bd", j)
    v = norm(vsub(P[4], P[3]))
    blade(d, "te", vadd(P[4], vmul(v, -0.1)), vadd(P[4], vmul(v, 0.8)), 0.8, norm((-v[2], 0.8, v[0])), 0.13, "gl", "Tail2")
    # Kopf: schmale Schnauze, die Maske liegt wie ein Stirnhelm darauf
    k = dhead(d, vadd(N[3], (0.05, 0, -0.18)), pitch(4), 1.12, parent="Neck", jaw_open=15, skull=(0.88, 0.88, 0.68), snout=(0.92, 0.52, 0.3),
              bridge=0.62, taper=0.7, nose="flat", brow=None, eye=1.15, eye_x=0.24, eye_z=0.5, round_eye=True, socket="gdd", upper=3,
              lower=2, tooth=0.11, fang=1.4, top="g", jaw=(0.94, 0.16), cheek=False)
    d.joint("Mask", "Head", k.p((-0.1, 0, 0.7)))
    n0 = len(d.parts)
    k.box("ma", (0.62, 0.98, 0.12), (0.18, 0, 0.72), "gd", r=pitch(8))                      # Stirnplatte
    k.box("mb", (0.68, 0.56, 0.1), (0.8, 0, 0.49), "gd", r=pitch(-33))                      # Nasenrücken
    k.box("mc", (0.98, 0.17, 0.09), (0.62, 0, 0.64), "gl", r=pitch(-26))                    # gelber Nasenstreifen
    k.box("md", (0.14, 1.06, 0.16), (-0.12, 0, 0.8), "gdd")                                 # Rand oben
    for sd, s in SIDES:
        k.box(f"me{sd}", (0.2, 0.08, 0.74), (-0.06, s * 0.47, 0.4), "gd")                   # Seitenteil hinter dem Auge
        k.blade(f"mf{sd}", (0.3, s * 0.4, 0.83), (0.86, s * 0.22, 0.6), 0.26, (0.35, 0, 1), 0.09, "p")   # rote Brauen
        k.horn(f"ho{sd}", (-0.22, s * 0.3, 0.62), (-0.85, s * 0.42, 0.42), 1.15, 0.2, 2, 24, (0, 1, 0), role="b", tip_role="b")
    for i, (a, L) in enumerate(((0, 1.0), (26, 0.85), (-26, 0.85))):                          # Federbusch
        y = math.sin(math.radians(a))
        feather(d, f"fe{i}", k.p((-0.14, y * 0.6, 0.76)), k.dir((-0.8, y, 0.85)), k.dir((0.85, 0, 0.8)), L, 0.32, 0.09,
                ("p", "gl", "bd")[i], "b" if i == 0 else "p", "Mask", body=0.6)
    for p in d.parts[n0:]:
        if p.name.startswith("hm") and p.name[:3] not in ("ho",):
            p.joint = "Mask"
    slim(d, "hjb", "hsh", "hroof", "hju", "hsktop", "hbrt", "hutL0", "hutR0", "hltL1", "hltR1")
    return finish(d, never=("hm", "fe"))

"""Slithik – Tempel-Insel, Common, Grösse 3. Kleiner Lindwurm: Schlangenleib, zwei Klauenarme, grosse Augenflügel.

Erkennungsmerkmal: aufgerichteter Schlangenleib mit weit geöffneten Schwingen, auf denen je ein leuchtendes Augenmuster sitzt
(früher das Muster der Kobrahaube); im Nacken bleibt ein kleiner Zackenkragen.
Gelenke: Wing/WingTip, ArmUpper, HoodL/HoodR = Kragenhälften (Kragenblitz: klappen auf und zu), Tail1..3, Neck, Neck2.
"""
from dragons._bausteine import *

PAL = palette(
    (0.92, 0.38, 0.27),            # g   Koralle/Terrakotta
    light=(1.0, 0.74, 0.30),       # gl  Flughaut-Gold
    dark=(0.68, 0.22, 0.20),       # gd  Dunkelrot
    darker=(0.36, 0.11, 0.16),     # gdd Weinrot
    belly=(1.0, 0.91, 0.70),       # b   Creme
    belly_dark=(0.13, 0.66, 0.58), # bd  Jadetürkis
    mouth=(0.95, 0.55, 0.55),
    eye=(0.45, 1.0, 0.75),         # am  leuchtendes Mint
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


def slim(d, *names):
    """Unsichtbare oder winzige Kopfteile weglassen (Common bleibt schlicht)."""
    d.remove(lambda p: p.name.startswith(names))


def build():
    d = Dino("Slithik", PAL, "Other", 0.69)
    P = smooth([(-3.7, 1.75, 1.65), (-3.45, 1.35, 0.65), (-2.6, 0.35, 0.3), (-1.4, -0.7, 0.3), (-0.2, -0.85, 0.3), (0.6, -0.15, 0.34), (0.1, 0.7, 0.5),
                (-0.65, 0.5, 0.85), (-0.65, 0.05, 1.4), (-0.3, 0, 2.15), (0.1, 0, 2.85), (0.3, 0, 3.45), (0.75, 0, 3.95)], 15)

    def size(u):
        if u < 0.62:
            w = 0.2 + 0.4 * min(1, u / 0.45)
            return w, w * 0.95
        t = math.exp(-((u - 0.81) / 0.085) ** 2)               # Brust, Taille darunter, Hals darüber
        return 0.52 + 0.34 * t, 0.54 + 0.34 * t
    S = serpent(d, P, size, body=(0.6, 0.87), tails=3, necks=2, ring=None, fin="gl", fin_h=0.6, extend=0.45)
    d.remove(lambda p: p.name.startswith("su") and int(p.name[2:]) < 10)      # Bauch liegt auf, unsichtbar
    d.remove(lambda p: p.name.startswith("sf") and p.name[2:-1] in ("0", "2", "3", "4", "5", "6", "7", "8", "9", "10", "14"))      # Kamm nur auf Schwanz und Rücken
    for i in (4, 5, 6, 7):                                     # Schuppenflecken aussen auf der Schlinge
        q = S[i]
        gem(d, f"ra{i}", q["at"](0, -q["w"] * 0.5, 0.02), q["x"], q["y"], 0.44, 0.1, "gl", q["j"])
    v = norm(vsub(P[0], P[1]))
    blade(d, "te", vadd(P[0], vmul(v, -0.1)), vadd(P[0], vmul(v, 0.95)), 0.62, S[0]["y"], 0.13, "gl", S[0]["j"])     # Klingenspitze
    # Flügel
    W = (0.0, 1.75, 3.7)
    tips = [(-0.55, 3.2, 4.75), (-1.25, 3.75, 3.4), (-1.35, 2.75, 2.1)]
    wing(d, (-0.1, 0.36, 2.6), (-0.5, 1.05, 3.05), W, tips, (-0.65, 0.3, 1.75), 0.17, 0.06, 0.22, ("gl",), "g", "gd", "b")
    n = norm(cross(vsub(tips[0], W), vsub(tips[1], W)))
    c = vlerp(W, vlerp(tips[0], tips[1], 0.5), 0.5)
    for sd, s in SIDES:
        for i, (sz, r) in enumerate(((0.96, "gdd"), (0.7, "bd"), (0.38, "am"))):   # Augenmuster, von beiden Seiten sichtbar
            gem(d, f"au{sd}{i}", mirror(c, s), mirror(vsub(c, W), s), mirror(n, s), sz, 0.1 + 0.05 * i, r, f"WingTip{sd}")
        # Klauenarme
        A, B, H = (0.0, 0.42 * s, 2.35), (0.05, 0.75 * s, 1.8), (0.62, 0.62 * s, 1.55)
        jn = f"ArmUpper{sd}"
        d.joint(jn, "Body", A)
        d.beam(f"ar{sd}", A, B, 0.3, 0.32, "g", jn, extend=0.15)
        d.beam(f"as{sd}", B, H, 0.23, 0.23, "g", jn, extend=0.12)
        for i in range(2):
            d.spike(f"hc{sd}{i}", 0.15, 0.38, vadd(H, (0.0, (i - 0.5) * 0.16, 0)), (1, (i - 0.5) * 0.4, -0.55), "w", jn)
        # kleiner Zackenkragen hinter dem Kopf
        jn = f"Hood{sd}"
        q = P[-1]
        d.joint(jn, S[-1]["j"], vadd(q, (-0.1, 0.2 * s, 0)))
        for i, (y, z, L) in enumerate(((0.85, 0.55, 0.95), (0.95, -0.35, 0.9))):
            v = norm((-0.75, y * s, z))
            a = vadd(q, (-0.1, 0.12 * s, 0.05))
            blade(d, f"kr{sd}{i}", a, vadd(a, vmul(v, L + 0.15)), 0.5, (1, 0.45 * s, 0.2), 0.1, "gl" if i == 0 else "gd", jn)
    # Kopf: flache Natternschnauze mit Brauen
    k = dhead(d, vadd(P[-1], (0.1, 0, -0.12)), pitch(-6), 1.12, parent=S[-1]["j"], jaw_open=17, skull=(0.88, 0.86, 0.58), snout=(0.86, 0.56, 0.28),
              bridge=0.8, taper=0.72, nose="bump", brow=14, eye=1.2, eye_x=0.22, eye_z=0.52, round_eye=True, upper=3, lower=1, tooth=0.12,
              fang=1.9, jaw=(0.92, 0.15), cheek=False, top="gd", socket="gdd")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.26, 0.54), (-0.95, s * 0.22, 0.35), 1.15, 0.2, 2, 20, (0, 1, 0), role="b", tip_role="b")
    slim(d, "hjb", "hbrt", "hroof", "hju", "hutL0", "hutR0")
    return finish(d, never=("wfi", "sf"))

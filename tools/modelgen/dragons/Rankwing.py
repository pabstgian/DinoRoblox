"""Rankwing – Tempel-Insel, Rare, Grösse 3. Schlanker Flugdrache mit vier Blattflügeln.

Erkennungsmerkmal: grosses vorderes Flügelpaar mit Arm, Fingern und spitzen Blatthäuten, dahinter ein kleineres zweites Paar an der
Hüfte; langer Hals mit Blattkamm und ein Rankenschwanz, der sich zur Spirale rollt.
Gelenke: Wing/WingTip = vorderes Paar, WingB/WingBTip = hinteres Paar, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.32, 0.78, 0.50),            # g   Libellengrün
    light=(0.76, 0.95, 0.30),      # gl  Blatt hell
    dark=(0.14, 0.52, 0.38),       # gd  Ranke
    darker=(0.08, 0.27, 0.24),     # gdd
    belly=(0.98, 0.93, 0.60),      # b   Hellgelb
    belly_dark=(0.54, 0.84, 0.24), # bd  Blatt dunkel
    mouth=(0.95, 0.45, 0.62),      # p   Blütenrosa
    eye=(1.0, 0.36, 0.55),         # am  Blütenauge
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
    d = Dino("Rankwing", PAL, "Pterosaur", 0.52)
    # gestreckter Rumpf: tiefe Brust, schmale Taille, Hüfte
    d.joint("Body", "Root", (0, 0, 2.7))
    torso(d, [(-1.6, 0, 2.5), (-0.75, 0, 2.5), (0.35, 0, 2.75), (1.0, 0, 3.05)], [(0.74, 0.7), (0.62, 0.58), (0.98, 1.08), (0.56, 0.56)], n=4, keel=0.13)
    # Rankenschwanz mit Spirale
    P = [(-1.75, 0, 2.5), (-2.4, 0, 2.36), (-3.05, 0, 2.18), (-3.7, 0, 2.14)]
    c, r0 = (-4.0, 2.93), 0.86
    for i in range(1, 8):
        a = math.radians(-65 - 50 * i)
        r = r0 * (1 - 0.1 * i)
        P.append((c[0] + r * math.cos(a), 0.0, c[1] + r * math.sin(a)))
    J = ["Tail1", "Tail1", "Tail2"] + ["Tail3"] * 4 + ["Tail4"] * 3
    for i, t in enumerate((0, 2, 3, 7)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", P[t])
    for i in range(len(P) - 1):
        w = 0.56 - 0.07 * i if i < 3 else 0.36 - 0.022 * (i - 3)
        d.beam(f"ta{i}", P[i], P[i + 1], w, w, "g" if i % 2 == 0 else "gd", J[i], extend=w * 0.45, up=(0, 1, 0))
    for i, s in enumerate((1, -1)):                            # Blättchen an der Ranke
        v = norm((-0.75, s * 0.85, 0.3))
        a = P[2]
        blade(d, f"bl{i}", vadd(a, vmul(v, 0.05)), vadd(a, vmul(v, 1.0)), 0.44, (0.3, 0, 1), 0.08, "gl", J[2])
    d.box("bu", (0.36, 0.36, 0.36), P[-1], "p", "Tail4", rot=rot(roll(45), pitch(35)))        # Knospe
    # langer S-Hals mit Blattkamm
    N = [(0.9, 0, 3.0), (1.5, 0, 3.25), (1.9, 0, 3.75), (2.1, 0, 4.35)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    tube(d, "ne", N, [(0.54, 0.54), (0.46, 0.46), (0.4, 0.4)], "g", ["Neck", "Neck2", "Neck2"])
    for i in range(3):
        q = vlerp(N[i], N[i + 1], 0.5)
        x = norm(vsub(N[i + 1], N[i]))
        z = (-x[2], 0, x[0])
        j = "Neck" if i == 0 else "Neck2"
        d.add(f"nb{i}", "box", (0.52, 0.32, 0.1), vadd(q, vmul(z, -0.26 + 0.03 * i)), cols(x, (0, 1, 0), z), "b", j)
        a = vadd(q, vmul(z, 0.14))
        blade(d, f"nz{i}", a, vadd(a, vadd(vmul(z, 0.55), vmul(x, -0.45))), 0.42, (0, 1, 0), 0.11, "gl", j)
    for i, (x, z) in enumerate(((-0.6, 2.78),)):
        blade(d, f"nz{i + 3}", (x, 0, z - 0.1), (x - 0.45, 0, z + 0.45), 0.48, (0, 1, 0), 0.11, "gl")
    k = dhead(d, (2.2, 0, 4.2), pitch(-8), 1.15, parent="Neck2", jaw_open=15, skull=(0.86, 0.7, 0.56), snout=(0.95, 0.44, 0.28),
              bridge=0.7, taper=0.68, nose="bump", brow=16, eye=1.1, eye_x=0.2, eye_z=0.52, upper=3, lower=2, tooth=0.11, fang=1.3, lip="gd",
              cheek=False)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.22, 0.52), (-0.9, s * 0.3, 0.55), 1.3, 0.18, 2, -28, (0, 1, 0), "gd", "gl")
        k.blade(f"oh{sd}", (-0.15, s * 0.32, 0.25), (-0.95, s * 0.72, 0.12), 0.36, (0, s, 0.8), 0.08, "gl")
    # vorderes Flügelpaar an der Schulter, hinteres an der Hüfte
    wing(d, (0.6, 0.4, 3.1), (0.25, 1.2, 4.05), (0.8, 2.15, 4.85), [(-0.05, 4.4, 6.3), (-1.3, 4.3, 5.0), (-1.4, 3.0, 3.85)], (-0.35, 0.32, 2.8),
         0.18, 0.06, 0.12, ("gl", "bd"), "gd", "gd", "b")
    wing(d, (-1.15, 0.32, 2.65), (-1.5, 1.0, 2.95), (-1.35, 1.75, 3.15), [(-2.55, 3.35, 3.4), (-3.1, 2.3, 2.45)], (-1.8, 0.3, 2.5),
         0.14, 0.06, 0.12, ("bd", "gl"), "gd", "gd", names=("WingB", "WingBTip"), pre="u")
    # Drachenbeine im Flug: vorne angezogen, hinten nach hinten gestreckt
    for sd, s in SIDES:
        for nm, pre, A, B, C, w in (("FrontUpper", "v", (0.5, 0.4, 2.45), (0.25, 0.58, 1.9), (0.75, 0.58, 1.6), 0.36),
                                    ("LegUpper", "l", (-1.35, 0.32, 2.4), (-1.15, 0.52, 1.75), (-1.85, 0.52, 1.4), 0.42)):
            A, B, C = (mirror(p, s) for p in (A, B, C))
            j = nm + sd
            d.joint(j, "Body", A)
            d.beam(f"{pre}a{sd}", vadd(A, (0, 0, 0.1)), B, w, w * 1.25, "g", j, up=(1, 0, 0), extend=0.1)
            d.beam(f"{pre}b{sd}", B, C, w * 0.62, w * 0.62, "gd", j, extend=0.12)
            for t in range(2):
                v = norm((0.8, (t - 0.5) * 0.5, -0.6))
                d.spike(f"{pre}c{sd}{t}", 0.17, 0.44, vadd(C, (-0.05, (t - 0.5) * 0.15, 0)), v, "w", j)
    slim(d, "hroof", "hju", "hutL1", "hutR1", "hltL1", "hltR1")
    return finish(d, never=("wfi", "ufi", "ta"))

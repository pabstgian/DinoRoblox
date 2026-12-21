"""Septahydra – Tempel-Insel, Mythic, Grösse 9. Sieben Hälse wie ein Fächer auf einem mächtigen, runden Drachenleib.

Erkennungsmerkmal: von vorne ein Halbkreis aus 7 Köpfen; von der Seite gestaffelt: äussere Hälse schwingen in S-Bögen
nach vorne unten, der gekrönte Kopf steht hinten am höchsten. Jeder Kopf hat ein anderes Horn: Widder, Stier, Einhorn,
Krone (Mitte), Geweih, Nasenhorn, Segelkamm. Goldene Halsbänder, gewölbter Rücken mit Goldzacken. Dunkles Petrol mit Gold.
Der mittlere Kopf ist der Hauptkopf (Neck, Neck2, Neck3, Head, Jaw); die anderen heissen H1..H6 mit
eigenen Gelenken H1Neck, H1Neck2, H1Head, H1Jaw ... (von links nach rechts), damit Wellenbiss und
Siebenfach-Atem jeden Kopf einzeln bewegen können.
"""
from dragons._bausteine import *

PAL = palette(
    (0.07, 0.45, 0.45),            # g   Petrol
    light=(0.20, 0.64, 0.58),      # gl  helles Petrol (Schuppenplatten)
    dark=(0.05, 0.31, 0.35),       # gd  dunkel
    darker=(0.04, 0.16, 0.20),     # gdd sehr dunkel
    belly=(0.95, 0.88, 0.66),      # b   Elfenbein
    belly_dark=(0.93, 0.67, 0.18), # bd  Gold (Halsbänder, Hörner)
    eye=(1.0, 0.45, 0.12),
)

B0 = (0.95, 2.85)                  # Halswurzel (x, z)
#        Winkel, Länge, Kopf vorne (x), Bauch des S nach vorne, Hornart
NECKS = ((70, 2.75, 2.75, 0.5, "ram"), (47, 3.1, 1.95, 0.9, "bull"), (23, 3.25, 1.25, 1.0, "uni"), (0, 3.75, 0.35, 1.35, "crown"),
         (-23, 3.25, 1.25, 1.0, "antler"), (-47, 3.1, 1.95, 0.9, "nose"), (-70, 2.75, 2.75, 0.5, "sail"))


def head_horns(k, kind):
    if kind == "crown":
        for i, (y, L) in enumerate(((-0.3, 0.5), (0.0, 0.7), (0.3, 0.5))):
            k.blade(f"cr{i}", (-0.05, y, 0.6), (-0.25, y * 1.7, 0.6 + L), 0.28, (1, 0, 0.2), 0.1, "bd")
        k.box("crb", (0.22, 0.92, 0.14), (-0.05, 0, 0.66), "bd")
    elif kind == "uni":
        k.horn("u", (0.52, 0, 0.55), (0.55, 0, 1), 0.95, 0.2, 2, 6, (0, -1, 0), "bd", "b")
    elif kind == "ram":
        for sd, s in SIDES:
            k.horn(f"r{sd}", (0.0, s * 0.36, 0.58), (-0.7, s * 0.9, 0.5), 1.6, 0.25, 3, 66, (0, -1, 0), "bd", "b", 0.6)
    elif kind == "bull":
        for sd, s in SIDES:
            k.horn(f"b{sd}", (0.1, s * 0.38, 0.55), (0.0, s * 1.0, 0.1), 0.95, 0.2, 2, 48 * s, (1, 0, 0), "bd", "b", 0.6)
    elif kind == "antler":
        for sd, s in SIDES:
            k.horn(f"a{sd}", (-0.1, s * 0.25, 0.6), (-0.45, s * 0.45, 1), 0.95, 0.14, 2, 0, role="bd", tip_role="b")
            k.horn(f"f{sd}", (-0.28, s * 0.43, 0.98), (0.8, s * 0.5, 0.7), 0.42, 0.1, 0, 0, role="bd", tip_role="b")
    elif kind == "nose":
        k.horn("n", (1.28, 0, 0.3), (0.25, 0, 1), 0.75, 0.24, 1, 10, (0, 1, 0), "bd", "b", 0.7)
        k.horn("n2", (0.86, 0, 0.42), (0.1, 0, 1), 0.4, 0.17, 0, 0, role="bd", tip_role="b", taper=0.9)
    elif kind == "sail":                    # Fächerkragen: 3 Zacken quer hinter dem Kopf
        for i, w in enumerate((-62, 0, 62)):
            v = (-0.25, math.sin(math.radians(w)), math.cos(math.radians(w)))
            c = (-0.2, 0, 0.3)
            k.blade(f"s{i}", vadd(c, vmul(v, 0.25)), vadd(c, vmul(v, 1.2)), 0.6, (1, 0, 0.2), 0.08, "bd" if i == 1 else "gl")


def hind_leg(d, sd, s, H, F, w, kx=0.55, kz=0.47, main="g", dark="gd", nail="w", claw=0.3, toes=3, pre="l"):
    """Hinterbein: schräger Schenkel nach vorne unten, schmaler Unterschenkel nach hinten, Fersengelenk, Krallen."""
    H, F = mirror(H, s), mirror(F, s)
    K = (H[0] + kx * w, F[1], F[2] + (H[2] - F[2]) * kz)
    A = vadd(F, (-0.55 * w, 0, 0.62 * w))
    ju, jl, jf = f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    fw = (1, 0, 0)
    d.beam(f"{pre}th{sd}", vadd(H, (-0.12 * w, 0, 0.42 * w)), vlerp(H, K, 0.72), w, w * 1.25, main, ju, up=fw)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.3), K, w * 0.84, w * 0.92, main, ju, up=fw, extend=w * 0.4)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.62, w * 0.6, main, jl, up=fw, extend=w * 0.3)
    d.beam(f"{pre}fe{sd}", A, vadd(F, (0.05 * w, 0, 0.02 * w)), w * 0.56, w * 0.48, dark, jf, up=fw, extend=w * 0.14)
    d.box(f"{pre}fo{sd}", (w * 1.0, w * 0.86, w * 0.3), vadd(F, (w * 0.26, 0, 0)), dark, jf)
    for t in range(toes):
        q = -1 + 2 * t / (toes - 1)
        d.spike(f"{pre}cl{sd}{t}", w * claw, w * claw * 1.9, vadd(F, (w * 0.72, 0.3 * q * w, -0.02 * w)), (1, 0.3 * q, -0.2), nail, jf)


def fore_leg(d, sd, s, S, E, F, w, main="g", dark="gd", nail="w", claw=0.3, toes=3, pre="v",
             names=("FrontUpper", "FrontLower", "FrontFoot")):
    """Vorderbein: kräftiger Oberarm, Ellbogen nach hinten, schmaler Unterarm, Pranke mit Krallen."""
    S, E, F = (mirror(p, s) for p in (S, E, F))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    A = vadd(F, (-0.08 * w, 0, 0.16 * w))
    d.joint(ju, "Body", S), d.joint(jl, ju, E), d.joint(jf, jl, A)
    fw = (1, 0, 0)
    d.beam(f"{pre}th{sd}", vadd(S, (0, 0, 0.35 * w)), vlerp(S, E, 0.7), w * 0.95, w * 1.2, main, ju, up=fw)
    d.beam(f"{pre}tk{sd}", vlerp(S, E, 0.35), E, w * 0.8, w * 0.88, main, ju, up=fw, extend=w * 0.3)
    d.beam(f"{pre}sh{sd}", E, A, w * 0.62, w * 0.66, main, jl, up=fw, extend=w * 0.26)
    d.box(f"{pre}fo{sd}", (w * 1.02, w * 0.92, w * 0.32), vadd(F, (w * 0.2, 0, 0)), dark, jf)
    for t in range(toes):
        q = -1 + 2 * t / (toes - 1)
        d.spike(f"{pre}cl{sd}{t}", w * claw, w * claw * 1.9, vadd(F, (w * 0.66, 0.32 * q * w, -0.02 * w)), (1, 0.3 * q, -0.2), nail, jf)


def build():
    d = Dino("Septahydra", PAL, "Sauropod", 0.95)
    d.joint("Body", "Root", (-0.8, 0, 2.2))
    # Leib: runde Hüfte, leichte Taille, breite tiefe Brust als Sockel für den Halsfächer
    torso(d, [(-2.35, 0, 1.95), (-1.2, 0, 2.15), (0.35, 0, 2.3), (1.15, 0, 2.7)], [(1.7, 1.55), (1.75, 1.5), (2.6, 2.05), (2.0, 1.6)],
          n=5, role="g", belly="b", keel=0.18)
    ch = Frame((1.45, 0, 2.2), pitch(22))                      # Brustschild
    d.box("be1", (0.24, 1.35, 1.15), (0.12, 0, 0), "b", frame=ch)
    d.box("be2", (0.24, 1.42, 0.11), (0.15, 0, 0.12), "bd", frame=ch)
    for p in d.parts:                                          # dunkle Schuppenbänder um den Leib
        if p.name in ("tr1", "tr3", "tk1", "tk3"):
            p.role = "gd"
    # gewölbter Rücken: Goldzacken in der Mitte, Schuppenplatten daneben
    for i, (x, z, h) in enumerate(((0.35, 3.35, 0.8), (-0.35, 3.15, 0.95), (-1.05, 2.98, 0.9), (-1.75, 2.8, 0.78))):
        blade(d, f"ba{i}", (x, 0, z - 0.15), (x - 0.55, 0, z + h), 0.72, (0, 1, 0), 0.18, "bd")
    for sd, s in SIDES:
        hind_leg(d, sd, s, (-2.05, 0.95, 2.3), (-2.05, 1.38, 0.18), 1.22, claw=0.28)
        fore_leg(d, sd, s, (0.5, 1.2, 2.3), (0.2, 1.5, 1.25), (0.7, 1.52, 0.16), 1.04, claw=0.3, pre="f")
    # langer, schwerer Schwanz mit Goldzacken und Klinge
    T = smooth([(-2.6, 0, 1.9), (-3.8, 0, 1.25), (-5.2, 0, 0.75), (-6.5, 0, 0.95), (-7.3, 0, 1.75)], 6)
    J = ["Tail1", "Tail2", "Tail2", "Tail3", "Tail3", "Tail3"]
    for i, t in enumerate((0, 1, 3)):
        d.joint(f"Tail{i + 1}", "Body" if i == 0 else f"Tail{i}", T[t])
    tube(d, "ta", T, [(1.4, 1.35), (1.14, 1.08), (0.9, 0.84), (0.68, 0.64), (0.48, 0.46), (0.32, 0.32)], "g", J, extend=0.16, role2="gd")
    for i in range(3):
        q = vadd(vlerp(T[i], T[i + 1], 0.4), (0, 0, 0.55 - 0.1 * i))
        blade(d, f"tz{i}", q, vadd(q, (-0.5, 0, 0.6 - 0.08 * i)), 0.6 - 0.06 * i, (0, 1, 0), 0.15, "bd", J[i])
    v = norm(vsub(T[6], T[5]))
    blade(d, "tb", vadd(T[6], vmul(v, -0.12)), vadd(T[6], vmul(v, 1.3)), 0.95, (0, 1, 0), 0.14, "bd", "Tail3")

    for n, (ang, L, fwd, bow, kind) in enumerate(NECKS):
        a = math.radians(ang)
        mid = ang == 0
        i = n if n < 3 else n - 1
        J = ("Neck", "Neck2", "Neck3", "Head", "Jaw") if mid else tuple(f"H{i + 1}{x}" for x in
                                                                        ("Neck", "Neck2", "Neck2", "Head", "Jaw"))
        o = (0, math.sin(a), math.cos(a))
        p0 = (B0[0] + 0.15 * abs(o[1]), o[1] * 0.85, B0[1] - 0.35 + o[2] * 0.35)
        p3 = (B0[0] + 0.3 + fwd, o[1] * L, B0[1] - 0.05 + o[2] * L)
        p1 = vadd(p0, vadd(vmul(o, L * 0.36), (bow + fwd * 0.45, 0, 0)))
        p2 = vadd(p3, vadd(vmul(o, -L * 0.22), (-1.15, 0, 0.3)))
        P = bez(p0, p1, p2, p3, 4 if mid else 3)
        m = len(P) - 1
        jn = [J[0], J[1], J[2], J[2]] if m == 4 else [J[0], J[1], J[2]]
        d.joint(J[0], "Body", P[0]), d.joint(J[1], J[0], P[1])
        if mid:
            d.joint(J[2], J[1], P[2])
        w = 1.12 if mid else 1.0
        S = [(q * w, q * w) for q in ((0.8, 0.68, 0.58, 0.5) if m == 4 else (0.76, 0.62, 0.5))]
        for t in range(m):
            v = norm(vsub(P[t + 1], P[t]))
            f = norm(vsub((1, 0, 0), vmul(v, v[0])))           # Bauchseite: vorne
            d.beam(f"n{n}_{t}", P[t], P[t + 1], S[t][0], S[t][1], "g", jn[t], up=f, extend=0.2 * S[t][0])
            if t < 2 + mid:
                off = vmul(f, S[t][0] / 2 + 0.02)
                d.beam(f"nb{n}_{t}", vadd(P[t], off), vadd(P[t + 1], off), S[t][0] * 0.62, 0.09, "b", jn[t], up=f)
        c = vlerp(P[m - 1], P[m], 0.5)                          # Goldband unter dem Kopf
        d.add(f"col{n}", "box", (0.2, 0.66 * w, 0.66 * w), c, rot_x_to_dir(vsub(P[m], P[m - 1]), f), "bd", J[2])
        k = dhead(d, vadd(P[m], (0.08, 0, -0.12)), rot(yaw(ang * 0.36), pitch(-12 + abs(ang) * 0.12)), 0.9 * w,
                  j=J[3], jj=J[4], parent=J[2], pre=f"h{n}", jaw_open=20 if n % 2 else 12, lite=True,
                  skull=(0.8, 0.72, 0.58), snout=(0.85, 0.5, 0.32), bridge=0.6, nose="bump" if mid else None, brow=18,
                  upper=1, lower=0, fang=1.1, tooth=0.17, top="gdd" if mid else "gd")
        head_horns(k, kind)
    return finish(d, never=("h3cr", "h0r", "h1b", "h2u", "h4a", "h5n", "h5br", "h6s"))

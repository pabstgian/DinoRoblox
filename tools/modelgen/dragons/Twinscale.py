"""Twinscale – Tempel-Insel, Rare, Grösse 4. Flinker Zwillingsdrache: linke Hälfte grün, rechte Hälfte golden, zwei Köpfe.

Erkennungsmerkmal: zwei geschwungene Hälse aus zwei eigenen Brusthälften, die Farben greifen auf dem Rücken wie Zacken
ineinander; weite Flughautflügel je in der Farbe ihrer Seite, zwei Schwänze. Grün ist der Grimmige (Stierhörner,
Nasenhorn), Gold der Fröhliche (Zackenkranz).
Gelenke: Neck/Neck2/Head/Jaw = grüner Kopf (links), H1Neck/H1Neck2/H1Head/H1Jaw = goldener Kopf (rechts), Tail1,
TailL, TailR, Wing, WingTip, FrontUpper.., LegUpper...
"""
from dragons._bausteine import *

PAL = palette(
    (0.24, 0.72, 0.40),            # g   Grün
    light=(1.0, 0.77, 0.22),       # gl  Gold
    dark=(0.13, 0.50, 0.32),       # gd  Dunkelgrün
    darker=(0.08, 0.28, 0.22),     # gdd
    belly=(1.0, 0.94, 0.74),       # b   Creme
    belly_dark=(0.90, 0.54, 0.13), # bd  Dunkelgold
    mouth=(0.92, 0.42, 0.44),
    eye=(1.0, 0.42, 0.16),         # am  Glutorange
)
HALF = (("L", 1, "g", "gd"), ("R", -1, "gl", "bd"))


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
    d = Dino("Twinscale", PAL, "Sprawler", 0.62)
    d.joint("Body", "Root", (-0.3, 0, 1.7))
    # Rumpf: zwei Hälften mit eigener Brust, gemeinsame schmale Taille
    for sd, s, m, dk in HALF:
        torso(d, [(-1.45, 0.29 * s, 1.68), (-0.6, 0.25 * s, 1.72), (0.4, 0.42 * s, 1.92), (0.95, 0.62 * s, 2.3)],
              [(0.6, 0.92), (0.5, 0.74), (0.88, 1.15), (0.66, 0.8)], n=3, role=m, belly="b", pre="t" + sd, keel=0.12)
    # Farben greifen auf dem Rücken ineinander: abwechselnd grüne und goldene Zacken quer über die Naht
    for i in range(4):
        x = 0.55 - 0.5 * i
        z = (2.5, 2.3, 2.16, 2.2)[i]
        s, r = (-1, "g") if i % 2 == 0 else (1, "gl")
        blade(d, f"nz{i}", (x, -0.03 * s, z), (x - 0.12, 0.52 * s, z - 0.05), 0.6, (0, 0.1 * s, 1), 0.12, r)
    for i in range(3):                                         # ein Zackenkamm, abwechselnd dunkelgrün und dunkelgold
        x, z = 0.4 - 0.52 * i, (2.42, 2.2, 2.1, 2.14)[i]
        blade(d, f"rz{i}", (x, 0, z), (x - 0.42, 0, z + 0.55 - 0.03 * i), 0.5, (0, 1, 0), 0.16, "gdd")

    # zwei geschwungene Hälse, V-förmig auseinander
    for sd, s, m, dk in HALF:
        g = s > 0
        jn, jm, jh, jj = ("Neck", "Neck2", "Head", "Jaw") if g else ("H1Neck", "H1Neck2", "H1Head", "H1Jaw")
        N = [(0.8, 0.58 * s, 2.15), (1.4, 0.86 * s, 2.7), (1.45, 1.05 * s, 3.45), (1.85, 1.2 * s, 4.0)] if g else \
            [(0.8, 0.58 * s, 2.15), (1.55, 0.88 * s, 2.45), (2.0, 1.1 * s, 2.95), (2.6, 1.25 * s, 3.2)]
        d.joint(jn, "Body", N[0]), d.joint(jm, jn, N[1])
        for i, w in enumerate((0.7, 0.58, 0.5)):
            j = jn if i == 0 else jm
            x = norm(vsub(N[i + 1], N[i]))
            z = norm(cross(x, (0, 1, 0)))
            d.beam(f"ne{sd}{i}", N[i], N[i + 1], w * 0.94, w, m, j, up=z, extend=0.22)
            o = vmul(z, -w * 0.5)
            d.beam(f"nu{sd}{i}", vadd(vlerp(N[i], N[i + 1], 0.06), o), vadd(vlerp(N[i], N[i + 1], 0.94), o), w * 0.62, 0.1, "b", j, up=z)
            if i != 1:
                continue
            q = vadd(vlerp(N[i], N[i + 1], 0.5), vmul(z, w * 0.42))
            blade(d, f"nk{sd}{i}", q, vadd(q, vadd(vmul(z, 0.42), vmul(x, -0.32))), 0.42, (0, 1, 0), 0.14, dk, j)
        k = dhead(d, vadd(N[-1], (0.08, 0.02 * s, -0.2)), rot(yaw(15 * s), pitch(-8 if g else -2)), 1.0, j=jh, jj=jj,
                  parent=jm, pre="h" if g else "q", jaw_open=20 if g else 13, skull=(0.86, 0.78, 0.6), snout=(0.95, 0.5, 0.31),
                  bridge=0.7, taper=0.74, nose="flat", brow=22 if g else 6, eye=1.1, eye_x=0.24, eye_z=0.52, round_eye=not g,
                  upper=2, lower=0, tooth=0.12, fang=1.3, lite=True, main=m, top=dk, lip=dk, socket="gdd")
        k.box("tp", (0.66, 0.44, 0.08), (0.08, 0, 0.62), dk)
        k.box("tz", (0.6, 0.26, 0.06), (0.7, 0, 0.03), "p", jaw=True)
        if g:
            for q, t in SIDES:                                 # Stierhörner, nach hinten oben gebogen
                k.horn(f"ho{q}", (-0.12, t * 0.28, 0.52), (-0.6, t * 0.8, 0.3), 1.15, 0.22, 2, 34 * t, (1, 0, 0), "b", "w")
            k.horn("nh", (1.0, 0, 0.3), (0.0, 0, 1), 0.36, 0.17, 1, role="b")
        else:
            mane(d, "kr", k.p((-0.26, 0, 0.36)), k.dir((1, 0, 0)), (0, 0, 1), 0.34, 0.8, 5, 0.42, ("bd", "b"), jh, back=0.95,
                 th=0.1, arc=(5, 175))

    # weite Flughautflügel, jeder in der Farbe seiner Seite, nach hinten gepfeilt
    bat_wing(d, (0.25, 0.62, 2.35), (-0.35, 1.45, 3.2), (0.35, 2.3, 4.15), [(-1.9, 4.7, 5.6), (-2.7, 4.1, 3.8), (-2.6, 2.8, 2.45)],
             (-1.0, 0.45, 2.05), bone=0.17, th=0.07, sag=0.2, inner_sag=0.22, membrane="gd", bone_role="g", finger_role="g", claw="b")
    sw = {"g": "gl", "gd": "bd"}
    for p in d.parts:
        if p.joint in ("WingR", "WingTipR"):
            p.role = sw.get(p.role, p.role)

    # Schwanz: gemeinsamer Ansatz, dann zwei lange Schwänze
    d.joint("Tail1", "Body", (-1.6, 0, 1.7))
    for sd, s, m, dk in HALF:
        T = smooth([(-1.5, 0.24 * s, 1.68), (-2.4, 0.26 * s, 1.35), (-3.4, 0.6 * s, 0.95), (-4.4, 1.15 * s, 1.0), (-5.0, 1.4 * s, 1.75)], 5)
        jt = f"Tail{sd}"
        d.joint(jt, "Tail1", T[1])
        for i, (w, h) in enumerate(((0.5, 0.74), (0.44, 0.58), (0.38, 0.44), (0.3, 0.33), (0.22, 0.24))):
            d.beam(f"ta{sd}{i}", T[i], T[i + 1], w, h, m, "Tail1" if i == 0 else jt, extend=0.16)
        for i in (2,):
            q = vadd(T[i], (0, 0, 0.2))
            blade(d, f"tz{sd}{i}", q, vadd(q, (-0.4, 0, 0.42 - 0.05 * i)), 0.4, (0, 1, 0), 0.12, dk, jt)
        v = norm(vsub(T[5], T[4]))
        blade(d, f"te{sd}", vadd(T[5], vmul(v, -0.1)), vadd(T[5], vmul(v, 0.95)), 0.6, (0, 1, 0), 0.14, "b", jt)

    # abgewinkelte Echsenbeine, jede Seite in ihrer Farbe
    for sd, s, m, dk in HALF:
        hind_leg(d, sd, s, (-1.35, 0.55, 1.65), (-1.5, 0.85, 0.1), 0.64, main=m, dark=dk, toes=2)
        fore_leg(d, sd, s, (0.5, 0.72, 1.85), (0.3, 1.0, 1.0), (0.62, 1.05, 0.1), 0.58, main=m, dark=dk, toes=2)
    return finish(d, never=("wfi",))

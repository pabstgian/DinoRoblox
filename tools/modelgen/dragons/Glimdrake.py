"""Glimdrake – Kristall-Insel, Common, Grösse 3. Kleiner, waagrecht fliegender Drache mit runden Flügeln.

Erkennungsmerkmal: runde Fächerflügel mit leuchtendem Regenbogenrand und ein sehr langer, geschwungener Schwanz mit
Regenbogenringen. Gelenke: Wing/WingTip (WingTip = vordere Fächerfelder), Leg L/R, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.60, 0.82, 1.0),             # g   Himmelblau
    light=(0.30, 0.88, 0.62),      # gl  Regenbogen Grün
    dark=(0.18, 0.48, 1.0),        # gd  Regenbogen Blau
    darker=(0.58, 0.36, 0.95),     # gdd Regenbogen Violett
    belly=(0.97, 0.98, 1.0),       # b   Perlweiss (Flughaut)
    belly_dark=(1.0, 0.80, 0.25),  # bd  Regenbogen Gelb
    mouth=(1.0, 0.42, 0.55),       # p   Regenbogen Rot
    mouth_dark=(0.80, 0.25, 0.42),
    eye=(0.35, 0.85, 1.0),
)
BOW = ("p", "bd", "gl", "gd", "gdd")


def build():
    d = Dino("Glimdrake", PAL, "Pterosaur", 0.9)
    d.joint("Body", "Root", (0, 0, 2.0))
    d.box("bo", (1.7, 0.95, 0.85), (0, 0, 2.0), "g", rot=pitch(6))
    d.box("bp", (1.2, 1.1, 0.65), (0.1, 0, 2.0), "g", rot=pitch(6))
    d.box("bu", (1.45, 0.7, 0.14), (0.05, 0, 1.58), "b", rot=pitch(6))
    d.joint("Neck", "Body", (0.7, 0, 2.1))
    d.beam("ne", (0.6, 0, 2.05), (1.3, 0, 2.5), 0.66, 0.66, "g", "Neck", extend=0.15)
    k = dhead(d, (1.4, 0, 2.4), pitch(-2), 1.1, parent="Neck", jaw_open=11, skull=(0.88, 0.98, 0.76), snout=(0.7, 0.58, 0.34),
              bridge=0.75, nose="flat", brow=None, eye=1.45, eye_x=0.22, eye_z=0.52, round_eye=True, upper=2, lower=0, tooth=0.09,
              fang=1.2, jaw=(0.94, 0.15), cheek=False, socket="b", top="gd")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.1, s * 0.26, 0.7), (-0.9, s * 0.2, 0.6), 0.95, 0.19, 2, 16, (0, -1, 0), role="gd", tip_role="bd")
        k.blade(f"oh{sd}", (-0.15, s * 0.42, 0.35), (-0.7, s * 0.85, 0.4), 0.36, (0.3, 0, 1), 0.1, "p")
        k.box(f"wa{sd}", (0.2, 0.05, 0.13), (0.42, s * 0.495, 0.13), "p")
    # runde Fächerflügel: Felder um die Schulter, aussen der Regenbogenrand
    for sd, s in SIDES:
        S = (0.35, 0.42 * s, 2.3)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        o = norm((0, 1.0 * s, 0.5))
        d.joint(jw, "Body", S), d.joint(jt, jw, vadd(S, vmul(o, 0.3)))
        nr = cross((1, 0, 0), o)

        def pt(i, r):
            a = math.radians(-42 + 23 * i)
            q = r * (0.82 + 0.18 * math.sin(math.pi * min(1, (i + 1.2) / 5)))
            return vadd(S, vadd(vmul(o, math.cos(a) * q), vmul((1, 0, 0), -math.sin(a) * q)))
        for i in range(5):
            j = jt if i < 3 else jw
            tri(d, f"wm{sd}{i}", S, pt(i, 2.7), pt(i + 1, 2.7), 0.07, "b", j)
            a, b = pt(i, 2.82), pt(i + 1, 2.82)
            e = vmul(norm(vsub(b, a)), 0.07)
            plate(d, f"wr{sd}{i}", vsub(a, e), vadd(b, e), 0.42, 0.13, nr, BOW[i], j, mat="Neon")
            if i:
                d.beam(f"wf{sd}{i}", S, pt(i, 2.6), 0.09, 0.13, "gd", j)
        d.beam(f"wa{sd}", S, pt(0, 2.95), 0.2, 0.22, "g", jt, extend=0.1)
        d.box(f"ws{sd}", (0.45, 0.4, 0.36), S, "g", jw)
        # Beinchen nach hinten angelegt
        H = (-0.45, 0.4 * s, 1.75)
        d.joint(f"Leg{sd}", "Body", H)
        d.beam(f"le{sd}", H, vadd(H, (-0.6, 0.05 * s, -0.4)), 0.32, 0.34, "g", f"Leg{sd}", extend=0.2)
        for i, y in enumerate((-0.09, 0.09)):
            d.spike(f"lc{sd}{i}", 0.14, 0.32, vadd(H, (-0.62, 0.05 * s + y, -0.42)), (-0.6, 0, -1), "gd", f"Leg{sd}")
    # langer Schwanz in Wellen mit Regenbogenringen
    P = smooth([(-0.75, 0, 1.95), (-1.6, 0.1, 1.6), (-2.5, 0.35, 1.55), (-3.4, 0.1, 2.0), (-4.1, -0.3, 2.45)], 7)
    for i, t in enumerate((0, 3, 5)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", P[t])
    for i in range(7):
        w = 0.6 - 0.06 * i
        j = "Tail1" if i < 3 else "Tail2" if i < 5 else "Tail3"
        d.beam(f"ta{i}", P[i], P[i + 1], w, w, "g", j, extend=0.12)
        if 1 <= i <= 5:
            d.beam(f"tr{i}", vlerp(P[i], P[i + 1], 0.2), vlerp(P[i], P[i + 1], 0.62), w * 1.16, w * 1.16, BOW[i - 1], j)
    v = norm(vsub(P[7], P[6]))
    y = norm(cross((0, 0, 1), v))
    e = P[7]
    for i, sg in enumerate((1, -1)):
        tri(d, f"tk{i}", vadd(e, vmul(v, -0.2)), vadd(e, vmul(v, 1.05)), vadd(e, vadd(vmul(y, 0.5 * sg), vmul(v, 0.25))), 0.14, "p" if i else "gdd", "Tail3")
    for i, (x, z) in enumerate(((0.35, 2.42), (-0.25, 2.38))):
        blade(d, f"rz{i}", (x, 0, z - 0.05), (x - 0.4, 0, z + 0.42), 0.46, (0, 1, 0), 0.12, "gd")
    return finish(d, never=("w", "t"))

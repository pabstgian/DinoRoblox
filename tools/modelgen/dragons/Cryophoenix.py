"""Cryophoenix – Hybrid Feuer + Eis, Legendary, Grösse 7. Eis-Phönix-Drache, der seine Schwingen über sich erhebt.

Erkennungsmerkmal: stehend, die Flügel leierförmig hoch über dem Körper, breite Eisfedern von Weiss nach Türkis mit wenigen Glutspitzen;
hinter ihm ein breiter Eisfächer als Schweif, auf dem Kopf ein Strahlendiadem aus Eiskristallen.
Gelenke zusätzlich: Neck2, Neck3, WingL/R, WingTipL/R, Tail1, Fan (Schweiffächer), Crown.
"""
from dragons._bausteine import *

PAL = palette(
    (0.94, 0.98, 1.0),             # g   Schneeweiss
    light=(0.52, 0.92, 0.96),      # gl  Eistürkis
    dark=(0.10, 0.66, 0.74),       # gd  Türkis
    darker=(0.05, 0.34, 0.46),     # gdd Tiefeis
    belly=(0.74, 0.95, 1.0),       # b   Eishauch
    belly_dark=(0.28, 0.80, 0.88), # bd
    mouth=(0.98, 0.46, 0.42),
    eye=(1.0, 0.50, 0.10),         # am  Glut
)


def build():
    d = Dino("Cryophoenix", PAL, "Avian", 0.76)
    d.joint("Body", "Root", (-0.1, 0, 3.0))
    B = [(-1.35, 0, 2.6), (-0.6, 0, 2.85), (0.5, 0, 3.55), (0.95, 0, 4.25)]
    torso(d, B, [(1.0, 0.95), (1.05, 1.0), (1.5, 1.55), (0.95, 1.0)], n=5, belly="gl")
    N = smooth([(0.85, 0, 4.1), (1.55, 0, 4.8), (1.4, 0, 5.9), (1.75, 0, 6.8), (2.4, 0, 7.05)], 6)
    J = ["Neck", "Neck", "Neck2", "Neck2", "Neck3", "Neck3"]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2]), d.joint("Neck3", "Neck2", N[4])
    for i in range(6):
        a, b, w = N[i], N[i + 1], (0.92, 0.76, 0.64, 0.57, 0.53, 0.52)[i]
        v = norm(vsub(b, a))
        n = cross(v, (0, 1, 0))
        n = n if n[2] - n[0] > 0 else vmul(n, -1)
        d.beam(f"ne{i}", a, b, w * 0.94, w, "g", J[i], up=n, extend=0.28 * w)
        o = vmul(n, -0.5 * w)
        d.beam(f"nb{i}", vadd(vlerp(a, b, 0.05), o), vadd(vlerp(a, b, 0.92), o), w * 0.62, 0.11, "gl", J[i], up=n)
        if i in (1, 3, 5):
            m = vadd(vlerp(a, b, 0.5), vmul(n, 0.38 * w))
            blade(d, f"nz{i}", m, vadd(m, vadd(vmul(n, 0.5), vmul(v, -0.7))), 0.5, (0, 1, 0), 0.13, "gd", J[i])
    # Brustkragen aus Eisfedern
    ax = norm(vsub(N[1], N[0]))
    mane(d, "br", vlerp(N[0], N[1], 0.35), ax, (-1, 0, 0), 0.42, 1.25, 7, 0.75, ("b", "g"), "Neck", back=1.5, th=0.13, arc=(180, 360))
    k = dhead(d, (2.55, 0, 6.92), pitch(-10), 1.15, parent="Neck3", jaw_open=17, skull=(0.88, 0.76, 0.6), snout=(1.0, 0.44, 0.32), bridge=0.75,
              taper=0.7, nose="flat", brow=20, eye=1.2, upper=2, lower=1, fang=0.9, tooth=0.12, jaw=(0.92, 0.17), cheek=False, top="gd", lip="gd",
              under="gl", hook=0.2, socket="gdd")
    # Strahlendiadem: quer stehender Halbkranz aus Eiskristallen
    d.joint("Crown", "Head", k.p((-0.05, 0, 0.6)))
    d.add("cr", "box", (0.3, 0.86, 0.2), k.p((-0.05, 0, 0.64)), k.f.r, "gd", "Crown")
    for i, (a, L) in enumerate(((0, 1.35), (33, 1.1), (-33, 1.1), (64, 0.85), (-64, 0.85))):
        y, z = math.sin(math.radians(a)), math.cos(math.radians(a))
        blade(d, f"cz{i}", k.p((-0.05, 0.3 * y, 0.62)), k.p((-0.25, 0.3 * y + L * y, 0.62 + L * z)), 0.42, k.dir((1, 0, 0)), 0.16, "am" if i == 0 else "gl" if i < 3 else "gd", "Crown")
    for sd, s in SIDES:                                             # schmale Hörner nach hinten
        k.horn(f"ho{sd}", (-0.22, s * 0.3, 0.42), (-1.0, s * 0.35, 0.12), 1.35, 0.2, 3, 16, (0, 1, 0), "gdd", "gl")

    # Leierflügel: Handschwingen steigen auf und neigen sich oben nach innen
    S, E, W = (0.3, 0.6, 3.95), (-0.35, 1.9, 4.7), (-0.05, 2.75, 6.0)
    pri = [((0.05, 2.1, 10.6), "gl", "am"), ((-0.45, 3.4, 10.7), "g", "gd"), ((-1.0, 4.6, 10.0), "gl", "gd"), ((-1.6, 5.4, 8.9), "g", "am"),
           ((-2.1, 5.6, 7.5), "gl", "gd"), ((-2.4, 5.1, 6.0), "g", "gd")]
    sec = [((-2.55, 4.1, 4.75), "gl", "gd"), ((-2.45, 2.9, 4.0), "g", "gd"), ((-2.2, 1.7, 3.45), "gl", "gd")]
    n0 = norm(cross(vsub(pri[1][0], W), vsub(pri[5][0], W)))
    for sd, s in SIDES:
        S_, E_, W_, n = (mirror(q, s) for q in (S, E, W, n0))
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", S_), d.joint(jt, jw, W_)
        d.beam(f"wu{sd}", S_, E_, 0.46, 0.5, "g", jw, extend=0.2)
        d.beam(f"wo{sd}", E_, W_, 0.38, 0.44, "g", jw, extend=0.2)
        d.box(f"wk{sd}", (0.5, 0.5, 0.5), W_, "gd", jt, rot=roll(45))
        for i, (t, r, q) in enumerate(pri):
            v = mirror(vsub(t, W), s)
            feather(d, f"wp{sd}{i}", vadd(W_, vmul(n, 0.06 * (i % 2))), v, n, vlen(v), 1.15, 0.09, r, q, jt, body=0.7)
        for i, (t, r, q) in enumerate(sec):
            a = vlerp(W, S, 0.2 + 0.32 * i)
            v = mirror(vsub(t, a), s)
            feather(d, f"wq{sd}{i}", vadd(mirror(a, s), vmul(n, 0.06 * (i % 2))), v, n, vlen(v), 1.1, 0.09, r, q, jw, body=0.62)
        for i, (f, u) in enumerate(((0.0, (-0.9, 0.95, 1.1)), (0.4, (-1.35, 0.9, 0.1)), (0.95, (-1.4, 0.3, -0.5)))):     # Deckfedern
            a = mirror(vlerp(W, E, f), s)
            blade(d, f"wd{sd}{i}", a, vadd(a, mirror(u, s)), 1.0, n, 0.24, "gd" if i % 2 == 0 else "bd", jt if i == 0 else jw)
        drake_leg(d, sd, s, (-0.55, 0.5, 2.5), (-0.2, 0.66, 1.45), (-0.05 + 0.2 * s, 0.7, 0.14), 0.82, dark="gd", nail="am", claw=0.34, foot=1.1)
    # Schweif: kurzer Schwanz, breiter Eisfächer
    F = (-2.35, 0, 2.55)
    d.joint("Tail1", "Body", (-1.3, 0, 2.6)), d.joint("Fan", "Tail1", F)
    d.beam("ta0", (-1.2, 0, 2.6), F, 0.74, 0.66, "g", "Tail1", extend=0.2)
    d.box("ta1", (0.8, 0.8, 0.4), F, "gd", "Fan", rot=mmul(pitch(-25), yaw(45)))
    u0 = norm((-1, 0, 0.6))
    for i, a in enumerate((0, 24, -24, 48, -48, 72, -72)):
        c, q = math.cos(math.radians(a)), math.sin(math.radians(a))
        v = norm(vadd(vmul(u0, c), (0, q, 0.55 * abs(q))))         # Schale: aussen höher
        t = vadd(vmul(u0, -q), (0, c, 0.55 * c * (1 if a > 0 else -1 if a < 0 else 0)))
        nf = norm(cross(t, v))
        nf = nf if nf[2] > 0 else vmul(nf, -1)
        L = (4.6, 4.4, 4.4, 3.9, 3.9, 3.1, 3.1)[i]
        feather(d, f"fa{i}", vadd(F, vmul(nf, -0.05 * ((i + 1) // 2))), v, nf, L, 1.25, 0.12, "g" if (i + 1) // 2 % 2 else "gl", "am" if i in (0, 3, 4) else "gd", "Fan", body=0.7)
        plate(d, f"fg{i}", vadd(F, vmul(v, 0.5)), vadd(F, vmul(v, L * 0.8)), 0.16, 0.26, nf, "bd", "Fan")      # Kiel
    return finish(d, never=("w", "ne", "fa", "cz", "cr", "ta", "lfo", "lsh", "lto"))

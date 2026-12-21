"""Emberbat – Hybrid Kristall + Feuer, Rare. Fledermaus-Drachlein im Flug: kurzer schräger Leib, riesige Flughäute.

Erkennungsmerkmal: weit nach vorne gespannte Glutflügel mit leuchtenden Kristallspitzen (Pink und Cyan) an jedem Finger.
Gelenke: Neck, Wing/WingTip, EarL/R, LegUpper/Foot (hängen), Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.44, 0.34, 0.42),            # g   Kohle, violetter Hauch
    light=(1.0, 0.56, 0.16),       # gl  Glutorange
    dark=(0.27, 0.19, 0.27),       # gd  Kohle dunkel
    darker=(0.11, 0.08, 0.12),     # gdd
    belly=(1.0, 0.80, 0.42),       # b   Glutgelb
    belly_dark=(0.93, 0.30, 0.16), # bd  Glutrot
    mouth=(1.0, 0.42, 0.40),
    eye=(0.30, 0.98, 1.0),         # am  Cyan-Kristall
    teeth=(1.0, 0.50, 0.86),       # w   Pink-Kristall (Spitzen, Krallen, Zähne)
)


def build():
    d = Dino("Emberbat", PAL, "Pterosaur", 0.41)
    d.joint("Body", "Root", (-0.1, 0, 2.6))
    torso(d, [(-1.0, 0, 1.9), (-0.45, 0, 2.3), (0.3, 0, 2.95), (0.75, 0, 3.4)], [(0.95, 0.95), (0.9, 0.9), (1.3, 1.25), (0.8, 0.85)], n=3, belly="b", keel=0.14)
    N = [(0.65, 0, 3.3), (0.95, 0, 3.95), (1.4, 0, 4.4)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    for i, w in enumerate((0.76, 0.66)):
        d.beam(f"ne{i}", N[i], N[i + 1], w, w, "g", ("Neck", "Neck2")[i], up=(-1, 0, 0.5), extend=0.24)
        f = norm(cross((0, 1, 0), vsub(N[i + 1], N[i])))
        o = vmul(f, w * 0.52)
        d.beam(f"nu{i}", vadd(N[i], o), vadd(N[i + 1], o), w * 0.62, 0.12, "b", ("Neck", "Neck2")[i], up=f)
    for i, (x, z, j) in enumerate(((0.55, 3.85, "Neck"), (-0.05, 3.3, "Body"))):
        blade(d, f"rz{i}", (x + 0.15, 0, z - 0.12), (x - 0.45, 0, z + 0.42), 0.5, (0, 1, 0), 0.16, "bd", j)
    k = dhead(d, (1.5, 0, 4.25), pitch(-6), 1.25, parent="Neck2", jaw_open=17, skull=(0.86, 0.94, 0.68), snout=(0.84, 0.56, 0.33), bridge=0.72, taper=0.78,
              nose="bump", brow=16, eye=1.3, eye_z=0.55, upper=2, lower=0, tooth=0.12, fang=1.8, jaw=(0.94, 0.18), cheek=False, lip="bd", top="gd", under="b")
    for sd, s in SIDES:                                          # Ohren klein, dazu ein kurzes gerades Kristallhorn
        a = k.p((-0.12, s * 0.36, 0.58))
        d.joint(f"Ear{sd}", "Head", a)
        for q, (L, W, r) in enumerate(((0.95, 0.62, "gd"), (0.7, 0.36, "gl"))):
            v = norm((-0.45, 0.75 * s, 0.75))
            blade(d, f"oe{sd}{q}", vadd(a, vmul(v, 0.08 * q)), vadd(a, vmul(v, L)), W, (1, 0.5 * s, 0.1), 0.12 + 0.1 * q, r, f"Ear{sd}")
        k.horn(f"ho{sd}", (0.02, s * 0.16, 0.66), (-0.8, s * 0.1, 0.75), 0.95, 0.18, 1, 0, role="gd", tip_role="am", taper=0.8)
    # riesige Glutflügel, nach vorne gespannt
    W = (0.95, 2.6, 5.0)
    tips = [(0.7, 5.3, 6.9), (-0.7, 6.1, 4.9), (-1.7, 5.3, 2.9), (-1.8, 3.2, 1.5)]
    bat_wing(d, (0.25, 0.5, 3.35), (0.0, 1.5, 4.4), W, tips, (-0.85, 0.4, 2.1), bone=0.2, th=0.07, sag=0.3, inner_sag=0.25, membrane="gl", membrane2="bd",
             bone_role="g", finger_role="gd", claw="am")
    for sd, s in SIDES:
        for i, t in enumerate(tips):                             # leuchtende Kristallspitzen
            v = norm(vsub(t, W))
            blade(d, f"wk{sd}{i}", mirror(vsub(t, vmul(v, 0.2)), s), mirror(vadd(t, vmul(v, 0.8)), s), 0.42, mirror((0.7, -0.5, 0.5), s), 0.2,
                  "w" if i % 2 == 0 else "am", f"WingTip{sd}", mat="Neon")
        H, K, F = (-0.75, 0.42 * s, 1.95), (-0.35, 0.62 * s, 1.35), (-0.75, 0.62 * s, 0.85)
        d.joint(f"LegUpper{sd}", "Body", H), d.joint(f"Foot{sd}", f"LegUpper{sd}", K)
        d.beam(f"le{sd}", H, K, 0.5, 0.56, "g", f"LegUpper{sd}", up=(1, 0, 0), extend=0.24)
        d.beam(f"lf{sd}", K, F, 0.3, 0.32, "gd", f"Foot{sd}", up=(1, 0, 0), extend=0.16)
        for i in (0, 2):
            v = (0.35, (i - 1) * 0.4, -1)
            d.spike(f"kf{sd}{i}", 0.2, 0.5, vadd(F, (0.02, (i - 1) * 0.12, 0)), v, "w", f"Foot{sd}")
    T = smooth([(-1.05, 0, 1.85), (-1.9, 0, 1.2), (-2.9, 0, 0.95), (-3.8, 0, 1.45)], 4)
    J = ["Tail1", "Tail2", "Tail2", "Tail3"]
    for i, t in enumerate((0, 1, 3)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    tube(d, "ta", T, [(0.66, 0.66), (0.5, 0.5), (0.36, 0.36), (0.26, 0.26)], "g", J)
    v = norm(vsub(T[4], T[3]))
    for i, (x, r, L) in enumerate(((0, "w", 1.15), (1, "am", 0.7), (-1, "am", 0.7))):
        u = norm(vadd(v, vmul((-v[2], 0, v[0]), x)))
        blade(d, f"tk{i}", vsub(T[4], vmul(u, 0.1)), vadd(T[4], vmul(u, L)), 0.36, (0, 1, 0), 0.2, r, "Tail3", mat="Neon")
    return finish(d, never=("wk", "oe", "ta", "tk", "ne"))

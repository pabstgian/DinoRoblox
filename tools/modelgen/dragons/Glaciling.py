"""Glaciling – Eis-Insel, Common, Grösse 3. Stämmiger kleiner Eisdrache auf vier Beinen.

Erkennungsmerkmal: eine Reihe dicker Eisblöcke als Rückenpanzer und noch einer am Schwanzende. Zwei gebogene Kopfhörner,
ein kleines Nasenhorn, breite Hautflügel an der Schulter.
"""
from dragons._bausteine import *

PAL = palette(
    (0.46, 0.75, 0.97),            # g   Eisblau
    light=(0.80, 0.95, 1.0),       # gl  Eisblöcke
    dark=(0.22, 0.50, 0.86),       # gd  Kobalt
    darker=(0.11, 0.25, 0.55),     # gdd
    belly=(0.98, 0.99, 1.0),       # b   Schnee
    belly_dark=(0.62, 0.84, 0.97), # bd
    mouth=(0.95, 0.50, 0.62),
    eye=(1.0, 0.78, 0.25),
)


def kid_leg(d, sd, s, H, K, F, w, names, pre, claws=3):
    """Schlankes Babybein: dicker Schenkel, schmaler Unterschenkel, Fuss mit Krallen."""
    H, K, F = (mirror(p, s) for p in (H, K, F))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
    d.beam(f"{pre}t{sd}", vadd(H, (0, 0, w * 0.2)), K, w, w * 1.35, "g", ju, up=(1, 0, 0), extend=w * 0.25)
    d.beam(f"{pre}s{sd}", K, F, w * 0.62, w * 0.68, "g", jl, up=(1, 0, 0), extend=w * 0.25)
    d.box(f"{pre}f{sd}", (w * 1.15, w * 0.95, w * 0.36), vadd(F, (w * 0.24, 0, 0)), "gd", jf)
    for i in range(claws):
        q = (i / (claws - 1) - 0.5) * 2
        d.spike(f"{pre}k{sd}{i}", w * 0.28, w * 0.48, vadd(F, (w * 0.76, q * w * 0.3, -0.03 * w)), (1, 0.2 * q, -0.18), "w", jf)


def kid_wing(d, S, W, tips, Ro, b, sag=0.18, arm="gd", skin="gl", skin2=None, th=0.09):
    """Einfacher Flughautflügel: ein Armknochen, wenige Finger, gebogter Hautrand bis zum Rumpf."""
    for sd, s in SIDES:
        S_, W_, R_ = (mirror(p, s) for p in (S, W, Ro))
        T = [mirror(p, s) for p in tips]
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", S_), d.joint(jt, jw, W_)
        d.beam(f"wu{sd}", S_, W_, b * 1.6, b * 1.6, arm, jw, extend=b)
        d.box(f"wk{sd}", (b * 1.9,) * 3, W_, arm, jt, rot=pitch(20))
        for i, t in enumerate(T):
            q = b * (1.1 - 0.12 * i)
            d.beam(f"wf{sd}{i}", W_, t, q, q, arm, jt)
        for i, (a, e) in enumerate(zip(T, T[1:] + [R_])):
            m = vlerp(vlerp(a, e, 0.5), W_, sag)
            j = jt if i < len(T) - 1 else jw
            r = skin2 if skin2 and i % 2 else skin
            tri(d, f"wm{sd}{i}", W_, a, m, th, r, j), tri(d, f"wn{sd}{i}", W_, m, e, th, r, j)
        tri(d, f"wo{sd}", W_, R_, S_, th, skin2 if skin2 and len(T) % 2 == 0 else skin, jw)


def build():
    d = Dino("Glaciling", PAL, "Ceratopsian", 0.75)
    d.joint("Body", "Root", (-0.2, 0, 1.6))
    torso(d, [(-1.55, 0, 1.55), (-0.6, 0, 1.55), (0.55, 0, 1.75), (1.1, 0, 2.15)], [(1.15, 1.05), (1.05, 0.95), (1.5, 1.35), (0.95, 0.95)], n=4)
    # Hals und Kopf
    d.joint("Neck", "Body", (0.95, 0, 2.05))
    d.beam("ne0", (0.85, 0, 1.95), (1.4, 0, 2.65), 0.95, 0.95, "g", "Neck", extend=0.2)
    d.beam("ne1", (1.35, 0, 2.55), (1.55, 0, 3.05), 0.8, 0.8, "g", "Neck", up=(1, 0, 0), extend=0.2)
    d.beam("nb", (1.2, 0, 1.9), (1.75, 0, 2.6), 0.6, 0.2, "b", "Neck", extend=0.1)
    k = dhead(d, (1.75, 0, 2.95), pitch(-4), 1.2, parent="Neck", jaw_open=12, skull=(0.95, 1.04, 0.78), snout=(0.92, 0.68, 0.38),
              bridge=0.62, taper=0.78, nose="flat", brow=12, eye=1.35, eye_x=0.27, eye_z=0.5, round_eye=True, upper=2, lower=0, tooth=0.1,
              fang=1.3, jaw=(0.94, 0.19), cheek=False)
    xe = k.a["xe"]
    crystal(d, "nh", k.p((xe - 0.32, 0, 0.34)), k.dir((0.2, 0, 1)), 0.55, 0.27, "gl", "Head", tip_role="b", cut=0.5)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.08, s * 0.36, 0.7), (-0.75, s * 0.42, 0.75), 1.25, 0.3, 2, 22, (0, -1, 0), "gl", "b")
        k.blade(f"oh{sd}", (-0.14, s * 0.48, 0.36), (-0.75, s * 0.98, 0.3), 0.4, (0.3, 0, 1), 0.12, "gd")
    # Rückenpanzer aus Eisblöcken, werden zum Schwanz kleiner
    for i, (x, z, w, a) in enumerate(((0.4, 2.62, 0.82, 14), (-0.45, 2.36, 0.76, 6), (-1.2, 2.2, 0.62, -4))):
        d.box(f"eb{i}", (w, w * 1.05, w * 0.85), (x, 0, z), "gl", rot=pitch(a))
    for sd, s in SIDES:                                        # Eisraute auf jeder Schulter
        d.box(f"es{sd}", (0.56, 0.24, 0.56), (0.56, s * 0.99, 1.62), "gl", rot=mmul(roll(-8 * s), pitch(45)))
    # Schwanz mit Eisblock
    T = smooth([(-1.7, 0, 1.6), (-2.6, 0, 1.2), (-3.5, 0, 0.95), (-4.2, 0, 1.4)], 4)
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2])
    js = ["Tail1", "Tail1", "Tail2", "Tail2"]
    tube(d, "ta", T, [(0.92, 0.86), (0.72, 0.66), (0.52, 0.48), (0.36, 0.34)], "g", js)
    for i, w in ((1, 0.5), (2, 0.38)):
        d.box(f"tb{i}", (w, w, w), vadd(T[i], (-0.05, 0, 0.36 - 0.06 * i)), "bd", js[i - 1], rot=pitch(-14))
    v = norm(vsub(T[4], T[3]))
    crystal(d, "tw", vadd(T[4], vmul(v, -0.2)), v, 1.0, 0.5, "gl", "Tail2", tip_role="b", cut=0.5)
    kid_wing(d, (0.45, 0.6, 2.2), (0.2, 1.7, 3.8), [(-0.9, 3.5, 4.5), (-1.9, 3.2, 3.2), (-1.9, 2.0, 2.2)], (-1.05, 0.52, 1.9), 0.17)
    for sd, s in SIDES:
        kid_leg(d, sd, s, (-1.25, 0.55, 1.4), (-0.9, 0.72, 0.85), (-1.35, 0.76, 0.12), 0.62, ("LegUpper", "LegLower", "Foot"), "l")
        kid_leg(d, sd, s, (0.6, 0.62, 1.5), (0.4, 0.78, 0.85), (0.75, 0.8, 0.12), 0.58, ("FrontUpper", "FrontLower", "FrontFoot"), "v")
    return finish(d)

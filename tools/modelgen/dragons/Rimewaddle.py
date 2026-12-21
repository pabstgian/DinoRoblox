"""Rimewaddle – Eis-Insel, Common, Grösse 2. Kugelbäuchiges Drachenbaby im Watschelgang auf zwei Beinen.

Erkennungsmerkmal: runder weisser Schuppenbauch (Birnenform, Schultern schmal), ein Fuss macht einen Schritt nach vorne. Mint und
Türkis, grosse hochgestellte Hautflügel, Rückenzacken. Gelenke: ArmUpper L/R, Wing/WingTip L/R.
"""
from dragons._bausteine import *

PAL = palette(
    (0.42, 0.86, 0.76),            # g   Mint
    light=(0.78, 0.98, 0.94),      # gl  Eismint (Flughaut)
    dark=(0.10, 0.60, 0.66),       # gd  Türkis
    darker=(0.06, 0.36, 0.46),     # gdd
    belly=(0.98, 1.0, 1.0),        # b   Bauch weiss
    belly_dark=(0.80, 0.92, 0.98), # bd  Hörnchen
    mouth=(0.98, 0.52, 0.56),
    eye=(1.0, 0.78, 0.22),         # am  Honiggelb
)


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
    d = Dino("Rimewaddle", PAL, "Avian", 0.62)
    d.joint("Body", "Root", (0, 0, 1.4))
    for i in range(4):                                         # Kugelbauch: zwei Achtecke, innen schmal und gross, aussen breit und klein
        d.box(f"bo{i}", (2.24, 1.36, 0.93), (0, 0, 1.36), "g", rot=pitch(45 * i))
        d.box(f"bq{i}", (1.78, 1.84, 0.74), (-0.02, 0, 1.32), "g", rot=pitch(45 * i))
    d.beam("bu", (-0.05, 0, 1.7), (-0.02, 0, 2.55), 1.4, 1.3, "g", up=(1, 0, 0))           # schmale Schultern
    d.beam("bv", (-0.05, 0, 2.2), (0.0, 0, 2.8), 1.1, 1.08, "g", up=(1, 0, 0))
    for i, (x, z, w, a) in enumerate(((0.6, 2.5, 0.8, 90), (0.82, 2.17, 0.98, -45), (1.13, 1.6, 1.16, 90), (1.13, 1.12, 1.16, 90), (0.81, 0.57, 0.98, 45))):
        d.box(f"bp{i}", ((0.5, 0.86, 0.45, 0.45, 0.86)[i], w, 0.14), (x, 0, z), "b", rot=pitch(a))
    # Hals und Kopf
    N = [(0.05, 0, 2.6), (0.2, 0, 3.15), (0.45, 0, 3.6)]
    d.joint("Neck", "Body", N[0])
    tube(d, "ne", N, [(0.88, 0.86), (0.76, 0.74)], "g", "Neck", up=(-1, 0, 0))
    d.beam("nb", (0.5, 0, 2.7), (0.62, 0, 3.25), 0.52, 0.16, "b", "Neck", up=(1, 0, 0), extend=0.1)
    k = dhead(d, (0.55, 0, 3.45), pitch(5), 1.12, parent="Neck", jaw_open=13, skull=(0.98, 0.98, 0.82), snout=(0.82, 0.56, 0.36),
              bridge=0.85, taper=0.76, nose="bump", brow=None, eye=1.5, eye_x=0.27, eye_z=0.5, round_eye=True, upper=2, lower=0, fang=1.2,
              tooth=0.1, jaw=(0.94, 0.17), cheek=False, top="gd", lip="b", under="b")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.1, s * 0.32, 0.74), (-0.95, s * 0.3, 0.55), 1.0, 0.22, 2, 26, (0, -1, 0), role="bd", tip_role="w")
        k.blade(f"oh{sd}", (-0.16, s * 0.46, 0.42), (-0.8, s * 1.05, 0.55), 0.5, (0.3, 0.2 * s, 1), 0.12, "gd")
        k.box(f"wa{sd}", (0.2, 0.06, 0.13), (0.42, s * 0.49, 0.13), "p")
    # Rückenzacken vom Kopf bis zum Kreuz
    for i, (x, z, v, j) in enumerate(((-0.25, 3.25, (-0.85, 0, 0.5), "Neck"), (-0.5, 2.6, (-0.85, 0, 0.5), "Body"), (-0.95, 1.95, (-1, 0, 0.45), "Body"))):
        p = (x, 0, z)
        blade(d, f"rz{i}", vsub(p, vmul(v, 0.25)), vadd(p, vmul(v, 0.6)), 0.55, (0, 1, 0), 0.2, "gd", j)
    kid_wing(d, (-0.35, 0.6, 2.5), (-0.75, 1.65, 4.0), [(-1.55, 3.4, 4.7), (-2.35, 3.0, 3.2)], (-0.9, 0.55, 1.75), 0.16, sag=-0.1)
    # Ärmchen nach vorne, Beine: Schritt (links vorne, rechts hinten, beide am Boden)
    for sd, s in SIDES:
        S, E, H = (0.2, 0.68 * s, 2.35), (0.55, 1.15 * s, 1.95), (1.1, 1.12 * s, 2.05)
        ja = f"ArmUpper{sd}"
        d.joint(ja, "Body", S)
        d.beam(f"ar{sd}", S, E, 0.36, 0.42, "g", ja, extend=0.2), d.beam(f"as{sd}", E, H, 0.28, 0.3, "g", ja, extend=0.15)
        for i in (0, 1):
            d.spike(f"ak{sd}{i}", 0.14, 0.26, vadd(H, (0.06, (i - 0.5) * 0.16, 0)), (1, (i - 0.5) * 0.5, -0.3), "w", ja)
        st = 0.42 if s > 0 else -0.12
        H, K, F = (-0.05, 0.8 * s, 1.15), (0.2 + st * 0.7, 0.96 * s, 0.62), (0.28 + st, 1.0 * s, 0.15)
        ju, jf = f"LegUpper{sd}", f"Foot{sd}"
        d.joint(ju, "Body", H), d.joint(jf, ju, F)
        d.beam(f"lt{sd}", H, K, 0.64, 1.0, "g", ju, up=(1, 0, 0), extend=0.3)                  # dicker Babyschenkel
        d.beam(f"lu{sd}", vlerp(H, K, 0.3), K, 0.7, 0.72, "g", ju, up=(1, 0, 0), extend=0.42)
        d.beam(f"ls{sd}", K, F, 0.5, 0.5, "g", ju, up=(1, 0, 0), extend=0.1)
        d.box(f"fo{sd}", (0.88, 0.66, 0.26), vadd(F, (0.2, 0, 0)), "gd", jf)
        for i in range(3):
            d.spike(f"fz{sd}{i}", 0.18, 0.28, vadd(F, (0.6, (i - 1) * 0.22, -0.03)), (1, (i - 1) * 0.2, -0.1), "w", jf)
    # Schwanz schwingt zur Seite
    T = smooth([(-0.75, 0, 1.0), (-1.7, -0.1, 0.55), (-2.6, -0.4, 0.5), (-3.2, -0.9, 1.0)], 4)
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2])
    js = ["Tail1", "Tail1", "Tail2", "Tail2"]
    tube(d, "ta", T, [(0.92, 0.84), (0.7, 0.62), (0.5, 0.46), (0.34, 0.32)], "g", js)
    for i in (1, 2, 3):
        blade(d, f"tz{i}", vadd(T[i], (0.12, 0, 0.18)), vadd(T[i], (-0.28, 0, 0.74 - 0.08 * i)), 0.42, (0, 1, 0), 0.18, "gd", js[i])
    v = norm(vsub(T[4], T[3]))
    sv = norm(cross((0, 1, 0), v))
    for i, y in enumerate((0.75, 0, -0.75)):                   # Schwanzspitze: dreilappiges Blatt
        blade(d, f"tf{i}", vadd(T[4], vmul(v, -0.1)), vadd(T[4], vmul(norm(vadd(v, vmul(sv, y))), 0.95 if i == 1 else 0.7)), 0.42, cross(v, sv), 0.16, "gd", "Tail2")
    return finish(d)

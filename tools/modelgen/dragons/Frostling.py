"""Frostling – Eis-Insel, Common, Grösse 2. Flauschiges weisses Drachenbaby mit Stummelflügeln.

Erkennungsmerkmal: aufrecht sitzendes, pummeliges Schneebaby mit dickem Flaumkragen, Eiszapfen-Hörnchen und winzigen
blauen Flügeln. Gelenke: Wing/WingTip (L/R).
"""
from dragons._bausteine import *

PAL = palette(
    (0.94, 0.97, 1.0),             # g   Schneeweiss
    light=(0.74, 0.88, 1.0),       # gl  Schneeschatten hellblau
    dark=(0.36, 0.68, 0.98),       # gd  Eisblau
    darker=(0.18, 0.40, 0.78),     # gdd Tiefblau
    belly=(1.0, 1.0, 1.0),         # b   Neuschnee
    belly_dark=(0.62, 0.86, 1.0),  # bd  Bauch, Zapfen hell
    mouth=(1.0, 0.60, 0.70),
    eye=(0.25, 0.85, 1.0),
)


def corner_eyes(d, k, W, z, e=1.0):
    """Augen über die Kopfkante: von vorne und von der Seite gross zu sehen."""
    d.remove(lambda p: p.name.startswith(tuple(k.pre + q for q in ("so", "ey", "pu", "sh", "bw"))))
    x1 = k.a["x1"]
    for sd, s in SIDES:
        k.box(f"ea{sd}", (0.4 * e, 0.4 * e, 0.46 * e), (x1 - 0.2 * e + 0.04, s * (W / 2 - 0.2 * e + 0.04), z), "am")
        k.box(f"eb{sd}", (0.27 * e, 0.27 * e, 0.33 * e), (x1 - 0.135 * e + 0.07, s * (W / 2 - 0.135 * e + 0.07), z - 0.02 * e), "k")
        k.box(f"ec{sd}", (0.1 * e, 0.1 * e, 0.1 * e), (x1 + 0.06, s * (W / 2 - 0.02 * e), z + 0.1 * e), "w")


def build():
    d = Dino("Frostling", PAL, "Raptor", 0.8)
    d.joint("Body", "Root", (-0.1, 0, 1.2))
    ball(d, "bo", (-0.1, 0, 1.2), 0.98, "g", stretch=(1, 1.02, 1.08), simple=True)
    d.box("bu", (1.0, 1.15, 1.75), (-0.1, 0, 1.25), "g")
    for i, (z, w, x) in enumerate(((1.7, 0.72, 0.78), (1.3, 0.92, 0.84), (0.9, 0.92, 0.84), (0.52, 0.7, 0.76))):   # Bauchplatten
        d.box(f"bp{i}", (0.2, w, 0.34), (x - 0.08, 0, z), "bd")
    # Hals mit Flaumkragen
    N = (0.05, 0, 2.15)
    d.joint("Neck", "Body", (0, 0, 2.0))
    d.box("ne", (0.9, 0.95, 0.6), (0.05, 0, 2.2), "g", "Neck")
    for r, (z, R0, L, W, n, off) in enumerate(((2.32, 0.5, 0.8, 0.72, 8, 0), (2.12, 0.5, 0.98, 0.85, 6, 30))):
        for i in range(n):
            a = math.radians(off + 360 * i / n)
            o = (math.cos(a), math.sin(a), 0)
            p = vadd((0.05, 0, z), vmul(o, R0))
            v = norm(vadd(o, (0, 0, -0.42 - 0.4 * r)))
            blade(d, f"fk{r}{i}", p, vadd(p, vmul(v, L)), W, norm(vadd(vmul(o, 0.5), (0, 0, 1))), 0.17, "b" if r == 0 else "gl", "Neck")
    k = dhead(d, (0.2, 0, 2.42), pitch(3), 1.2, parent="Neck", jaw_open=9, skull=(1.05, 1.16, 0.9), snout=(0.5, 0.72, 0.38),
              bridge=0.75, taper=0.92, nose=None, brow=None, upper=2, lower=0, tooth=0.09, fang=1.3, jaw=(0.94, 0.16),
              cheek=False, top="gl", lip="gl")
    corner_eyes(d, k, 1.16, 0.55, 1.02)
    for sd, s in SIDES:
        k.box(f"no{sd}", (0.1, 0.1, 0.08), (k.a["xe"] - 0.03, s * 0.18, 0.3), "gdd")
        k.box(f"wa{sd}", (0.2, 0.12, 0.15), (0.45, s * 0.56, 0.16), "p")
        crystal(d, f"ho{sd}", k.p((-0.08, s * 0.38, 0.82)), k.dir((-0.45, s * 0.4, 1)), 0.95, 0.26, "gd", "Head", tip_role="bd", cut=0.55)
        k.blade(f"oh{sd}", (-0.2, s * 0.5, 0.5), (-0.75, s * 1.05, 0.6), 0.4, (0.3, 0.2 * s, 1), 0.12, "gl")
    for i, (x, L) in enumerate(((0.3, 0.42), (0.0, 0.5))):       # Flaumschopf
        k.blade(f"sc{i}", (x, 0, 0.86), (x - 0.35, 0, 0.9 + L), 0.42, (0, 1, 0), 0.24, "b")
    # Rückenzacken
    for i, (x, z, v) in enumerate(((-0.95, 1.85, (-0.8, 0, 0.6)), (-1.05, 1.35, (-1, 0, 0.35)))):
        blade(d, f"rz{i}", (x + 0.1, 0, z), vadd((x, 0, z), vmul(v, 0.5)), 0.4, (0, 1, 0), 0.16, "gd")
    # Schwanz mit Eisspitze
    T = smooth([(-0.75, 0, 0.75), (-1.4, 0, 0.42), (-2.05, 0, 0.5), (-2.5, 0, 1.0)], 3)
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2])
    tube(d, "ta", T, [(0.72, 0.66), (0.52, 0.48), (0.36, 0.34)], "g", ["Tail1", "Tail1", "Tail2"])
    v = norm(vsub(T[3], T[2]))
    crystal(d, "ts", vadd(T[3], vmul(v, -0.08)), v, 0.75, 0.3, "gd", "Tail2", tip_role="bd", cut=0.6)
    for i, y in enumerate((0.7, -0.7)):
        blade(d, f"tf{i}", T[3], vadd(T[3], vmul(norm((v[0], y, v[2])), 0.6)), 0.34, (v[2], 0, -v[0]), 0.14, "b", "Tail2")
    # kleine Babyflügel (Flughaut)
    for sd, s in SIDES:
        S, E, A, B, C = (mirror(p, s) for p in ((-0.65, 0.5, 1.75), (-1.1, 1.15, 2.75), (-1.45, 2.15, 2.7), (-1.5, 1.75, 1.75), (-1.0, 0.85, 1.25)))
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", S), d.joint(jt, jw, E)
        d.beam(f"wa{sd}", S, E, 0.22, 0.22, "gd", jw, extend=0.15)
        d.beam(f"wb{sd}", E, A, 0.15, 0.15, "gd", jt, extend=0.1)
        tri(d, f"wm{sd}", E, A, B, 0.09, "bd", jt)
        tri(d, f"wn{sd}", E, B, S, 0.09, "bd", jw)
        tri(d, f"wo{sd}", S, B, C, 0.09, "bd", jw)
    # Ärmchen und Beinchen
    for sd, s in SIDES:
        S, E = (0.45, 0.72 * s, 1.55), (0.95, 0.68 * s, 1.15)
        d.joint(f"ArmUpper{sd}", "Body", S)
        d.beam(f"ar{sd}", S, E, 0.36, 0.36, "g", f"ArmUpper{sd}", extend=0.2)
        for i in (0, 1):
            d.spike(f"ak{sd}{i}", 0.13, 0.24, vadd(E, (0.12, (i - 0.5) * 0.18, -0.05)), (1, 0, -0.5), "gdd", f"ArmUpper{sd}")
        H, K, F = (0.05, 0.72 * s, 0.75), (0.45, 0.82 * s, 0.5), (0.5, 0.82 * s, 0.15)
        d.joint(f"LegUpper{sd}", "Body", H), d.joint(f"LegLower{sd}", f"LegUpper{sd}", K), d.joint(f"Foot{sd}", f"LegLower{sd}", F)
        d.beam(f"lt{sd}", H, K, 0.62, 0.8, "g", f"LegUpper{sd}", extend=0.3)
        d.box(f"ls{sd}", (0.46, 0.48, 0.42), (0.45, 0.82 * s, 0.35), "g", f"LegLower{sd}")
        d.box(f"fo{sd}", (0.82, 0.58, 0.28), vadd(F, (0.15, 0, 0)), "gl", f"Foot{sd}")
        for i in (0, 2):
            d.spike(f"fz{sd}{i}", 0.15, 0.24, vadd(F, (0.52, (i - 1) * 0.18, -0.04)), (1, 0, -0.15), "gdd", f"Foot{sd}")
    return finish(d)

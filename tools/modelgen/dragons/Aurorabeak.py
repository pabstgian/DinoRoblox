"""Aurorabeak – Hybrid Feuer + Eis, Rare, Grösse 3. Greifvogel-Drache im Sturzangriff mit Nordlicht-Schwingen.

Erkennungsmerkmal: Flügel hoch erhoben, ihre Schwungfedern leuchten wie ein Nordlicht (Grün, Türkis, Violett); Fänge weit nach vorne
gestreckt, Klauen und Schnabelspitze glühen. Weisser Federkragen, dunkler Hals als S-Bogen, eisblauer Leib.
Gelenke: Neck, Neck2, WingL/R, WingTipL/R, LegUpper/LegLower/Foot L/R, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.46, 0.78, 1.0),             # g   Eisblau
    light=(0.34, 1.0, 0.62),       # gl  Nordlicht grün
    dark=(0.15, 0.24, 0.62),       # gd  Nachtblau
    darker=(0.09, 0.12, 0.36),     # gdd
    belly=(0.96, 0.99, 1.0),       # b   Federkragen weiss
    belly_dark=(0.68, 0.38, 1.0),  # bd  Nordlicht violett
    mouth=(1.0, 0.46, 0.40),
    eye=(1.0, 0.48, 0.10),         # am  Glut
)


def build():
    d = Dino("Aurorabeak", PAL, "Avian", 0.41)
    d.joint("Body", "Root", (-0.2, 0, 3.0))
    # Leib schräg aufgerichtet: Hüfte unten hinten, Brust oben vorne
    B = [(-1.3, 0, 2.45), (-0.6, 0, 2.7), (0.45, 0, 3.4), (0.85, 0, 3.95)]
    torso(d, B, [(0.8, 0.74), (0.82, 0.78), (1.2, 1.25), (0.85, 0.85)], n=4, belly="b")
    N = smooth([(0.75, 0, 3.8), (1.4, 0, 4.3), (1.35, 0, 5.15), (1.95, 0, 5.75)], 4)
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[2])
    for i in range(4):
        w = (0.78, 0.66, 0.57, 0.52)[i]
        d.beam(f"ne{i}", N[i], N[i + 1], w, w, "gd", "Neck" if i < 2 else "Neck2", up=(-1, 0, 0.4), extend=0.3 * w)
    for i in (3,):                                               # Nackenfedern
        m = vlerp(N[i], N[i + 1], 0.5)
        blade(d, f"nz{i}", vadd(m, (-0.1, 0, 0)), vadd(m, (-0.85, 0, 0.1)), 0.42, (0, 1, 0), 0.12, "gl" if i == 2 else "bd", "Neck2")
    mane(d, "kr", vlerp(N[0], N[1], 0.55), norm(vsub(N[1], N[0])), (0, 0, 1), 0.3, 1.25, 6, 0.9, ("b",), "Neck", back=0.8, th=0.12)
    k = dhead(d, (2.12, 0, 5.62), pitch(-12), 1.0, parent="Neck2", jaw_open=20, skull=(0.9, 0.76, 0.58), snout=(0.85, 0.44, 0.36), bridge=0.85,
              taper=0.72, nose="flat", brow=26, eye=1.2, eye_z=0.56, upper=1, lower=0, fang=0.7, tooth=0.11, jaw=(0.86, 0.16), cheek=False,
              main="gd", top="gdd", lip="am", under="g", hook=0.34, socket="gdd")
    for sd, s in SIDES:                                             # kurze Hörner + Federohren
        k.horn(f"ho{sd}", (-0.15, s * 0.26, 0.5), (-0.8, s * 0.4, 0.75), 1.1, 0.19, 2, 22, (0, -1, 0), "b", "am", 0.55)
        k.blade(f"oh{sd}", (-0.2, s * 0.34, 0.3), (-1.0, s * 0.72, 0.25), 0.32, (0.3, 0, 1), 0.09, "gl")

    # Nordlicht-Schwingen: erhoben, breite Federn vom Handgelenk
    S, E, W = (0.35, 0.48, 3.75), (-0.15, 1.35, 4.35), (0.45, 2.3, 5.25)
    tips = [(-0.35, 3.5, 8.6), (-1.1, 4.7, 7.7), (-1.75, 5.1, 6.4), (-2.05, 4.5, 5.0)]
    nr = norm(cross(vsub(tips[0], W), vsub(tips[3], W)))
    for sd, s in SIDES:
        S_, E_, W_, n = (mirror(q, s) for q in (S, E, W, nr))
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", S_), d.joint(jt, jw, W_)
        d.beam(f"wu{sd}", S_, E_, 0.34, 0.36, "g", jw, extend=0.15)
        d.beam(f"wo{sd}", E_, W_, 0.28, 0.32, "g", jw, extend=0.15)
        d.spike(f"wn{sd}", 0.24, 0.6, W_, (0.9, 0.1 * s, 0.4), "am", jt)
        for i, t in enumerate(tips):                                # Schwungfedern, dicht überlappt
            t = mirror(t, s)
            v = vsub(t, W_)
            feather(d, f"wp{sd}{i}", vadd(W_, vmul(n, 0.05 * (i % 2))), v, n, vlen(v), 1.0, 0.08, "gl", "bd", jt, body=0.58)
        for i, (f, e) in enumerate(((0.1, (-2.15, 3.45, 4.0)), (0.5, (-2.05, 2.2, 3.35)), (0.95, (-1.8, 1.1, 2.9)))):    # Armfedern
            a = vlerp(W, S, f * 0.8)
            v = vsub(e, a)
            feather(d, f"wq{sd}{i}", vadd(mirror(a, s), vmul(n, 0.05 * (i % 2))), mirror(v, s), n, vlen(v), 1.0, 0.08, "g", "gl", jw, body=0.6)
        for i, f in enumerate((0.3,)):                         # Deckfedern nachtblau
            a = mirror(vlerp(W, E, f), s)
            blade(d, f"wd{sd}{i}", a, vadd(a, mirror((-1.3, 0.35, -0.05), s)), 1.15, n, 0.2, "gd", jw)
        # Fänge nach vorne gestreckt
        H, K, F = (-0.75, 0.38 * s, 2.5), (0.15, 0.55 * s, 1.95), (0.75, 0.62 * s, 1.25)
        jn = [f"{x}{sd}" for x in ("LegUpper", "LegLower", "Foot")]
        d.joint(jn[0], "Body", H), d.joint(jn[1], jn[0], K), d.joint(jn[2], jn[1], F)
        d.beam(f"lt{sd}", H, K, 0.5, 0.72, "g", jn[0], extend=0.2)
        d.beam(f"ls{sd}", K, F, 0.32, 0.34, "gd", jn[1], extend=0.15)
        for i, (x, y, z) in enumerate(((0.62, 0.3, 0.18), (0.68, 0, 0.2), (0.62, -0.3, 0.18), (-0.1, 0, -0.42))):
            q = vadd(F, (x * 0.7, y * 0.8, z * 0.7))
            d.beam(f"lz{sd}{i}", F, q, 0.19, 0.2, "gd", jn[2], extend=0.08)
            d.spike(f"lc{sd}{i}", 0.2, 0.5, q, (0.7, y * 0.5, -0.7) if i < 3 else (0.7, 0, -0.5), "am", jn[2])
    # Schwanz mit Federfächer
    T = smooth([(-1.25, 0, 2.45), (-2.3, 0, 1.95), (-3.4, 0, 1.85), (-4.4, 0, 2.35)], 4)
    J = ("Tail1", "Tail1", "Tail2", "Tail3")
    d.joint("Tail1", "Body", T[0]), d.joint("Tail2", "Tail1", T[2]), d.joint("Tail3", "Tail2", T[3])
    tube(d, "ta", T, [(0.62, 0.6), (0.48, 0.46), (0.36, 0.35), (0.27, 0.27)], "g", list(J))
    v = norm(vsub(T[4], T[3]))
    for i, (y, L, r) in enumerate(((0, 1.9, "bd"), (0.55, 1.6, "gl"), (-0.55, 1.6, "gl"))):
        u = norm(vadd(v, (0, y, 0)))
        blade(d, f"tf{i}", vadd(T[4], vmul(u, L)), vadd(T[4], vmul(u, -0.3)), 0.75, (0.55, 0, 1), 0.1, r, "Tail3")
    return finish(d, neon=("am", "bd"), never=("w", "ne", "kr", "ta", "tf", "hho"))

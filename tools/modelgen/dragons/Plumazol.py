"""Plumazol – Tempel-Insel, Epic, Grösse 5. Gefiederte Schlange mit zwei bunten Vogelflügeln.

Erkennungsmerkmal: schlängelt am Boden, das vordere Drittel aufgerichtet mit weit gespannten rot-gold-grünen Federflügeln,
Federkrone wie ein Fächer, Goldringe um den Leib, Federschweif. Gelenke: Tail1..4, Neck, Neck2, Wing/WingTip, Crown.
"""
from dragons._bausteine import *

PAL = palette(
    (0.10, 0.66, 0.72),            # g   Türkisblau
    light=(0.48, 0.86, 0.36),      # gl  Papageiengrün
    dark=(0.06, 0.44, 0.58),       # gd  Tiefblau
    darker=(0.06, 0.24, 0.38),     # gdd
    belly=(1.0, 0.90, 0.58),       # b   Hellgelb
    belly_dark=(1.0, 0.70, 0.14),  # bd  Gold
    mouth=(0.93, 0.22, 0.24),      # p   Scharlachrot
    mouth_dark=(0.62, 0.10, 0.16),
    eye=(1.0, 0.86, 0.25),
)


def build():
    d = Dino("Plumazol", PAL, "Pterosaur", 0.8)
    P = smooth([(-5.4, -0.2, 0.75), (-4.5, 0.75, 0.3), (-3.3, 0.6, 0.36), (-2.4, -0.55, 0.4), (-1.2, -0.75, 0.44), (-0.35, 0.05, 0.75),
                (0.1, 0.05, 1.7), (0.35, 0, 2.7), (0.95, 0, 3.6)], 14)
    S = serpent(d, P, lambda u: (0.3 + 0.52 * min(1, u * 2.2), 0.3 + 0.5 * min(1, u * 2.2)), body=(0.5, 0.78), tails=4, necks=2,
                ring=None, fin=None, extend=0.45)
    # Goldringe
    for i in (3, 6, 9, 11, 13):
        q = S[i]
        d.add(f"ri{i}", "box", (0.2, q["w"] * 1.22, q["h"] * 1.22), q["c"], cols(q["x"], q["y"], q["z"]), "bd", q["j"])
    # Federkamm auf dem Rücken (rot und grün im Wechsel)
    for i in range(2, 13):
        if i in (3, 6, 9, 11):
            continue
        q = S[i]
        a = vadd(q["c"], vmul(q["z"], q["h"] * 0.42))
        blade(d, f"rk{i}", a, vadd(a, vadd(vmul(q["z"], 0.5), vmul(q["x"], -0.5))), 0.46, q["y"], 0.12, "p" if i % 2 else "gl", q["j"])
    # Federschweif
    v = norm(vsub(P[0], P[1]))
    for i, a in enumerate((0, 32, -32)):
        w = rotate_about(v, (0, 0, 1), a)
        w = norm(vadd(w, (0, 0, 0.25)))
        feather(d, f"sw{i}", P[0], w, (0, 0, 1), 1.5 if i == 0 else 1.15, 0.38, 0.09, ("p", "gl", "gl")[i], "bd", S[0]["j"])

    # Kopf: schmal mit Hakenschnauze, Federkrone
    k = dhead(d, vadd(P[-1], (0.12, 0, -0.12)), pitch(-4), 1.12, parent=S[-1]["j"], jaw_open=18, skull=(0.9, 0.8, 0.66),
              snout=(0.86, 0.52, 0.36), bridge=0.8, taper=0.76, nose="flat", brow=18, eye=1.15, upper=3, lower=2, tooth=0.12, fang=1.2,
              hook=0.24, cheek=False, top="gd", lip="bd", socket="gdd")
    c = k.p((-0.12, 0, 0.6))
    d.joint("Crown", "Head", c)
    d.box("kr", (0.3, 0.92, 0.2), k.p((0.0, 0, 0.72)), "bd", "Crown", rot=pitch(-4))
    for i, a in enumerate((0, 34, -34, 68, -68)):
        t = math.radians(a)
        w = norm((-0.62, math.sin(t), math.cos(t)))
        feather(d, f"kf{i}", vadd(c, (0, math.sin(t) * 0.25, 0.05)), w, (1, 0, 0.5), (1.55, 1.4, 1.4, 1.05, 1.05)[i], 0.4, 0.09,
                ("p", "bd", "bd", "gl", "gl")[i], ("bd", "p", "p", "p", "p")[i], "Crown", body=0.66)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.05, s * 0.34, 0.5), (-0.7, s * 0.6, 0.1), 0.8, 0.18, 2, 20 * s, (0, 0, -1), "b", "w")
        k.blade(f"wf{sd}", (0.05, s * 0.36, 0.1), (-0.7, s * 0.75, -0.15), 0.36, (0.2, s, 0.3), 0.08, "gl")

    # Vogelflügel: weit gespannt, bunte Schwungfedern
    q = S[10]
    for sd, s in SIDES:
        A = vadd(q["c"], (-0.05, 0.3 * s, 0.35))
        E, W = vadd(A, (-0.35, 1.1 * s, 0.75)), vadd(A, (0.0, 2.1 * s, 1.35))
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, q["j"], A), d.joint(jt, jw, E)
        d.beam(f"wu{sd}", A, E, 0.36, 0.42, "g", jw, extend=0.25)
        d.beam(f"wo{sd}", E, W, 0.3, 0.34, "g", jt, extend=0.2)
        d.box(f"wr{sd}", (0.44, 0.44, 0.2), vlerp(E, W, 0.92), "bd", jt, rot=rot_to_dir(vsub(W, E)))
        nr = norm((0.8, -0.1 * s, 0.45))
        for i in range(6):                                     # Schwungfedern: aussen steil, innen nach hinten unten
            t = i / 5
            w = norm(((-0.15 - 0.55 * t), (1.0 - 0.72 * t) * s, 0.62 - 1.35 * t))
            a = vlerp(W, A, 0.78 * t)
            feather(d, f"wp{sd}{i}", vadd(a, vmul(nr, 0.05 * (i % 2) - 0.05)), w, nr, (2.5, 2.7, 2.55, 2.3, 2.0, 1.7)[i], 0.66, 0.08,
                    ("p", "p", "bd", "bd", "gl", "gl")[i], ("gdd", "bd", "p", "p", "bd", "gd")[i], jt if i < 3 else jw, body=0.66)
        for i in range(3):                                     # Deckfedern
            a = vlerp(W, A, 0.12 + 0.3 * i)
            w = norm((-0.5, (0.55 - 0.2 * i) * s, -0.5 - 0.1 * i))
            blade(d, f"wd{sd}{i}", vadd(a, vmul(nr, 0.1)), vadd(vadd(a, vmul(nr, 0.1)), vmul(w, 1.15)), 0.85, nr, 0.12, "gd" if i % 2 else "g",
                  jt if i == 0 else jw)
    return finish(d, never=("kf", "wp"))

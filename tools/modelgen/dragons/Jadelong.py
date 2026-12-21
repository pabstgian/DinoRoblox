"""Jadelong – Tempel-Insel, Mythic, Grösse 9. Langer Festival-Drache aus Jade und Gold. BEISPIEL für alle Schlangendrachen.

Erkennungsmerkmal: der Körper schwebt in grossen Wellen, Löwentanz-Kopf mit rotem Mähnenkranz, Geweih, langen Barteln
und der leuchtenden Perle vor dem Maul. Gelenke: Tail1..4, Neck, Neck2, Pearl.
"""
from dragons._bausteine import *

PAL = palette(
    (0.14, 0.66, 0.48),            # g   Jade
    light=(1.0, 0.80, 0.28),       # gl  Gold hell (Zacken)
    dark=(0.08, 0.46, 0.38),       # gd  Jade dunkel
    darker=(0.05, 0.27, 0.25),     # gdd
    belly=(1.0, 0.92, 0.66),       # b   Elfenbein
    belly_dark=(0.93, 0.62, 0.16), # bd  Gold
    mouth=(0.93, 0.20, 0.18),      # p   Festrot
    mouth_dark=(0.62, 0.08, 0.12),
    eye=(1.0, 0.95, 0.55),         # am  Perlenlicht
)


def build():
    d = Dino("Jadelong", PAL, "Sprawler", 1.0)
    P = smooth([(-6.0, 0.4, 4.4), (-5.0, 0.9, 3.0), (-3.7, 0.5, 2.0), (-2.4, -0.7, 2.9), (-1.2, -0.8, 4.3),
                (0.3, 0.2, 4.2), (1.2, 0.9, 2.8), (2.4, 0.5, 2.0), (3.6, -0.3, 2.9), (4.1, 0, 4.3)], 18)
    S = serpent(d, P, lambda u: (0.42 + 0.72 * min(1, u * 2.4) ** 0.8, 0.42 + 0.72 * min(1, u * 2.4) ** 0.8),
                body=(0.42, 0.68), tails=4, necks=2, fin="p", fin_h=0.42, side=None)
    for i in range(4, 17, 2):                                  # Goldmünzen an den Seiten
        q = S[i]
        for sd, s in SIDES:
            gem(d, f"mu{i}{sd}", q["at"](0.08, s * (q["w"] * 0.55 + 0.03), 0.08), q["x"], q["y"], 0.7, 0.1, "bd", q["j"])
    # Schwanzquaste: Flamme aus roten und goldenen Klingen
    v = norm(vsub(P[0], P[1]))
    for i, (a, L) in enumerate(((0, 1.7), (28, 1.35), (-28, 1.35), (55, 0.95), (-55, 0.95))):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
        w = norm(vadd(vmul(v, c), vmul(cross((0, 1, 0), v), s)))
        blade(d, f"qu{i}", P[0], vadd(P[0], vmul(w, L)), 0.55, (0, 1, 0), 0.16, "p" if i % 2 == 0 else "gl", S[0]["j"])

    # Kopf
    N = P[-1]
    k = dhead(d, vadd(N, (0.35, 0, -0.05)), pitch(4), 1.55, parent=S[-1]["j"], jaw_open=20, skull=(0.95, 1.05, 0.72),
              snout=(1.0, 0.82, 0.42), bridge=0.6, taper=0.95, nose=None, brow=12, eye=1.35, eye_z=0.62, round_eye=True,
              upper=4, lower=3, fang=1.5, jaw=(0.94, 0.24), lip="p", cheek=False)
    xe = k.a["xe"]
    k.box("nz", (0.34, 0.62, 0.36), (xe - 0.12, 0, 0.52), "p")                 # Knollennase
    for sd, s in SIDES:
        k.box(f"nf{sd}", (0.26, 0.24, 0.24), (xe - 0.14, s * 0.4, 0.42), "bd")
        k.box(f"bb{sd}", (0.62, 0.26, 0.2), (0.32, s * 0.42, 0.86), "b", r=pitch(-14))   # buschige Brauen
        k.blade(f"bc{sd}", (0.1, s * 0.5, 0.86), (-0.45, s * 0.72, 1.12), 0.3, (0, s, 0.4), 0.12, "b")
        antler(d, f"ge{sd}", k.p((-0.12, s * 0.28, 0.72)), (-0.75, 0.32 * s, 0.75), 2.0, 0.24, "bd", "b", side=s)
        k.blade(f"oh{sd}", (-0.12, s * 0.5, 0.5), (-0.55, s * 1.05, 0.62), 0.36, (0.4, 0, 1), 0.1, "gl")
        a = k.p((xe - 0.2, s * 0.45, 0.25))
        whisker(d, f"ba{sd}", smooth([a, vadd(a, (0.5, 0.75 * s, 0.35)), vadd(a, (0.1, 1.5 * s, 0.1)),
                                      vadd(a, (-0.9, 1.9 * s, -0.7)), vadd(a, (-1.7, 1.7 * s, -0.5))], 5), 0.15, "bd",
                tip_role="p")
    for i, y in enumerate((-0.2, 0, 0.2)):                                      # Kinnbart
        k.blade(f"kb{i}", (0.85 - 0.1 * abs(i - 1), y, -0.24), (0.55, y * 1.4, -1.0 + 0.15 * abs(i - 1)), 0.28,
                (1, 0, 0.3), 0.1, "b", jaw=True)
    mane(d, "ma", k.p((-0.3, 0, 0.34)), k.dir((1, 0, 0)), (0, 0, 1), 0.62, 1.25, 11, 0.62, ("p", "bd"), "Head", back=0.8)
    # Perle mit Lichtkranz: schwebt gewollt vor dem Maul
    c = vadd(k.p((xe + 0.75, 0, 0.0)), (0.35, 0, 0.1))
    d.joint("Pearl", "Head", c)
    d.box("pe", (0.62, 0.62, 0.62), c, "am", "Pearl")
    d.box("pe2", (0.62, 0.62, 0.62), c, "am", "Pearl", rot=mmul(yaw(45), roll(45)))
    for i in range(5):
        a = math.radians(90 + 72 * i)
        o = (0, math.cos(a), math.sin(a))
        blade(d, f"pf{i}", vadd(c, vmul(o, 0.3)), vadd(c, vadd(vmul(o, 0.85), (-0.2, 0, 0.12))), 0.32, (1, 0, 0), 0.08,
              "p", "Pearl")
    # vier kurze Beine mit goldenen Krallen, greifen in die Luft
    for q, nm, pre in ((S[8], ("LegUpper", "LegLower", "Foot"), "l"), (S[13], ("FrontUpper", "FrontLower", "FrontFoot"), "v")):
        for sd, s in SIDES:
            H = q["at"](0, s * q["w"] * 0.45, -0.25)
            K = vadd(H, (-0.3, 0.55 * s, -0.45))
            F = vadd(K, (0.45, 0.2 * s, -0.5))
            js = [f"{x}{sd}" for x in nm]
            d.joint(js[0], q["j"], H), d.joint(js[1], js[0], K), d.joint(js[2], js[1], F)
            d.beam(f"{pre}t{sd}", H, K, 0.42, 0.46, "g", js[0], extend=0.2)
            d.beam(f"{pre}s{sd}", K, F, 0.3, 0.32, "gd", js[1], extend=0.15)
            d.box(f"{pre}f{sd}", (0.46, 0.4, 0.2), F, "bd", js[2])
            for i in range(3):
                d.spike(f"{pre}c{sd}{i}", 0.13, 0.38, vadd(F, (0.18, (i - 1) * 0.14, -0.03)), (1, (i - 1) * 0.35, -0.5), "b", js[2])
    return finish(d, never=("ge", "ma", "ba"))

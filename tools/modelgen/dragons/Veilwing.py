"""Veilwing – Eis-Insel (Tiefsee), Epic, Grösse 5. Eleganter Flugdrache mit sehr langen Schleierflügeln.

Erkennungsmerkmal: schlanker Leib im Steigflug, von den Flügelarmen wehen lange, spitz auslaufende Schleier (Rosa ->
Violett) weit nach hinten unten, am Schwanz drei leuchtende Bänder. Gelenke: Wing/WingTip, Ribbon1..3, LegUpper/Foot.
"""
from dragons._bausteine import *

PAL = palette(
    (0.86, 0.42, 0.80),            # g   Orchidee
    light=(1.0, 0.72, 0.90),       # gl  Rosa Schleier
    dark=(0.52, 0.28, 0.80),       # gd  Violett
    darker=(0.25, 0.13, 0.46),     # gdd
    belly=(1.0, 0.94, 0.98),       # b   Perlweiss
    belly_dark=(0.72, 0.62, 1.0),  # bd  Flieder
    mouth=(0.95, 0.32, 0.52),
    eye=(0.42, 1.0, 0.98),         # am  Eislicht
)


def build():
    d = Dino("Veilwing", PAL, "Pterosaur", 0.6)
    P = smooth([(-4.4, 0, 1.9), (-3.3, 0, 2.1), (-2.1, 0, 2.75), (-0.8, 0, 3.5), (0.35, 0, 4.1), (1.05, 0, 4.9), (1.45, 0, 5.8),
                (2.15, 0, 6.35)], 13)
    W = [0.2, 0.3, 0.42, 0.55, 0.72, 0.92, 1.02, 0.95, 0.72, 0.56, 0.5, 0.46, 0.44]
    S = serpent(d, P, lambda u: (W[min(12, int(u * 13))], W[min(12, int(u * 13))]), body=(0.36, 0.64), tails=3, necks=3,
                ring=None, fin="gl", fin_h=0.55, belly="b", up=norm((-0.5, 0, 1)))
    k = dhead(d, (2.2, 0, 6.2), pitch(-8), 1.0, parent=S[-1]["j"], jaw_open=12, skull=(0.9, 0.8, 0.62), snout=(1.05, 0.46, 0.3),
              bridge=0.9, taper=0.7, nose="flat", brow=12, eye=1.2, upper=3, lower=2, cheek=False)
    for sd, s in SIDES:                                        # geschwungene lange Hörner, Schleierohren
        k.horn(f"ho{sd}", (-0.1, s * 0.26, 0.55), (-0.7, s * 0.3, 0.8), 1.7, 0.2, 4, -16, (0, -1, 0), "bd", "b", taper=0.4)
        k.blade(f"oh{sd}", (-0.15, s * 0.38, 0.4), (-1.35, s * 1.0, 0.1), 0.4, (0.3, 0, 1), 0.07, "gl")
    k.box("ju", (0.18, 0.18, 0.08), (0.42, 0, 0.62), "am", r=mmul(pitch(-20), yaw(45)))

    # Schleierflügel
    for sd, s in SIDES:
        A = [mirror(p, s) for p in ((0.2, 0.4, 4.15), (0.55, 1.2, 5.0), (0.6, 2.1, 5.75), (0.25, 3.1, 6.2), (-0.45, 4.1, 6.3), (-1.3, 4.95, 6.05))]
        j1, j2 = f"Wing{sd}", f"WingTip{sd}"
        d.joint(j1, "Body", A[0]), d.joint(j2, j1, A[2])
        for i in range(5):
            w = 0.34 - 0.045 * i
            d.beam(f"wa{sd}{i}", A[i], A[i + 1], w, w, "g" if i < 2 else "gd", j1 if i < 2 else j2, extend=0.1)
        d.spike(f"wk{sd}", 0.2, 0.6, A[2], (0.7, 0.1 * s, 0.7), "b", j2)
        D = [mirror(p, s) for p in ((-0.75, 0.0, -1.0), (-1.2, 0.1, -1.7), (-1.55, 0.3, -2.1), (-1.8, 0.55, -2.35), (-1.95, 0.85, -2.2), (-1.9, 1.0, -1.7))]
        for i in range(5):
            jn = j1 if i < 2 else j2
            a, b = A[i], A[i + 1]
            a2, b2 = vadd(a, D[i]), vadd(b, D[i + 1])
            r = "gl" if i % 2 == 0 else "bd"
            tri(d, f"va{sd}{i}", a, b, b2, 0.07, r, jn), tri(d, f"vb{sd}{i}", a, b2, a2, 0.07, r, jn)
            m = vlerp(a2, b2, 0.5)                             # langer, spitzer Schleierzipfel
            e = vadd(m, vadd(vmul(vlerp(D[i], D[i + 1], 0.5), (0.95, 1.05, 1.15, 1.2, 1.1)[i]), (-0.55, 0, 0.25)))
            tri(d, f"vc{sd}{i}", a2, b2, e, 0.07, "gd" if i % 2 == 0 else "g", jn)
        for i in range(1, 5):                                  # Leuchtadern
            d.beam(f"vl{sd}{i}", A[i], vadd(A[i], D[i]), 0.09, 0.12, "am", j1 if i < 2 else j2)
        # angelegte Hinterbeine
        H, K, F = (mirror(p, s) for p in ((-1.1, 0.35, 3.1), (-1.0, 0.6, 2.35), (-1.65, 0.62, 1.85)))
        d.joint(f"LegUpper{sd}", "Body", H), d.joint(f"Foot{sd}", f"LegUpper{sd}", F)
        d.beam(f"lt{sd}", H, K, 0.42, 0.5, "g", f"LegUpper{sd}", extend=0.15)
        d.beam(f"ls{sd}", K, F, 0.26, 0.3, "gd", f"LegUpper{sd}", extend=0.12)
        for i in range(3):
            d.spike(f"lc{sd}{i}", 0.16, 0.5, F, (-0.8 + 0.2 * i, (i - 1) * 0.35, -0.6), "b", f"Foot{sd}")
    # leuchtende Schwanzbänder
    t = P[0]
    for r, (y, z, L, w) in enumerate(((0, 0.35, 3.6, 0.42), (0.5, -0.05, 3.0, 0.32), (-0.5, -0.05, 3.0, 0.32))):
        jn = f"Ribbon{r + 1}"
        d.joint(jn, "Tail3", t)
        nr = (0, 0.35 * (1 if y >= 0 else -1), 1)
        Q = [vadd(t, (0.1, 0, 0))]
        for i in range(1, 6):
            u = i / 5
            Q.append(vadd(t, (-L * u, y * 1.6 * u + 0.12 * math.sin(3 * i), z * u * 1.2 + 0.34 * math.sin(2.2 * u * math.pi + r) * u ** 0.5)))
        for i in range(4):
            plate(d, f"rb{r}{i}", Q[i], vlerp(Q[i + 1], Q[i], -0.04), w * (0.6 + 0.4 * min(1, i / 1.5)), 0.09, nr, "am" if i % 2 == 0 else "gl", jn)
        blade(d, f"rc{r}", Q[4], Q[5], w, nr, 0.09, "am", jn)
    return finish(d, never=("rb", "rc", "v", "hho"))

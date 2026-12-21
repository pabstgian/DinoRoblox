"""Jadefin – Tempel-Insel, Rare, Grösse 4. Fliegender Koi-Drache: langer geschuppter Leib in S-Linie, Schleierflossen als Flügel.

Erkennungsmerkmal: perlweisser Leib mit Jade- und Orange-Schuppen, grosse Schleierflügel, geteilter Schleierschwanz, zwei kurze Barteln.
Vier kleine Krallenbeine. Gelenke: Wing/WingTip (Schleierflügel), FlipperFront (Vorderbeine), LegUpper (Hinterbeine),
Tail1..3, TailUp/TailDown (Schwanzschleier), Dorsal, Neck, Neck2.
"""
from dragons._bausteine import *

PAL = palette(
    (0.96, 0.95, 0.88),            # g   Perlweiss
    light=(0.62, 0.92, 0.79),      # gl  Jade hell (Schleier)
    dark=(0.18, 0.72, 0.56),       # gd  Jade
    darker=(0.09, 0.42, 0.38),     # gdd Jade tief
    belly=(1.0, 0.86, 0.62),       # b   Pfirsich
    belly_dark=(1.0, 0.48, 0.24),  # bd  Koi-Orange
    mouth=(0.95, 0.48, 0.46),
    eye=(1.0, 0.80, 0.22),
)


def veil(d, name, root, tips, js, roles, sag=0.3, th=0.06):
    """Schleierflosse: Fächer aus Dreiecken mit gezacktem Rand. js = Gelenk je Abschnitt (oder eins)."""
    for i in range(len(tips) - 1):
        a, b = tips[i], tips[i + 1]
        j = js if isinstance(js, str) else js[i]
        m = vlerp(vlerp(a, b, 0.5), root, sag)
        tri(d, f"{name}{i}a", root, a, m, th, roles[i % len(roles)], j)
        tri(d, f"{name}{i}b", root, m, b, th, roles[(i + 1) % len(roles)], j)


def slim(d, *names):
    """Unsichtbare oder winzige Kopfteile weglassen (Common bleibt schlicht)."""
    d.remove(lambda p: p.name.startswith(names))


def build():
    d = Dino("Jadefin", PAL, "MarineReptile", 0.65)
    P = smooth([(-5.4, 0.0, 3.5), (-4.4, 0.25, 2.8), (-3.2, 0.3, 2.35), (-2.0, 0.0, 2.55), (-0.8, 0, 2.95), (0.4, 0, 3.0), (1.4, 0, 3.05),
                (2.05, 0, 3.6), (2.15, 0, 4.4), (2.6, 0, 5.0)], 13)

    def size(u):
        if u < 0.42:
            w = 0.26 + 0.54 * u / 0.42
            return w, w * 1.05
        t = math.exp(-((u - 0.62) / 0.12) ** 2)                # Brust
        return 0.54 + 0.5 * t, 0.56 + 0.62 * t
    S = serpent(d, P, size, body=(0.42, 0.7), tails=3, necks=2, ring=None, fin=None, extend=0.45)
    for i, q in enumerate(S):                                  # grosse Karpfenschuppen
        if i < 3 or i > 9:
            continue
        for sd, s in SIDES:
            for r, zz in enumerate((0.2, -0.24) if 6 <= i <= 8 else (0.14 if i % 2 else -0.1,)):
                p = vadd(q["c"], vadd(vmul(q["y"], s * q["w"] * 0.51), vadd(vmul(q["z"], zz * q["h"]), vmul(q["x"], 0.3 * r * q["L"]))))
                gem(d, f"sc{sd}{i}{r}", p, q["x"], q["y"], min(0.66, q["h"] * 0.66), 0.1, ("gd", "bd", "gl", "gd", "gl")[(i * 2 + r * 3) % 5], q["j"])
    # Schleierschwanz: oberer und unterer Lappen
    r = vadd(P[0], (0.1, 0, 0))
    lt = S[0]["j"]
    d.joint("TailUp", lt, r), d.joint("TailDown", lt, r)
    veil(d, "su", r, [vadd(r, v) for v in ((-0.4, 0.05, 1.8), (-1.6, 0.3, 1.9), (-2.1, 0.4, 0.8))], "TailUp", ("gl", "gd"), 0.16)
    veil(d, "sd", r, [vadd(r, v) for v in ((-2.1, -0.35, 0.3), (-1.9, -0.4, -0.95), (-0.8, -0.15, -1.2))], "TailDown", ("bd", "gl"), 0.16)
    # Rückensegel und Nackenzacken
    d.joint("Dorsal", "Body", S[6]["at"](0, 0, S[6]["h"] * 0.4))
    for i, n in enumerate((3, 4, 5, 6, 10)):
        q = S[n]
        L = 0.75 if n < 5 else 0.95 if n < 7 else 0.6
        blade(d, f"nz{i}", q["at"](0.15, 0, q["h"] * 0.42), q["at"](-0.55, 0, q["h"] * 0.5 + L * 0.85), 0.72 if n < 8 else 0.55, (0, 1, 0), 0.11,
              "bd" if i % 2 else "gd", "Dorsal" if n in (5, 6) else q["j"])
    # Kopf: Drachenschnauze, Hörner, kurze Barteln
    k = dhead(d, vadd(P[-1], (0.1, 0, -0.18)), pitch(-8), 1.2, parent=S[-1]["j"], jaw_open=16, skull=(0.88, 0.82, 0.64),
              snout=(0.95, 0.54, 0.32), bridge=0.7, taper=0.78, nose="bump", brow=16, eye=1.15, eye_x=0.2, eye_z=0.54, upper=2, lower=1,
              tooth=0.11, fang=1.3, cheek=False, top="bd", lip="bd", socket="gdd")
    xe = k.a["xe"]
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.12, s * 0.26, 0.6), (-0.85, s * 0.35, 0.55), 1.3, 0.2, 2, -22, (0, 1, 0), "gdd", "gl")
        k.blade(f"oh{sd}", (-0.15, s * 0.4, 0.32), (-0.95, s * 0.9, 0.3), 0.46, (0.3, 0, 1), 0.08, "gd")
        a = k.p((xe - 0.2, s * 0.22, 0.2))
        whisker(d, f"ba{sd}", smooth([a, vadd(a, (0.0, 0.4 * s, 0.12)), vadd(a, (-0.45, 0.72 * s, 0.42))], 2), 0.11, "bd")
    # Schleierflügel: gross, nach hinten oben geschwungen
    for sd, s in SIDES:
        A, E, W = (mirror(p, s) for p in ((0.95, 0.45, 3.35), (0.6, 1.15, 4.1), (0.75, 1.95, 4.85)))
        jn, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jn, "Body", A), d.joint(jt, jn, W)
        d.beam(f"bw{sd}", A, E, 0.28, 0.28, "gd", jn, extend=0.14)
        d.beam(f"bx{sd}", E, W, 0.22, 0.22, "gd", jn, extend=0.12)
        T = [mirror(p, s) for p in ((-0.35, 3.6, 6.6), (-1.95, 4.0, 5.2), (-2.15, 2.5, 3.75))]
        for i, t in enumerate(T):
            d.beam(f"by{sd}{i}", W, t, 0.12, 0.12, "gdd", jt, extend=0.04)
        veil(d, f"bf{sd}", W, T, jt, ("gl", "gd", "bd"), 0.14)
        Ro = mirror((-0.75, 0.4, 3.2), s)
        for i, (a, b, c, r) in enumerate(((W, T[2], E, "gl"), (E, T[2], Ro, "gd"), (E, Ro, A, "gl"))):
            tri(d, f"bg{sd}{i}", a, b, c, 0.06, r, jn)
        # kleine Krallenbeine, im Flug angezogen
        for nm, pre, H, K, F, w in (("FlipperFront", "v", (0.75, 0.45, 2.75), (0.45, 0.68, 2.15), (1.0, 0.68, 1.85), 0.4),
                                    ("LegUpper", "l", (-1.5, 0.35, 2.5), (-1.3, 0.6, 1.85), (-1.95, 0.6, 1.5), 0.42)):
            H, K, F = (mirror(p, s) for p in (H, K, F))
            j = nm + sd
            d.joint(j, "Body", H)
            d.beam(f"{pre}a{sd}", H, K, w, w * 1.2, "g", j, up=(1, 0, 0), extend=0.16)
            d.beam(f"{pre}b{sd}", K, F, w * 0.62, w * 0.62, "gd", j, extend=0.12)
            for t in range(2):
                d.spike(f"{pre}c{sd}{t}", 0.18, 0.46, vadd(F, (-0.05, (t - 0.5) * 0.16, 0)), norm((0.8, (t - 0.5) * 0.5, -0.6)), "bd", j)
    slim(d, "hroof", "hju")
    d.remove(lambda p: p.name in ("su0", "su1", "su2"))        # Bauchplatten am dünnen Schwanz
    return finish(d, never=("by", "bw", "bx", "su", "sd"))

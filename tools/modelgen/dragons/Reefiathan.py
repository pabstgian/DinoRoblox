"""Reefiathan – Hybrid Leviafrost + Coralwyrm, Mythic. Meeresschildkröten-Drache, der durch die Luft schwimmt.

Erkennungsmerkmal: auf dem flachen Panzer wächst ein lebendes Riff mit Geweihkoralle, Fächerkoralle, Röhrenkorallen und leuchtenden
Anemonen. Vier grosse Paddelflossen als Flügel, langer S-Hals, zwei Röhrenkorallen als Hörner, kurzer Flossenfächer.
Gelenke: Neck..Neck3, FlipperFront/FlipperFrontTip, FlipperBack (L/R), Anemone1/2, Tail1, Tail2.
"""
from dragons._bausteine import *

PAL = palette(
    (0.12, 0.72, 0.74),            # g   Türkis
    light=(0.52, 0.93, 0.88),      # gl  helles Türkis
    dark=(0.07, 0.46, 0.60),       # gd  Meerblau
    darker=(0.06, 0.24, 0.40),     # gdd Tiefsee
    belly=(1.0, 0.93, 0.76),       # b   Sand
    belly_dark=(1.0, 0.43, 0.22),  # bd  Korallenorange
    mouth=(1.0, 0.45, 0.68),       # p   Korallenrosa
    mouth_dark=(0.60, 0.28, 0.80), # pd  Fächerviolett
    eye=(1.0, 0.92, 0.35),         # am  Anemonengelb
)


def leib(d, Q, n, hip, chest, bevel=1.0, **kw):
    """Körper aus Stützpunkten (x, y, z, Breite, Höhe) Schwanzspitze -> Kopf; hip/chest = Index von Hüfte und Halsansatz."""
    pts = [q[:3] for q in Q]
    acc = [0.0]
    for a, b in zip(pts, pts[1:]):
        acc.append(acc[-1] + vlen(vsub(b, a)))
    U = [a / acc[-1] for a in acc]

    def size(u):
        for i in range(len(Q) - 1):
            if u <= U[i + 1] or i == len(Q) - 2:
                f = min(1.0, max(0.0, (u - U[i]) / (U[i + 1] - U[i])))
                return tuple(Q[i][k] + (Q[i + 1][k] - Q[i][k]) * f for k in (3, 4))
    S = serpent(d, smooth(pts, n), size, body=(U[hip], U[chest]), **kw)
    for i, q in enumerate(S):                                    # Flanken runden
        if q["w"] > bevel:
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), "g", q["j"])
    return S


def eyes(d, k, W, e=1.2, z=0.36, pre="h"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:len(pre) + 2] in tuple(pre + q for q in ("so", "ey", "pu", "sh")))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.065 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def quad(d, name, a, b, c, e, th, role, j, mat=None):
    """Viereck a-b-c-e als zwei Dreiecke."""
    tri(d, name + "p", a, b, c, th, role, j, mat=mat), tri(d, name + "q", a, c, e, th, role, j, mat=mat)


def anemone(d, i, c, r, L, n=7):
    """Anemone: Sockel und ein Kranz weicher Fangarme mit leuchtenden Spitzen."""
    j = f"Anemone{i}"
    d.joint(j, "Body", c)
    d.box(f"an{i}b", (r * 1.7, r * 1.7, 0.5), vadd(c, (0, 0, 0.1)), "pd", j, rot=yaw(20))
    for q in range(n):
        a = math.radians(360 * q / (n - 1)) if q else 0
        v = norm((math.cos(a) * 0.62, math.sin(a) * 0.62, 1)) if q else (0, 0, 1)
        p = vadd(c, (r * 0.62 * math.cos(a) if q else 0, r * 0.62 * math.sin(a) if q else 0, 0.3))
        m = vadd(p, vmul(v, L))
        d.beam(f"an{i}s{q}", p, m, 0.22, 0.22, "p", j, up=(1, 0.1, 0))
        d.box(f"an{i}t{q}", (0.32,) * 3, m, "am", j, rot=mmul(yaw(45), pitch(35)))


def flosse(d, n, sd, s, V, H, js, roles, spar=0.5):
    """Paddelflosse: Vorderkante V, Hinterkante H (linke Seite), je Feld ein Viereck, am Ende eine Spitze."""
    V, H = [mirror(p, s) for p in V], [mirror(p, s) for p in H]
    for i in range(len(V) - 1):
        w = spar * (1 - 0.2 * i)
        d.beam(f"{n}s{sd}{i}", V[i], V[i + 1], w, w * 0.8, "g" if i == 0 else "gd", js[i], extend=0.15)
        if i < len(H) - 1:
            quad(d, f"{n}m{sd}{i}", V[i], V[i + 1], H[i + 1], H[i], 0.16, roles[i], js[i])
        else:
            tri(d, f"{n}m{sd}{i}", V[i], V[i + 1], H[-1], 0.16, roles[i], js[i])


def build():
    d = Dino("Reefiathan", PAL, "MarineReptile", 0.65)
    Q = [(-4.9, 0, 3.3, 0.55, 0.45), (-3.4, 0, 3.2, 1.1, 0.8), (-1.5, 0, 3.2, 1.6, 1.1), (0.6, 0, 3.3, 1.6, 1.2), (2.0, 0, 3.35, 1.35, 1.25), (3.2, 0, 3.7, 1.08, 1.08),
         (3.85, 0, 4.7, 0.9, 0.92), (3.75, 0, 5.9, 0.8, 0.82), (3.95, 0, 7.0, 0.74, 0.76), (4.8, 0, 7.7, 0.72, 0.74)]
    S = leib(d, Q, 14, 1, 4, bevel=9, tails=1, necks=3, ring=None, fin=None, belly="b")
    d.remove(lambda p: p.name in ("su1", "su2", "su3", "su4", "su5"))
    k = dhead(d, vadd(Q[-1][:3], (0.0, 0, -0.2)), pitch(-4), 1.55, parent=S[-1]["j"], jaw_open=16, skull=(0.95, 0.9, 0.62), snout=(1.0, 0.58, 0.34),
              bridge=0.75, taper=0.78, nose="bump", brow=12, eye=1.2, upper=2, lower=1, fang=1.1, top="gd", lip="b", under="b", cheek=False)
    d.remove(lambda p: p.name in ("hroof", "hbrt", "hju"))
    eyes(d, k, 0.9, 1.25, 0.36)
    for sd, s in SIDES:                                          # Röhrenkorallen als Hörner
        for i, (x, y, L, w, r) in enumerate(((-0.12, 0.3, 1.25, 0.3, "bd"), (-0.36, 0.42, 0.8, 0.24, "p"))):
            a, v = k.p((x, s * y, 0.5)), norm(k.dir((-0.55, s * (0.28 + 0.3 * i), 1)))
            e = vadd(a, vmul(v, L * 1.55))
            d.beam(f"ro{sd}{i}", a, e, w * 1.55, w * 1.55, r, "Head", up=(1, 0, 0.2))
            d.beam(f"rr{sd}{i}", vadd(e, vmul(v, -0.1)), vadd(e, vmul(v, 0.16)), w * 2.0, w * 2.0, r, "Head", up=(1, 0, 0.2))
            d.beam(f"rl{sd}{i}", vadd(e, vmul(v, 0.1)), vadd(e, vmul(v, 0.19)), w * 1.3, w * 1.3, "gdd", "Head", up=(1, 0, 0.2))
        k.blade(f"oh{sd}", (-0.15, s * 0.42, 0.25), (-0.8, s * 1.05, 0.1), 0.46, (0.35, 0, 1), 0.1, "gl")
    # Panzer: Rand, Kuppel, Bauchplatte
    c = (-0.9, 0, 3.55)
    for i, (x, y, z, h, r) in enumerate(((5.9, 2.3, 0.0, 0.5, "gd"), (4.9, 3.9, 0.0, 0.54, "gd"), (3.3, 4.9, 0.0, 0.58, "gd"), (5.0, 2.0, 0.5, 0.62, "g"), (4.0, 3.3, 0.5, 0.66, "g"),
                                         (2.6, 4.1, 0.5, 0.58, "g"), (3.7, 1.5, 1.0, 0.5, "gl"), (2.5, 2.5, 1.0, 0.54, "gl"), (4.6, 2.2, -0.5, 0.6, "b"), (3.2, 3.5, -0.42, 0.5, "b"))):
        d.box(f"pa{i}", (x, y, h), vadd(c, (0, 0, z)), r)
    for sd, s in SIDES:
        for i, (x, y) in enumerate(((1.25, 1.62), (-0.1, 1.95), (-1.5, 1.62))):
            gem(d, f"ps{sd}{i}", vadd(c, (x, s * y, 0.62)), (1, 0, 0), norm((0, s * 0.85, 0.7)), 0.85, 0.3, "gdd" if i == 1 else "gd")
    # Riff
    top = c[2] + 1.2
    # Geweihkoralle
    T = [(-1.5, 0.1, top - 0.1), (-1.6, 0.15, top + 1.1), (-1.9, 0.1, top + 2.3), (-2.4, 0.2, top + 3.5)]
    for i in range(3):
        w = 0.62 - 0.1 * i
        d.beam(f"ka{i}", T[i], T[i + 1], w, w, "bd", up=(1, 0, 0), extend=0.15)
    for i, (a, v, L) in enumerate(((T[1], (0.6, 0.85, 1), 1.9), (T[1], (-0.75, -0.8, 0.9), 1.7), (T[2], (0.9, -0.6, 1), 1.5), (T[2], (-0.7, 0.8, 0.8), 1.2))):
        e = vadd(a, vmul(norm(v), L))
        d.beam(f"kb{i}", a, e, 0.4, 0.4, "bd", up=(1, 0, 0.1), extend=0.12)
        d.box(f"kc{i}", (0.54,) * 3, e, "b", rot=mmul(yaw(45), pitch(35)))
    d.box("kd", (0.54,) * 3, T[3], "b", rot=mmul(yaw(45), pitch(35)))
    # Fächerkoralle
    f0 = (-3.1, -0.3, top - 0.5)
    for i in range(5):
        a = math.radians(30 + 30 * i)
        blade(d, f"fk{i}", vadd(f0, vmul((math.cos(a), -0.1, math.sin(a)), 2.2 - 0.15 * (i % 2))), vadd(f0, (0, 0.0, -0.1)), 1.2, (0.25, 1, 0), 0.2 + 0.03 * (i % 2), "pd")
    # Röhrenkorallen und Hirnkoralle
    for i, (x, y, L, w, v) in enumerate(((0.55, -0.6, 2.1, 0.62, (0.15, -0.2, 1)), (0.0, -1.3, 1.5, 0.54, (-0.1, -0.45, 1)), (1.05, -1.2, 1.2, 0.5, (0.4, -0.4, 1)))):
        a, v = (x - 0.4, y, top - 0.35), norm(v)
        e = vadd(a, vmul(v, L))
        d.beam(f"rk{i}", a, e, w, w, "p", up=(1, 0, 0))
        d.beam(f"rm{i}", vadd(e, vmul(v, -0.02)), vadd(e, vmul(v, 0.06)), w * 0.6, w * 0.6, "gdd", up=(1, 0, 0))
    ball(d, "hk", (0.75, 0.75, top + 0.1), 0.8, "pd")
    anemone(d, 1, (-0.5, 1.05, top - 0.1), 0.6, 0.95)
    anemone(d, 2, (-1.6, -1.35, top - 0.35), 0.55, 0.85, 6)
    # vier Paddelflossen
    for sd, s in SIDES:
        a, b, h = f"FlipperFront{sd}", f"FlipperFrontTip{sd}", f"FlipperBack{sd}"
        V = [(1.1, 1.6, 3.5), (1.75, 3.3, 4.5), (1.3, 5.2, 5.5), (0.0, 6.9, 6.2), (-1.9, 8.0, 6.3)]
        H = [(-0.7, 1.9, 3.3), (-0.3, 3.4, 3.3), (-0.9, 5.0, 3.9), (-1.7, 6.6, 4.9)]
        d.joint(a, "Body", mirror(V[0], s)), d.joint(b, a, mirror(V[2], s))
        flosse(d, "vf", sd, s, V, H, [a, a, b, b], ("g", "gl", "b", "bd"), 0.62)
        V = [(-2.6, 1.3, 3.3), (-3.0, 2.8, 2.9), (-3.9, 4.1, 2.2), (-5.4, 4.9, 1.3)]
        H = [(-3.7, 0.9, 3.2), (-4.1, 2.3, 2.2), (-4.7, 3.4, 1.5)]
        d.joint(h, "Body", mirror(V[0], s))
        flosse(d, "hf", sd, s, V, H, [h] * 3, ("g", "gl", "bd"), 0.5)
    # kurzer Flossenfächer
    e = Q[0][:3]
    d.joint("Tail2", "Tail1", e)
    for i, a in enumerate((64, 32, 0, -32, -64)):
        v = (-math.cos(math.radians(a)), 0, math.sin(math.radians(a)))
        blade(d, f"tf{i}", vadd(e, vmul(v, 2.0 - 0.14 * abs(i - 2))), vadd(e, vmul(v, -0.25)), 1.05, (0, 1, 0), 0.16 + 0.03 * (i % 2), "bd" if i % 2 == 0 else "gl", "Tail2")
    return finish(d, never=("pa", "vf", "hf", "ka", "fk", "tf", "sb", "rk", "ro", "an"))

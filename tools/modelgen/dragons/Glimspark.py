"""Glimspark – Hybrid Glimdrake + Sparkdrake, Common. Kleiner Flitzer im Schwebeflug, Körper waagrecht, Beine angezogen.

Erkennungsmerkmal: ein Zickzack-Blitz in Regenbogenfarben läuft über beide Flanken vom Hals bis zum Schwanz und als Vorderkante
über die schmalen Flügel. Zickzack-Fühler und ein kleiner gelber Blitz am Schwanzende.
Gelenke: Neck, Wing/WingTip, Leg L/R, Arm L/R, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.42, 0.78, 1.0),             # g   Himmelblau
    light=(0.22, 0.90, 0.45),      # gl  Regenbogen Grün
    dark=(0.12, 0.42, 0.98),       # gd  Regenbogen Blau
    darker=(0.52, 0.24, 0.92),     # gdd Regenbogen Violett
    belly=(1.0, 0.90, 0.30),       # b   gelber Bauch
    belly_dark=(1.0, 0.56, 0.10),  # bd  Regenbogen Orange
    mouth=(1.0, 0.26, 0.42),       # p   Regenbogen Rot
    mouth_dark=(0.80, 0.18, 0.36),
    eye=(1.0, 0.92, 0.22),         # am  Blitzgelb
)
BOW = ("p", "bd", "am", "gl", "gd", "gdd")


def leib(d, Q, n, hip, chest, bevel=1.0, round_role="g", **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), round_role, q["j"])
    return S

def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13, shine=False):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")
        if shine:
            k.box(f"ax{sd}", (0.07 * e, 0.06 * e, 0.07 * e), (x + 0.08 - pw / 2 * e, s * (y + 0.085 - 0.03 * e), z + 0.05 * e), "w", lod=LOD_DETAIL)


def build():
    d = Dino("Glimspark", PAL, "Pterosaur", 0.46)
    Q = [(-4.7, 0, 4.3, 0.26, 0.26), (-3.9, 0, 3.35, 0.4, 0.4), (-2.6, 0, 2.95, 0.66, 0.66), (-1.3, 0, 3.0, 1.08, 1.05), (0.2, 0, 3.15, 1.3, 1.3), (1.2, 0, 3.5, 0.94, 0.94), (1.9, 0, 3.95, 0.8, 0.8)]
    S = leib(d, Q, 9, 3, 5, tails=3, necks=1, ring=None, fin=None)
    d.remove(lambda p: p.name in ("su0", "su1"))
    for p in d.parts:                                            # gelber Bauch deutlich sichtbar
        if p.name[:2] == "su":
            p.size = (p.size[0] * 1.08, p.size[1] * 1.2, p.size[2] + 0.22)
    k = dhead(d, (1.95, 0, 3.8), pitch(2), 1.6, parent="Neck", jaw_open=14, skull=(0.95, 0.92, 0.72), snout=(0.85, 0.54, 0.34), bridge=0.75, taper=0.78,
              nose="flat", brow=8, eye=1.2, upper=2, lower=0, fang=1.3, cheek=False, top="gd", lip="b", under="b")
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "hsktop"))
    eyes(d, k, 0.92, 1.5, 0.4, "gd", pw=0.17, shine=True)
    # Zickzackstreifen: sieben Striche je Seite, jeder in der nächsten Regenbogenfarbe
    for sd, s in SIDES:
        Z = []
        for i in range(8):
            q = S[8 - i]
            Z.append(q["at"](0, s * (q["w"] * (0.58 if q["w"] > 1 else 0.5) + 0.03), q["h"] * (0.34 if i % 2 else -0.3)))
        for i in range(7):
            v = vmul(norm(vsub(Z[i + 1], Z[i])), 0.1)
            plate(d, f"zz{sd}{i}", vsub(Z[i], v), vadd(Z[i + 1], v), 0.36 - 0.025 * i, 0.16 + 0.02 * (i % 2), (0, s, 0.05), BOW[i % 6], S[8 - i]["j"])
        # Zickzack-Fühler
        A = [k.p(p) for p in ((0.1, s * 0.26, 0.66), (-0.15, s * 0.5, 1.12), (0.22, s * 0.62, 1.3), (-0.1, s * 0.92, 1.85))]
        for i in range(3):
            d.beam(f"fu{sd}{i}", A[i], A[i + 1], 0.24 - 0.03 * i, 0.24 - 0.03 * i, "am", "Head", extend=0.12)
        # Flügel: schmal, Vorderkante als bunter Blitz
        O, u, v = (0.5, 0.45, 3.65), norm((-0.24, 0.74, 0.66)), norm((-0.92, 0.1, -0.34))
        W = lambda a, b: mirror(vadd(O, vadd(vmul(u, a), vmul(v, b))), s)  # noqa: E731
        n = mirror(norm(cross(u, v)), s)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", W(0, 0)), d.joint(jt, jw, W(2.4, 0))
        E = [W(0.0, 0.1), W(1.0, -0.32), W(1.55, 0.3), W(2.6, -0.3), W(3.15, 0.38), W(4.15, -0.12), W(5.2, 0.75)]
        for i in range(6):
            x = vmul(norm(vsub(E[i + 1], E[i])), 0.12)
            plate(d, f"wz{sd}{i}", vsub(E[i], x), vadd(E[i + 1], x if i < 5 else (0, 0, 0)), 0.42 - 0.03 * i, 0.2 + 0.02 * (i % 2), n, BOW[i], jw if i < 3 else jt)
        T = [W(0.1, 1.5), W(1.6, 1.75), W(3.2, 1.5)]
        for i, (a, b, c, r) in enumerate(((E[0], T[0], T[1], "w"), (E[0], T[1], E[2], "w"), (E[2], T[1], T[2], "w"), (E[2], T[2], E[4], "w"), (E[4], T[2], E[6], "w"))):
            tri(d, f"wm{sd}{i}", a, b, c, 0.09, r, jw if i < 2 else jt)
        # angezogene Beine
        d.joint(f"Leg{sd}", "Body", (-1.1, 0.45 * s, 2.8)), d.joint(f"Arm{sd}", "Body", (0.7, 0.45 * s, 2.8))
        H, K, F = (mirror(p, s) for p in ((-1.35, 0.5, 2.9), (-0.7, 0.68, 2.4), (-1.75, 0.68, 2.2)))
        d.beam(f"bo{sd}", H, K, 0.5, 0.74, "g", f"Leg{sd}", extend=0.12)
        d.beam(f"bu{sd}", K, F, 0.36, 0.38, "g", f"Leg{sd}", extend=0.14)
        d.beam(f"bf{sd}", F, vadd(F, (-0.5, 0, -0.14)), 0.46, 0.26, "gd", f"Leg{sd}", extend=0.1)
        A, B, C = (mirror(p, s) for p in ((0.75, 0.55, 2.95), (0.6, 0.68, 2.45), (1.25, 0.68, 2.3)))
        d.beam(f"ao{sd}", A, B, 0.36, 0.42, "g", f"Arm{sd}", extend=0.12, up=(1, 0, 0))
        d.beam(f"af{sd}", B, C, 0.34, 0.3, "gd", f"Arm{sd}", extend=0.14)
        for t in (0, 1):
            y = (0.12 if t else -0.12)
            d.spike(f"bc{sd}{t}", 0.18, 0.34, vadd(F, (-0.52, y, -0.15)), (-1, 0, -0.35), "w", f"Leg{sd}")
            d.spike(f"ac{sd}{t}", 0.16, 0.32, vadd(C, (0.08, y, -0.02)), (1, 0, -0.3), "w", f"Arm{sd}")
    # Blitz am Schwanzende
    e, n = Q[0][:3], norm((0.45, -0.88, 0.1))
    a = vadd(e, (-0.05, 0, -0.1))
    B = [a, vadd(a, (-0.62, -0.3, 0.75)), vadd(a, (-0.05, -0.02, 0.95)), vadd(a, (-0.75, -0.36, 2.1))]
    plate(d, "bl0", vsub(a, (-0.1, 0, 0.1)), B[1], 0.5, 0.22, n, "am", "Tail3")
    plate(d, "bl1", vadd(B[1], (-0.12, -0.06, -0.04)), vadd(B[2], (0.12, 0.06, 0.04)), 0.44, 0.25, n, "am", "Tail3")
    blade(d, "bl2", vadd(B[2], (0.02, 0, -0.1)), B[3], 0.56, n, 0.22, "am", "Tail3")
    return finish(d, neon_names=("zz", "wz", "wm"), never=("zz", "wz", "wm", "hau", "hav", "haw", "hsk", "hsn", "hbw", "sb", "b", "a"))

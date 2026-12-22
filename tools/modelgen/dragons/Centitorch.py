"""Centitorch – Hybrid Obsidianth + Torchback, Mythic. Tausendfüssler-Drache, der sich in einer Welle auf acht Beinen heranschiebt.

Erkennungsmerkmal: zwei Reihen brennender Fackeln über den ganzen Rücken. Schwarze Panzerringe mit bernsteingelben Bändern, zwei lange
Peitschenfühler mit Glutspitzen, der Schwanz endet als Gabel mit zwei Flammen. Keine Flügel (so in der Liste).
Gelenke: Neck, Neck2, FrontUpper/FrontLower, Leg2Upper/Leg2Lower, Leg3Upper/Leg3Lower, LegUpper/LegLower, FeelerL/R, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.22, 0.19, 0.25),            # g   Schwarz
    light=(1.0, 0.70, 0.14),       # gl  Bernstein
    dark=(0.38, 0.32, 0.40),       # gd  Panzerglanz
    darker=(0.10, 0.08, 0.13),     # gdd Tiefschwarz
    belly=(1.0, 0.84, 0.46),       # b   heller Bernstein
    belly_dark=(1.0, 0.44, 0.08),  # bd  Flammenorange
    mouth=(1.0, 0.36, 0.16),
    eye=(1.0, 0.86, 0.30),         # am  Flammenkern
)


def leib(d, Q, n, hip, chest, bevel=1.0, body=None, **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), kw.get("role", "g"), q["j"])
    return S

def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")


def fackel(d, name, a, v, side, L, j):
    """Fackel: schwarzer Stiel, Bernsteinkorb, zwei gekreuzte Flammen (orange und gelb)."""
    v = norm(v)
    nr = norm(cross(v, side))
    b = vadd(a, vmul(v, 0.62 * L))
    d.beam(name + "h", a, b, 0.3 * L, 0.3 * L, "gd", j, up=nr)
    d.beam(name + "c", vlerp(a, b, 0.72), vadd(b, vmul(v, 0.1 * L)), 0.54 * L, 0.54 * L, "gl", j, up=nr)
    b = vadd(b, vmul(v, 0.06 * L))
    blade(d, name + "f", b, vadd(b, vadd(vmul(v, 1.35 * L), (-0.4 * L, 0, 0.1))), 0.8 * L, (0, 1, 0), 0.2 * L, "bd", j)
    blade(d, name + "k", b, vadd(b, vadd(vmul(v, 1.1 * L), (-0.3 * L, 0, 0.05))), 0.74 * L, (1, 0, 0), 0.22 * L, "am", j)


def build():
    d = Dino("Centitorch", PAL, "Sprawler", 0.6)
    Q = [(-9.4, 0.2, 3.3, 0.5, 0.5), (-8.4, 0.5, 2.2, 0.7, 0.66), (-7.0, 0.85, 1.75, 0.95, 0.88), (-5.5, 0.6, 2.7, 1.12, 1.0), (-4.0, -0.3, 3.9, 1.24, 1.1), (-2.4, -0.9, 3.3, 1.3, 1.15), (-1.0, -0.6, 2.05, 1.34, 1.2),
         (0.5, 0.25, 2.1, 1.4, 1.25), (1.7, 0.5, 3.3, 1.36, 1.25), (2.2, 0.3, 4.8, 1.2, 1.15), (2.9, 0.0, 6.0, 1.06, 1.05)]
    S = leib(d, Q, 17, 3, 8, bevel=9, tails=3, necks=2, ring=None, fin=None, belly="b", up=(-0.2, 0, 1))
    for i, q in enumerate(S):                                    # Panzerringe
        R0 = cols(q["x"], q["y"], q["z"])
        d.add(f"pr{i}", "box", (q["L"] * 0.42, q["w"] * 1.24, q["h"] * 0.96), q["at"](q["L"] * 0.12, 0, q["h"] * 0.12), R0, "gl" if i % 2 else "gdd", q["j"])
    # zwei Fackelreihen
    for n, i in enumerate((1, 3, 5, 7, 9, 11, 13)):
        q = S[i]
        L = (1.05, 1.2, 1.4, 1.5, 1.55, 1.55, 1.4)[n]
        for sd, s in SIDES:
            a = q["at"](0, s * q["w"] * 0.42, q["h"] * 0.42)
            fackel(d, f"fa{n}{sd}", a, vadd(vadd(vmul(q["z"], 0.45 if n < 6 else 1.2), vmul(q["y"], 0.5 * s)), (0, 0, 1.0)), q["y"], L, q["j"])
    k = dhead(d, vadd(Q[-1][:3], (0.08, 0, -0.25)), pitch(-5), 1.7, parent=S[-1]["j"], jaw_open=17, skull=(0.95, 1.0, 0.68), snout=(0.92, 0.7, 0.38), bridge=0.72, taper=0.84,
              nose="bump", brow=20, eye=1.25, upper=3, lower=2, tooth=0.15, fang=1.4, cheek=False, top="gl", lip="gl", under="b", jaw=(0.94, 0.22))
    d.remove(lambda p: p.name in ("hroof", "hbrt", "hju"))
    eyes(d, k, 1.0, 1.35, 0.36, "gl")
    for sd, s in SIDES:
        k.blade(f"zg{sd}", (0.5, s * 0.46, -0.02), (1.35, s * 0.62, -0.5), 0.34, (0, 1, 0), 0.18, "gl", jaw=True)   # Beisszange
        k.blade(f"oh{sd}", (-0.15, s * 0.46, 0.3), (-0.95, s * 1.0, 0.1), 0.46, (0.3, 0, 1), 0.15, "bd")
        # Peitschenfühler
        P = smooth([k.p((x, y * s, z)) for x, y, z in ((0.15, 0.3, 0.66), (0.5, 0.75, 1.55), (0.1, 1.35, 2.35), (-0.9, 1.9, 2.75), (-2.0, 2.3, 2.45), (-2.7, 2.5, 1.7))], 7)
        j = d.joint(f"Feeler{sd}", "Head", P[0])
        for i in range(7):
            w = 0.32 - 0.028 * i
            d.beam(f"fu{sd}{i}", P[i], P[i + 1], w, w, "gdd" if i % 2 == 0 else "gl", j, extend=0.1)
        d.box(f"fk{sd}", (0.44,) * 3, P[7], "am", j, rot=rot(roll(45), pitch(35)))
    # acht Beine
    for m, (i, nm, dx) in enumerate(((3, "Leg", -0.5), (6, "Leg3", 0.35), (10, "Leg2", -0.35), (13, "Front", 0.75))):
        q = S[i]
        for sd, s in SIDES:
            A = q["at"](0, s * q["w"] * 0.4, -0.1)
            ph = 0.35 * s * (1 if m % 2 else -1)
            F = (q["c"][0] + dx + ph, q["c"][1] + s * 2.5, 0.62)
            K = (vlerp(A, F, 0.45)[0], q["c"][1] + s * 1.7, max(A[2] + 0.45, 2.3))
            ju, jl = f"{nm}Upper{sd}", f"{nm}Lower{sd}"
            d.joint(ju, q["j"], A), d.joint(jl, ju, K)
            d.beam(f"bo{m}{sd}", A, K, 0.52, 0.56, "g", ju, extend=0.18)
            d.beam(f"bu{m}{sd}", K, F, 0.36, 0.42, "gl", jl, up=(1, 0, 0), extend=0.2)
            d.spike(f"bk{m}{sd}", 0.46, 0.9, vadd(F, (0, 0, 0.05)), (0.25, 0.15 * s, -1), "gdd", jl)
    # Schwanzgabel mit zwei Flammen
    e = Q[0][:3]
    v = norm(vsub(e, Q[1][:3]))
    J = S[0]["j"]
    for sd, s in SIDES:
        m = vadd(e, vadd(vmul(v, 0.9), (0, 0.75 * s, 0)))
        t = vadd(m, vadd(vmul(v, 0.3), (0, 0.1 * s, 0.7)))
        d.beam(f"gb{sd}", vadd(e, vmul(v, -0.15)), m, 0.38, 0.38, "g", J, extend=0.12), d.beam(f"gc{sd}", m, t, 0.4, 0.4, "gl", J, extend=0.12)
        blade(d, f"gf{sd}", t, vadd(t, (-0.6, 0.15 * s, 2.0)), 0.9, (0, 1, 0), 0.24, "bd", J)
        blade(d, f"gk{sd}", t, vadd(t, (-0.45, 0.12 * s, 1.6)), 0.8, (1, 0, 0), 0.26, "am", J)
    return finish(d, neon=("am", "bd"), never=("fa", "g", "bo", "bu", "fu", "sb", "pr", "hau", "hsk", "hsn", "hbw"), first=("su",), keep=158)

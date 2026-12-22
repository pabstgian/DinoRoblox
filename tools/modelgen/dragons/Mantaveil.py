"""Mantaveil – Hybrid Nightfin + Veilwing, Epic. Flacher Rochen-Drache, der im Bogen nach unten gleitet.

Erkennungsmerkmal: Leib und Flügel gehen ineinander über: ein durchgehender Rochenmantel, oben mitternachtsblau mit leuchtenden
Punktlinien, unten rosa, die Enden laufen in lange Schleier aus. Zwei nach vorne gerollte Kopfflossen, Peitschenschwanz mit Band.
Gelenke: Neck, Neck2, Wing/WingTip, VeilL/R (Schleier), Tail1..4, Ribbon (Schleierband).
"""
from dragons._bausteine import *

PAL = palette(
    (0.17, 0.26, 0.66),            # g   Mitternachtsblau
    light=(1.0, 0.60, 0.80),       # gl  Rosa (Unterseite, Schleier)
    dark=(0.10, 0.15, 0.46),       # gd  tiefes Blau
    darker=(0.05, 0.07, 0.26),     # gdd Nacht
    belly=(1.0, 0.84, 0.92),       # b   helles Rosa
    belly_dark=(0.72, 0.42, 0.94), # bd  Violett
    mouth=(1.0, 0.36, 0.56),
    teeth=(0.95, 0.98, 1.0),
    eye=(0.36, 1.0, 0.98),         # am  Tiefseelicht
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

def quad(d, name, a, b, c, e, th, role, j, mat=None):
    """Viereck a-b-c-e als zwei Dreiecke."""
    tri(d, name + "p", a, b, c, th, role, j, mat=mat), tri(d, name + "q", a, c, e, th, role, j, mat=mat)


def build():
    d = Dino("Mantaveil", PAL, "Pterosaur", 0.63)
    Q = [(-3.9, 0, 6.35, 0.7, 0.6), (-2.6, 0, 6.05, 1.5, 0.9), (-0.9, 0, 5.4, 2.1, 1.15), (0.8, 0, 4.75, 1.9, 1.25), (2.1, 0, 4.75, 1.2, 1.1), (3.0, 0, 5.5, 0.95, 0.98), (3.5, 0, 6.3, 0.88, 0.9)]
    S = leib(d, Q, 8, 0, 3, bevel=1.5, tails=1, necks=2, ring=None, fin=None, belly="gl")
    k = dhead(d, (3.55, 0, 6.1), pitch(-6), 1.55, parent=S[-1]["j"], jaw_open=16, skull=(0.95, 0.92, 0.64), snout=(1.0, 0.6, 0.34), bridge=0.7, taper=0.78,
              nose="bump", brow=16, eye=1.2, upper=2, lower=1, fang=1.3, cheek=False, top="gd", lip="gl", under="gl")
    d.remove(lambda p: p.name in ("hbrt", "hroof", "hsktop", "hju"))
    for p in d.parts:                                            # Unterkiefer rosa wie die ganze Unterseite
        if p.name in ("hjw", "hjb"):
            p.role = "gl"
    eyes(d, k, 0.92, 1.3, 0.35)
    k.box("lm", (0.16, 0.16, 0.1), (0.2, 0, 0.68), "am", r=yaw(45))
    for sd, s in SIDES:                                          # gerollte Kopfflossen
        C = [k.p((x, y * s, z)) for x, y, z in ((-0.2, 0.34, 0.5), (-0.3, 0.62, 1.15), (0.15, 0.84, 1.7), (0.85, 0.92, 1.78), (1.3, 0.92, 1.35), (1.1, 0.9, 0.95), (0.78, 0.88, 1.12))]
        for i in range(6):
            w = (0.62, 0.74, 0.74, 0.62, 0.5, 0.4)[i]
            d.beam(f"kf{sd}{i}", C[i], C[i + 1], w, 0.24, "g" if i < 2 else "gd" if i < 4 else "gl", "Head", up=vadd(cross(norm(vsub(C[i + 1], C[i])), (0, 1, 0)), (0, 0, 0.001)), extend=0.12)
    # Rochenmantel: Stationen (Vorderkante, Hinterkante) von innen nach aussen
    LE = [(2.0, 0.55, 4.85), (1.7, 2.6, 5.45), (0.7, 4.9, 5.05), (-1.0, 6.7, 3.4)]
    TE = [(-3.6, 0.3, 6.5), (-3.3, 2.5, 7.25), (-2.9, 4.7, 6.7), (-2.7, 6.5, 4.7)]
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(vlerp(LE[0], TE[0], 0.4))), d.joint(jt, jw, M(vlerp(LE[1], TE[1], 0.4)))
        ns = []
        for i in range(3):
            a, b, c, e = LE[i], LE[i + 1], TE[i + 1], TE[i]
            n = norm(cross(vsub(b, a), vsub(e, a)))
            n = n if n[2] > 0 else vmul(n, -1)
            ns.append(n)
            j = jw if i < 1 else jt
            quad(d, f"mo{sd}{i}", M(a), M(b), M(c), M(e), 0.16, "g" if i % 2 == 0 else "gd", j)
            u = vmul(n, -0.13)
            quad(d, f"mu{sd}{i}", *(M(vadd(p, u)) for p in (a, b, c, e)), 0.12, "gl" if i % 2 == 0 else "b", j)
            d.beam(f"ml{sd}{i}", M(a), M(b), 0.4 - 0.05 * i, 0.3 - 0.03 * i, "gdd", j, up=M(n), extend=0.12)
            for q, t in enumerate((0.26, 0.6)):                  # zwei Punktlinien längs der Spannweite
                for m, fr in enumerate((0.17, 0.5, 0.83)):
                    p = vlerp(vlerp(a, b, fr), vlerp(e, c, fr), t)
                    z = (0.44, 0.56)[q] * (1 - 0.1 * i)
                    gem(d, f"mp{sd}{i}{q}{m}", M(vadd(p, vmul(n, 0.05))), M(vsub(b, a)), M(n), z, 0.2, "am", j)
        # Schleier an Spitze und Hinterkante
        jv = d.joint(f"Veil{sd}", jt, M(vlerp(LE[3], TE[3], 0.5)))
        for r, (a, b, V, cl) in enumerate(((LE[3], TE[3], ((-2.2, 0.8, -1.7), (-5.6, 0.6, -2.6)), ("gl", "bd")),
                                           (vlerp(TE[3], TE[2], 0.05), vlerp(TE[3], TE[2], 0.95), ((-2.4, 0.3, -0.8), (-5.9, 0.0, 0.0)), ("bd", "gl")))):
            for i in range(1):
                v0, v1 = (V[i - 1] if i else (0, 0, 0)), V[i]
                t0, t1 = 0.12 * i, 0.12 * (i + 1)
                q = [vadd(vlerp(a, b, t0), v0), vadd(vlerp(a, b, t1), v1), vadd(vlerp(b, a, t1), v1), vadd(vlerp(b, a, t0), v0)]
                quad(d, f"ve{sd}{r}{i}", *(M(p) for p in q), 0.12, cl[i % 2], jv)
            tri(d, f"vf{sd}{r}", M(q[1]), M(q[2]), M(vadd(vlerp(a, b, 0.5), V[1])), 0.12, cl[1], jv)
        # angelegte Krallenfüsse
        H, K, F = (M(p) for p in ((-2.2, 0.5, 5.6), (-2.6, 0.8, 4.75), (-3.5, 0.85, 4.45)))
        d.joint(f"LegUpper{sd}", "Body", H), d.joint(f"Foot{sd}", f"LegUpper{sd}", F)
        d.beam(f"lt{sd}", H, K, 0.55, 0.7, "g", f"LegUpper{sd}", extend=0.15), d.beam(f"ls{sd}", K, F, 0.36, 0.4, "gd", f"LegUpper{sd}", extend=0.12)
        d.spike(f"lc{sd}", 0.34, 0.8, F, (-0.9, 0, -0.45), "w", f"Foot{sd}")
    # Peitschenschwanz mit Schleierband
    T = smooth([(-3.7, 0, 6.35), (-5.3, 0, 6.75), (-7.0, 0, 7.6), (-8.3, 0, 8.9), (-9.6, 0, 9.5)], 6)
    J = ["Tail1", "Tail2", "Tail2", "Tail3", "Tail3", "Tail4"]
    for i, q in ((2, 1), (3, 3), (4, 5)):
        d.joint(f"Tail{i}", f"Tail{i - 1}", T[q])
    for i in range(6):
        w = 0.6 - 0.075 * i
        d.beam(f"ta{i}", T[i], T[i + 1], w, w, "g" if i % 2 == 0 else "gd", J[i], extend=0.24 * w)
    d.joint("Ribbon", "Tail4", T[6])
    B = smooth([T[6], (-10.6, 0.1, 9.0), (-11.0, -0.1, 7.9), (-12.0, 0.15, 7.2), (-12.6, 0, 6.2)], 5)
    for i in range(4):
        plate(d, f"rb{i}", B[i], vlerp(B[i], B[i + 1], 1.08), 0.75 + 0.1 * (i % 2), 0.12 + 0.02 * (i % 2), (0.25, 0.9, 0.3), "gl" if i % 2 == 0 else "bd", "Ribbon")
    blade(d, "rc", B[4], B[5], 0.8, (0.25, 0.9, 0.3), 0.12, "gl", "Ribbon")
    return finish(d, never=("mo", "mu", "v", "hkf", "ta", "r", "sb", "hau", "hsk", "hsn", "hbw", "l"), keep=158)

"""Twinguard – Hybrid Leojade + Twinscale, Epic. Sitzender Tempelwächter mit zwei Köpfen, linke Pranke auf einer Jadekugel.

Erkennungsmerkmal: zwei Köpfe mit Lockenmähne, der jadegrüne brüllt nach oben, der korallenrote hat das Maul zu. Leib in der Mitte
geteilt (links Jade, rechts Koralle), je ein gerades Goldhorn auf der Stirn, Wolkenflügel, zwei gekreuzte Schwänze mit Goldquasten.
Gelenke: Neck/Neck2/Head/Jaw = Jade (links), H1Neck/H1Neck2/H1Head/H1Jaw = Koralle (rechts), Wing/WingTip, Leg*/Front*, Tail1,
TailL1/TailL2, TailR1/TailR2.
"""
from dragons._bausteine import *

PAL = palette(
    (0.36, 0.82, 0.62),            # g   Jade
    light=(1.0, 0.44, 0.36),       # gl  Korallenrot
    dark=(0.05, 0.50, 0.42),       # gd  dunkle Jade (Locken links)
    darker=(0.70, 0.14, 0.18),     # gdd dunkle Koralle (Locken rechts)
    belly=(1.0, 0.96, 0.84),       # b   Creme
    belly_dark=(1.0, 0.76, 0.22),  # bd  Gold
    mouth=(0.86, 0.20, 0.26),
    eye=(1.0, 0.86, 0.28),         # am  Goldlicht
)
ROT = dict(g="gl", gd="gdd")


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

def polar(nr):
    """Flügelebene der linken Seite mit Normale nr: f(o, Winkel, r), Winkel 0 = oben, 90 = nach aussen/hinten, 180 = unten."""
    nr = norm(nr)
    e1 = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
    e2 = cross(e1, nr)

    def f(o, a, r, up=0.0):
        a = math.radians(a)
        return vadd(vadd(o, vmul(nr, up)), vadd(vmul(e1, r * math.cos(a)), vmul(e2, r * math.sin(a))))
    return f, nr


def teilen(d, parts):
    """Teilt Teile auf der Mittelebene: links Jade, rechts Koralle."""
    for p in parts:
        n = ROT.get(p.role)
        if n and abs(p.pos[1]) < 0.02 and abs(p.rot[1][1]) > 0.98:
            w, c = p.size[1], p.pos
            p.size, p.pos = (p.size[0], w / 2, p.size[2]), vadd(c, (0, w / 4, 0))
            d.add(p.name + "n", p.shape, p.size, vadd(c, (0, -w / 4, 0)), p.rot, n, p.joint, p.lod)


def build():
    d = Dino("Twinguard", PAL, "Sauropod", 0.6)
    Q = [(-2.5, 0, 0.85, 1.5, 1.4), (-1.5, 0, 1.45, 2.1, 2.0), (-0.6, 0, 2.8, 1.7, 1.6), (0.0, 0, 4.3, 2.5, 2.1), (0.15, 0, 5.6, 2.1, 1.5)]
    S = leib(d, Q, 6, 0, 4, bevel=2.15, tails=0, necks=0, ring=None, fin=None, up=(-1, 0, 0.35))
    d.remove(lambda p: p.name in ("su0",))
    teilen(d, list(d.parts))
    # zwei Hälse, zwei Köpfe
    for sd, s in SIDES:
        L = s > 0
        g, dk = ("g", "gd") if L else ("gl", "gdd")
        jn = ("Neck", "Neck2", "Head", "Jaw") if L else ("H1Neck", "H1Neck2", "H1Head", "H1Jaw")
        up = 1.0 if L else -0.35
        N = smooth([mirror(p, s) for p in ((0.1, 0.55, 5.2), (0.75, 1.0, 6.3), (0.7 if L else 1.0, 1.35, 7.3 + up * 0.6), (1.0 if L else 1.7, 1.5, 8.2 + up))], 4)
        d.joint(jn[0], "Body", N[0]), d.joint(jn[1], jn[0], N[2])
        for i in range(4):
            a, b, w = N[i], N[i + 1], (1.25, 1.08, 0.98, 0.92)[i]
            fr = norm(cross((0, 1, 0), vsub(b, a)))
            d.beam(f"ne{sd}{i}", a, b, w * 0.94, w, g, jn[i // 2], up=fr, extend=0.26 * w)
            if i > 2:
                d.beam(f"nb{sd}{i}", vadd(a, vmul(fr, w * 0.52)), vadd(b, vmul(fr, w * 0.52)), w * 0.62, 0.16, "b", jn[i // 2], up=fr)
        k = dhead(d, vadd(N[4], (0.12, 0.02 * s, -0.2)), mmul(yaw(10 * s), pitch(16 if L else -8)), 1.5, j=jn[2], jj=jn[3], parent=jn[1], pre="h" if L else "q",
                  jaw_open=36 if L else 3, skull=(0.92, 0.96, 0.68), snout=(0.88, 0.66, 0.4), bridge=0.7, taper=0.86, nose="bump", brow=20 if L else 8, eye=1.2,
                  upper=2 if L else 1, lower=1 if L else 0, fang=1.5, cheek=False, lite=True, main=g, top=dk, lip=dk, under="b", jaw=(0.93, 0.22))
        pre = "h" if L else "q"
        d.remove(lambda p: p.name == pre + "roof")
        eyes(d, k, 0.96, 1.25, 0.38, dk, pre)
        if L:
            k.box("to", (0.75, 0.36, 0.1), (0.62, 0, 0.05), "p", jaw=True)
            k.box("ga", (0.5, 0.56, 0.46), (0.22, 0, -0.03), "p")   # Rachen
        k.horn("ho", (0.3, 0, 0.62), (0.3, 0, 1), 1.5, 0.26, 2, 0, (0, 1, 0), "bd", "b", 0.55)
        # Lockenmähne: zwei Locken je Seite, eine oben, Bart unten
        for i, (x, y, z, r) in enumerate(((-0.45, 0.4, 0.86, 0.5), (-0.45, -0.4, 0.86, 0.5), (-0.45, 0.66, 0.34, 0.54), (-0.45, -0.66, 0.34, 0.54), (-0.42, 0.5, -0.2, 0.5), (-0.42, -0.5, -0.2, 0.5))):
            o = norm((0.35, y, z - 0.25))
            R0 = rot_to_dir(o)
            for q in range(2):
                k.box(f"lo{i}{q}", (r, r, r * 0.9 - 0.03 * q), (x, y, z), dk, r=mmul(R0, yaw(45 * q)))
    # Beine: Hinterbeine gefaltet, Vorderbeine gestreckt, linke Pranke auf der Kugel
    for sd, s in SIDES:
        g, dk = ("g", "gd") if s > 0 else ("gl", "gdd")
        H, K, F = (mirror(p, s) for p in ((-1.4, 1.0, 1.75), (0.35, 1.6, 1.75), (-0.6, 1.65, 0.35)))
        ju, jl, jf = f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
        d.beam(f"lth{sd}", H, K, 0.95, 1.6, g, ju, extend=0.12)
        d.beam(f"lsh{sd}", K, F, 0.7, 0.8, g, jl, up=(1, 0, 0), extend=0.2)
        gem(d, f"lge{sd}", (-0.55, 1.86 * s, 1.75), (1, 0, 0), (0, 1, 0), 0.85, 0.16, "bd", ju)
        d.beam(f"lfo{sd}", F, vadd(F, (1.25, 0.05 * s, -0.12)), 0.85, 0.44, dk, jf, extend=0.1)
        A, B, C = (mirror(p, s) for p in (((0.1, 1.1, 4.5), (0.85, 1.6, 3.1), (2.15, 1.5, 1.72)) if s > 0 else ((0.1, 1.1, 4.5), (0.15, 1.45, 2.4), (0.75, 1.4, 0.4))))
        ju, jl, jh = f"FrontUpper{sd}", f"FrontLower{sd}", f"FrontFoot{sd}"
        d.joint(ju, "Body", A), d.joint(jl, ju, B), d.joint(jh, jl, C)
        d.beam(f"vth{sd}", vadd(A, (0, -0.1 * s, 0.35)), B, 1.0, 1.2, g, ju, up=(1, 0, 0), extend=0.1)
        d.beam(f"vsh{sd}", B, C, 0.76, 0.84, g, jl, up=(1, 0, 0), extend=0.26)
        gem(d, f"vge{sd}", vadd(vlerp(A, B, 0.2), (0, 0.55 * s, 0)), (0, 0, 1), (0, 1, 0), 0.85, 0.16, "bd", ju)
        d.box(f"vfo{sd}", (1.1, 0.95, 0.42), vadd(C, (0.3, 0, -0.12)), dk, jh)
        for q in (-1, 1):
            d.spike(f"lcl{sd}{q + 1}", 0.26, 0.5, vadd(F, (1.28, 0.24 * q, -0.2)), (1, 0.1 * q, -0.25), "b", jf)
            d.spike(f"vcl{sd}{q + 1}", 0.28, 0.52, vadd(C, (0.85, 0.26 * q, -0.16)), (1, 0.1 * q, -0.45 if s > 0 else -0.2), "b", jh)
    ball(d, "ku", (2.4, 1.5, 0.72), 0.78, "gd", "Root", simple=True)
    d.box("kr", (1.4, 1.4, 0.2), (2.4, 1.5, 0.72), "bd", "Root", rot=yaw(22))
    # Wolkenflügel, halb offen
    f, nr = polar((0.66, 0.62, 0.2))
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        g, dk = ("g", "gd") if s > 0 else ("gl", "gdd")
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        O = (-0.45, 1.05, 5.3)
        W = f(O, 28, 2.6)
        d.joint(jw, "Body", M(O)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(vadd(O, (0.1, -0.3, -0.3))), M(W), 0.5, 0.5, dk, jw, up=M(nr), extend=0.2)
        R1 = cols(M(vsub(f((0, 0, 0), 0, 1), (0, 0, 0))), cross(M(nr), M(f((0, 0, 0), 0, 1))), M(nr))
        P = [f(O, a, r) for a, r in ((22, 4.2), (49, 5.0), (77, 4.8), (105, 3.5))]
        for i, (a, b) in enumerate(((0, 1), (1, 3))):            # Flügelhaut in der Farbe der Seite, Goldstäbe
            tri(d, f"wm{sd}{i}", M(O), M(P[a]), M(P[b]), 0.16 + 0.03 * i, g, jt if i == 0 else jw)
            d.beam(f"wr{sd}{i}", M(vlerp(O, P[b], 0.1)), M(P[b]), 0.26, 0.34, "bd", jt if i == 0 else jw, up=M(nr))
        for i, z in enumerate((2.6, 2.85, 2.8, 2.4)):      # Wolkenballen als Rand
            c = M(vadd(P[i], vmul(nr, 0.05 * (i % 2))))
            for q in range(3):                                   # Sechseck
                d.add(f"wc{sd}{i}{q}", "box", (z, z * 0.577, 0.5 - 0.03 * q - 0.12 * (i % 2)), c, mmul(R1, yaw(60 * q + 13 * i)), "b", jt if i < 2 else jw)
    # gekreuzte Schwänze mit Quasten
    d.joint("Tail1", "Body", (-2.4, 0, 0.9))
    d.box("tw", (0.6, 1.5, 1.0), (-2.75, 0, 0.75), "bd", "Tail1")
    for sd, s in SIDES:
        g, dk = ("g", "gd") if s > 0 else ("gl", "gdd")
        o = 0.0 if s > 0 else 0.55
        T = smooth([mirror(p, s) for p in ((-2.7, 0.45, 0.75), (-3.9, 0.55, 0.65 + o), (-4.9, -0.35, 1.4 + o), (-5.3, -1.4, 2.7 + o), (-5.0, -1.9, 4.2 + o))], 5)
        j1, j2 = f"Tail{sd}1", f"Tail{sd}2"
        d.joint(j1, "Tail1", T[0]), d.joint(j2, j1, T[3])
        for i in range(5):
            w = 0.82 - 0.1 * i
            d.beam(f"ta{sd}{i}", T[i], T[i + 1], w, w, g, j1 if i < 3 else j2, extend=0.24 * w)
        v = norm(vsub(T[5], T[4]))
        d.box(f"tk{sd}", (0.62,) * 3, T[5], dk, j2, rot=rot(roll(45), pitch(35)))
        for i, (n, x) in enumerate((((1, 0, 0), 0.0), ((0, 1, 0), 0.0))):
            blade(d, f"tq{sd}{i}", vadd(T[5], vmul(v, 0.1)), vadd(T[5], vmul(v, 1.75)), 0.95, n, 0.36, "bd", j2)
    return finish(d, never=("w", "ta", "tq", "tk", "ne", "sb", "hlo", "qlo", "hau", "hsk", "hsn", "hbw", "qau", "qsk", "qsn", "qbw", "lth", "lsh", "vth", "vsh", "ku"))

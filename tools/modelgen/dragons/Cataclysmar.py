"""Cataclysmar – Hybrid Infernarch + Glaciakhan, Secret. Kaiser aus Feuer und Eis, schwebt mit gespreizten Klauen und brüllt nach oben.

Erkennungsmerkmal: vier Schwingen als grosses X, über Kreuz verteilt: links oben und rechts unten Feuer, rechts oben und links unten
Eis. Weissgoldener, verdrehter Leib, Krone halb Flammen halb Eiszacken, zwei Schwänze als Doppelhelix.
Gelenke: Neck, Neck2, Wing/WingTip (oben), Wing2/WingTip2 (unten), Arm*, Leg*, TailL1..3 (Feuer), TailR1..3 (Eis), Tail1 (Wurzel).
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.98, 0.88),             # g   Weissgold
    light=(0.40, 0.84, 1.0),       # gl  Eisblau
    dark=(0.98, 0.17, 0.12),       # gd  Feuerrot
    darker=(0.12, 0.30, 0.80),     # gdd tiefes Eisblau
    belly=(1.0, 0.76, 0.24),       # b   Gold
    belly_dark=(1.0, 0.52, 0.10),  # bd  Flammenorange
    mouth=(0.98, 0.36, 0.30),
    teeth=(0.94, 0.99, 1.0),       # w   Eisweiss
    eye=(1.0, 0.90, 0.34),         # am  Glutkern
)
FEUER, EIS = ("gd", "bd", "am"), ("gdd", "gl", "w")


def eyes(d, k, W, e=1.2, z=0.36, pw=0.13):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gd" if s > 0 else "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am" if s > 0 else "gl")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def fit(v, n):
    return norm(vsub(v, vmul(n, dot(v, n))))


def glied(d, pre, sd, s, P, w, names, rolle, kr=3):
    """Arm oder Bein mit gespreizten Klauen: P = Ansatz, Gelenk, Hand; Richtung der Klauen = letztes Stück."""
    A, B, C = P
    ju, jl, jh = names
    d.joint(ju, "Body", A), d.joint(jl, ju, B), d.joint(jh, jl, C)
    d.beam(f"{pre}a{sd}", A, B, w, w * 1.2, "g", ju, extend=w * 0.25)
    d.beam(f"{pre}b{sd}", B, C, w * 0.7, w * 0.74, "g", jl, extend=w * 0.2)
    v = norm(vsub(C, B))
    d.beam(f"{pre}c{sd}", vlerp(B, C, 0.45), vlerp(B, C, 0.8), w * 0.92, w * 0.96, "b", jl)
    q = norm(cross(v, (0.4, 0, 1) if pre == "a" else (1, 0, 0)))
    d.beam(f"{pre}d{sd}", C, vadd(C, vmul(v, w * 0.5)), w * 1.0, w * 0.55, rolle[0], jh, extend=w * 0.1)
    h = vadd(C, vmul(v, w * 0.45))
    for i in range(kr):
        g = (i - (kr - 1) / 2) * 34
        e = norm(vadd(vmul(v, math.cos(math.radians(g))), vmul(q, math.sin(math.radians(g)))))
        blade(d, f"{pre}e{sd}{i}", vadd(h, vmul(q, 0.24 * (i - (kr - 1) / 2))), vadd(h, vmul(e, w * 1.35)), w * 0.42, norm(cross(e, q)), w * 0.3, rolle[2] if rolle is EIS else rolle[1], jh)


def build():
    d = Dino("Cataclysmar", PAL, "Other", 0.65)
    # verdrehter Leib von der Hüfte zum Kopf
    Q = [(-1.1, 0.3, 4.2, 1.15, 1.15), (-1.1, 0.26, 5.0, 1.45, 1.4), (-0.95, 0.12, 6.1, 1.3, 1.2), (-0.35, 0.0, 7.5, 1.95, 1.75), (0.25, 0, 8.7, 1.3, 1.25), (0.45, 0, 9.7, 1.0, 1.0), (0.75, 0, 10.5, 0.9, 0.95)]
    n = 9
    P = smooth([q[:3] for q in Q], n)
    acc = [0.0]
    for a, b in zip(Q, Q[1:]):
        acc.append(acc[-1] + vlen(vsub(b[:3], a[:3])))

    def size(t):
        t *= acc[-1]
        for i in range(len(Q) - 1):
            if t <= acc[i + 1] or i == len(Q) - 2:
                f = min(1.0, max(0.0, (t - acc[i]) / (acc[i + 1] - acc[i])))
                return tuple(Q[i][m] + (Q[i + 1][m] - Q[i][m]) * f for m in (3, 4))
    d.joint("Body", "Root", (-0.6, 0, 6.6))
    d.joint("Neck", "Body", P[6]), d.joint("Neck2", "Neck", P[8])
    for i in range(n):
        a, b = P[i], P[i + 1]
        w, h = size((i + 0.5) / n)
        j = "Body" if i < 6 else "Neck" if i < 8 else "Neck2"
        x = norm(vsub(b, a))
        tw = math.radians(-12 + 24 * min(1, i / 5))                # Drehung: Hüfte nach links, Brust nach rechts
        fr = fit((math.cos(tw), -math.sin(tw), 0.0), x)
        y = cross(vmul(fr, -1), x)
        c = vlerp(a, b, 0.5)
        L = vlen(vsub(b, a))
        d.add(f"sb{i}", "box", (L + 0.42 * h, w, h), c, cols(x, y, vmul(fr, -1)), "g", j)
        d.add(f"su{i}", "box", (L * 1.02, w * 0.58, 0.26 + 0.04 * (i % 2)), vadd(c, vmul(fr, h * 0.52)), cols(x, y, vmul(fr, -1)), "b", j)
        if w > 1.6:
            d.add(f"rb{i}", "box", (L + 0.3, w * 1.18, h * 0.6), c, cols(x, y, vmul(fr, -1)), "g", j)
        if 2 <= i <= 7:                                          # Rückenzacken wechseln Feuer und Eis
            o = vadd(c, vmul(fr, -h * 0.42))
            blade(d, f"rz{i}", vadd(o, vmul(x, 0.2)), vadd(vadd(o, vmul(fr, -0.85)), vmul(x, -0.35)), 0.72, y, 0.2, "gd" if i % 2 else "gdd", j)
    # Kopf brüllt nach oben
    k = dhead(d, (0.7, 0, 10.3), pitch(36), 1.62, parent="Neck2", jaw_open=42, skull=(0.95, 0.88, 0.66), snout=(1.05, 0.54, 0.34), bridge=0.68, taper=0.74, nose="bump",
              brow=20, eye=1.15, upper=2, lower=2, fang=1.5, cheek=False, top="b", lip="b", under="b")
    d.remove(lambda p: p.name in ("hroof", "hju", "hbrt", "hsktop"))
    eyes(d, k, 0.88, 1.25, 0.36)
    # Krone: Goldreif, links Flammen, rechts Eiszacken
    k.box("kr", (0.82, 1.0, 0.2), (-0.02, 0, 0.7), "b")
    for i, (x, y, L, a, b) in enumerate(((0.3, 0.3, 0.7, 0.05, 0.2), (0.02, 0.42, 1.0, -0.2, 0.32), (-0.28, 0.44, 1.3, -0.55, 0.4))):
        k.blade(f"kf{i}", (x, y, 0.72), (x + a * L, y + b * L, 0.72 + L), 0.42, (0.35, 1, 0), 0.24, "am" if i == 1 else "bd")
        crystal(d, f"ke{i}", k.p((x, -y, 0.7)), k.dir((a, -b, 1)), L * 1.62 * 1.05, 0.44, "gl", "Head", tip_role="w", cut=0.55, spin=20)
    k.blade("km", (0.0, 0, 0.74), (-0.35, 0, 1.85), 0.44, (0, 1, 0), 0.26, "b")
    # vier Schwingen als X: Arm, fünf Klingen, Haut dazwischen
    for m, (g, sc, A) in enumerate(((44, 1.0, (-0.75, 0.75, 7.9)), (-34, 0.88, (-0.95, 0.72, 6.7)))):
        v = norm((-0.42, math.cos(math.radians(g)), math.sin(math.radians(g))))
        nn = fit((0.78, 0.5, 0.15), v)
        t = norm(cross(v, nn))
        t = t if t[2] < 0 else vmul(t, -1)
        F = lambda p, a, L, z=0.0: vadd(vadd(p, vmul(nn, z)), vmul(vadd(vmul(v, math.cos(math.radians(a))), vmul(t, math.sin(math.radians(a)))), L * sc))  # noqa: E731
        W = F(A, 0, 1.9)
        G = ((-34, 3.7), (-15, 4.9), (4, 5.6), (24, 5.0), (46, 3.9))
        tag = "2" if m else ""
        for sd, s in SIDES:
            M = lambda p: mirror(p, s)  # noqa: E731
            feuer = (s > 0) == (m == 0)
            R = FEUER if feuer else EIS
            jw, jt = f"Wing{tag}{sd}", f"WingTip{tag}{sd}"
            d.joint(jw, "Body", M(A)), d.joint(jt, jw, M(W))
            d.beam(f"wa{m}{sd}", M(F(A, 0, -0.5)), M(W), 0.56, 0.56, "g", jw, extend=0.1, up=M(nn))
            d.box(f"wk{m}{sd}", (0.74,) * 3, M(W), "b", jt, rot=rot(roll(45), pitch(35)))
            E = []
            for i, (a, L) in enumerate(G):
                z = 0.05 * i
                c = F(W, a, L * 0.6, z)
                if feuer:                                        # Flammenzunge: Spitze biegt nach oben um
                    plate(d, f"wf{m}{sd}{i}", M(F(W, a, 0.2, z)), M(c), 0.9 * sc, 0.16, M(nn), R[1] if i % 2 == 0 else R[0], jt)
                    blade(d, f"wg{m}{sd}{i}", M(F(W, a, L * 0.57, z)), M(F(W, a - 11, L * 1.04, z)), 0.98 * sc, M(nn), 0.19, "am" if i % 2 == 0 else R[1], jt)
                else:                                            # Eisklinge: gerade Säule, weisse Spitze
                    plate(d, f"wf{m}{sd}{i}", M(F(W, a, 0.2, z)), M(c), 0.78 * sc, 0.2, M(nn), R[1] if i % 2 == 0 else R[0], jt)
                    blade(d, f"wg{m}{sd}{i}", M(F(W, a, L * 0.58, z)), M(F(W, a, L * 1.04, z)), 0.78 * sc, M(nn), 0.17, "w", jt)
                E.append(F(W, a, L * 0.56, -0.08))
            for i in range(4):
                tri(d, f"wm{m}{sd}{i}", M(F(W, 0, 0, -0.08)), M(E[i]), M(E[i + 1]), 0.1, R[0], jt)
    # gespreizte Klauen
    for sd, s in SIDES:
        R = FEUER if s > 0 else EIS
        Pa = ((0.05, 0.95, 7.7), (0.95, 1.75, 7.05), (2.0, 2.15, 7.75)) if s > 0 else ((-0.05, 0.95, 7.6), (0.9, 1.7, 6.6), (2.05, 2.0, 6.35))
        glied(d, "a", sd, s, [mirror(p, s) for p in Pa], 0.62, (f"ArmUpper{sd}", f"ArmLower{sd}", f"Hand{sd}"), R)
        Pb = ((-0.75, 0.85, 4.95), (0.2, 1.2, 4.0), (-0.35, 1.45, 2.75)) if s > 0 else ((-0.85, 0.55, 4.8), (-0.05, 1.05, 3.65), (-0.95, 1.3, 2.55))
        glied(d, "l", sd, s, [mirror(p, s) for p in Pb], 0.8, (f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"), R)
    # Doppelhelix: Feuerschwanz und Eisschwanz umeinander
    d.joint("Tail1", "Body", (-1.05, 0.3, 4.4))
    d.beam("tw", (-1.0, 0.3, 4.5), (-1.25, 0.2, 3.6), 1.15, 1.1, "b", "Tail1", up=(1, 0, 0))
    ax = bez((-1.2, 0.2, 3.8), (-1.5, 0, 1.9), (-3.4, 0, 0.6), (-6.4, 0, 1.7), 10)
    for sd, s in SIDES:
        R = FEUER if s > 0 else EIS
        pts = []
        for i, c in enumerate(ax):
            T = norm(vsub(ax[min(10, i + 1)], ax[max(0, i - 1)]))
            a = math.radians(50 * i + (0 if s > 0 else 180))
            r = 0.3 + 0.55 * min(1, i / 2.5)
            y = (0, 1, 0)
            z = norm(cross(T, y))
            pts.append(vadd(c, vadd(vmul(y, r * math.cos(a)), vmul(z, r * math.sin(a)))))
        for i in range(10):
            jn = f"Tail{sd}{min(i, 8) // 3 + 1}"
            if i % 3 == 0 and i < 9:
                d.joint(jn, f"Tail{sd}{i // 3}" if i else "Tail1", pts[i])
            w = 0.62 - 0.03 * i
            d.beam(f"t{sd}{i}", pts[i], pts[i + 1], w, w, R[1] if i % 2 else R[0], jn, extend=0.16)
        e, v = pts[-1], norm(vadd(norm(vsub(pts[-1], pts[-2])), (-0.9, 0.35 * s, 0.25)))
        jn = f"Tail{sd}3"
        if s > 0:
            for i, (g, L, r) in enumerate(((0, 1.9, "am"), (32, 1.4, "bd"), (-32, 1.4, "gd"))):
                blade(d, f"tf{i}", vadd(e, vmul(v, -0.1)), vadd(e, vmul(rotate_about(v, (0, 1, 0), g), L)), 0.8, (0, 1, 0), 0.36 - 0.05 * i, r, jn)
        else:
            for i, (g, L) in enumerate(((0, 1.9), (36, 1.25), (-36, 1.25))):
                crystal(d, f"tf_{i}", vadd(e, vmul(v, -0.1)), rotate_about(v, (0, 1, 0), g), L, 0.42, "gl", jn, tip_role="w", cut=0.5)
    # Brustkern: Gold mit Glut
    return finish(d, neon_names=("wf0L0", "wf0L2", "wf0L4", "wf1R0", "wf1R2", "wf1R4", "tf", "hkf"), never=("sb", "rb", "hau", "hav", "hsk", "hsn", "hbw", "hkr", "hkf", "ke", "wf", "wg", "wa", "tL", "tR", "tw", "aa", "ab", "ad", "la", "lb", "ld"), keep=158)

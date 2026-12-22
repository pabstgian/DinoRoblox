"""Iridoscope – Hybrid Iridrax + Kaleidra (Kristall), Mythic, Grösse 9. Steht hoch auf zwei Beinen vor einem riesigen Rad.

Erkennungsmerkmal: Pfauenrad aus zwölf gespiegelten Kaleidoskop-Feldern hinter dem Körper. Augen im Rad von Iridrax, Mosaikhaut der
tief gehaltenen Flügel von Kaleidra, Krönchen aus drei Rauten. Gelenke: Neck, Neck2, Wing/WingTip, Tail1, Tail2, Ring (Rad).
"""
from dragons._bausteine import *

PAL = palette(
    (0.05, 0.62, 0.40),            # g   Smaragd
    light=(0.45, 0.95, 0.72),      # gl  Mint
    dark=(0.48, 0.20, 0.80),       # gd  Königslila
    darker=(0.21, 0.09, 0.42),     # gdd Nachtviolett
    belly=(0.88, 0.76, 1.0),       # b   Flieder
    belly_dark=(1.0, 0.44, 0.74),  # bd  Pink Kristall
    mouth=(0.95, 0.40, 0.58),
    eye=(1.0, 0.86, 0.30),         # am  Goldlicht
)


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


def eyes(d, k, W, e=1.2, z=0.36, pup=0.12):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh") or p.name in ("hroof", "hbrt", "hju"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pup * e, 0.09 * e, 0.19 * e), (x + 0.065 - pup * e / 2, s * (y + 0.07 - 0.045 * e), z), "k")


def keil(d, name, D, P, A, th, role, j):
    """Rechtwinkliges Dreieck aus EINEM Keil: rechter Winkel bei D."""
    x, z = norm(vsub(P, D)), norm(vsub(A, D))
    c = vadd(D, vmul(vadd(vsub(P, D), vsub(A, D)), 0.5))
    d.add(name, "wedge", (vlen(vsub(P, D)), th, vlen(vsub(A, D))), c, cols(x, cross(z, x), z), role, j)


def build():
    d = Dino("Iridoscope", PAL, "Avian", 0.6)
    Q = [(-2.7, 0, 2.5, 0.6, 0.6), (-2.0, 0, 2.8, 0.95, 0.95), (-1.1, 0, 3.4, 1.4, 1.45), (-0.4, 0, 4.4, 1.1, 1.1), (0.4, 0, 5.5, 1.65, 1.75),
         (0.95, 0, 6.5, 1.05, 1.1), (0.95, 0, 7.6, 0.8, 0.84), (1.05, 0, 8.6, 0.72, 0.75), (1.75, 0, 9.2, 0.68, 0.7)]
    S = leib(d, Q, 12, 2, 5, tails=2, necks=2, up=(-0.6, 0, 1), ring=None, fin="gd", fin_h=0.45, fin_every=2, belly="b")
    d.remove(lambda p: p.name[:3] in ("sf0", "sf1", "sf2") and p.name[3:4] in "ab")
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.2)), pitch(-6), 1.5, parent=S[-1]["j"], jaw_open=14, skull=(0.92, 0.8, 0.62), snout=(1.1, 0.48, 0.31), bridge=0.62,
              taper=0.68, nose="flat", brow=16, eye=1.2, upper=2, lower=1, fang=1.1, top="gd", lip="gd", under="b", cheek=False)
    eyes(d, k, 0.8, 1.25, 0.35)
    for i, (x, y, L) in enumerate(((0.12, 0, 0.8), (0.0, 0.3, 0.6), (0.0, -0.3, 0.6))):          # Krönchen aus drei Rauten
        a, v = (x, y, 0.6), norm((-0.25, y * 1.5, 1))
        e = vadd(a, vmul(v, L))
        d.beam(f"kb{i}", k.p(a), k.p(e), 0.13, 0.13, "gdd", "Head")
        for q, (z, r) in enumerate(((0.85, "gdd"), (0.62, "bd" if i else "gl"), (0.3, "am"))):
            gem(d, f"kr{i}{q}", k.p(e), k.dir(v), k.dir((1, y, 0.2)), z * (1 if i else 1.2), 0.16 + 0.1 * q, r, "Head")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.2, s * 0.28, 0.5), (-1, s * 0.35, 0.35), 1.2, 0.2, 2, 14, (0, 1, 0), "gdd", "b")
        drake_leg(d, sd, s, (-0.9, 0.8, 3.35), (-0.85, 1.05, 1.9), (-0.35, 1.15, 0.16), 1.0, dark="gd", claw=0.36, scale="gl", toes=2)
        # Mosaikflügel: tief und offen
        S_, E, W, R = (0.35, 0.8, 6.1), (0.1, 2.3, 6.1), (0.6, 3.6, 5.6), (-1.0, 0.65, 4.2)
        T = [(-1.5, 6.6, 5.0), (-2.5, 5.7, 2.6), (-2.5, 3.2, 1.9)]
        a, e, w, r = (mirror(p, s) for p in (S_, E, W, R))
        T = [mirror(p, s) for p in T]
        jw, jt = d.joint(f"Wing{sd}", "Body", a), d.joint(f"WingTip{sd}", f"Wing{sd}", w)
        d.beam(f"wa{sd}", a, e, 0.42, 0.42, "g", jw, extend=0.25)
        d.beam(f"wb{sd}", e, w, 0.34, 0.34, "g", jw, extend=0.2)
        d.box(f"wk{sd}", (0.46,) * 3, w, "am", jt, rot=rot(roll(45), pitch(35)))
        for i in range(2):
            p, q = T[i], T[i + 1]
            m = vlerp(vlerp(p, q, 0.5), w, 0.12)
            a1, b1 = vlerp(w, p, 0.55), vlerp(w, q, 0.55)
            tri(d, f"wi{sd}{i}", w, a1, b1, 0.1, ("bd", "gl")[i], jt)
            tri(d, f"wm{sd}{i}", a1, b1, m, 0.14, ("gl", "am")[i], jt)
            tri(d, f"wl{sd}{i}", a1, p, m, 0.1, "gd", jt)
            tri(d, f"wr{sd}{i}", b1, m, q, 0.1, "gd", jt)
        for i, t in enumerate(T):
            d.beam(f"wf{sd}{i}", w, t, 0.17, 0.2, "gdd", jt, extend=0.05)
        tri(d, f"wn{sd}", w, T[2], e, 0.1, "g", jw), tri(d, f"wo{sd}", e, T[2], r, 0.1, "gd", jw), tri(d, f"wp{sd}", e, r, a, 0.1, "g", jw)
    # Rad: zwölf Felder, jedes in der Mitte gespiegelt
    C = (-1.75, 0, 3.7)
    d.joint("Ring", "Tail1", C)

    def achse(g):
        g = math.radians(g)
        return norm((-0.42, math.cos(g), math.sin(g))), norm((1.0, 0.42 * math.cos(g), 0.42 * math.sin(g)))
    st = 196 / 12
    R1 = 5.6
    for i in range(12):
        g = -8 + st * (i + 0.5)
        v, nn = achse(g)
        c, m = vadd(C, vmul(v, 0.2)), vadd(C, vmul(v, R1))
        q = norm(cross(nn, v))
        b = R1 * math.tan(math.radians(st / 2)) * 0.97
        r1, r2 = (("gd", "g") if i % 2 else ("g", "gd"))
        keil(d, f"ra{i}", m, vadd(m, vmul(q, b)), c, 0.12, r1, "Ring")
        keil(d, f"rc{i}", m, vadd(m, vmul(q, -b)), c, 0.15, r2, "Ring")
        for n, (r, z, th, ro) in enumerate(((R1 + 0.15, 2.0, 0.2, "gdd"), (R1 + 0.15, 1.45, 0.3, "gl" if i % 2 else "bd"), (R1 + 0.15, 0.72, 0.42, "am"),
                                            (3.6, 1.0, 0.24, "bd" if i % 2 else "gl"))):
            gem(d, f"re{i}{n}", vadd(C, vmul(v, r)), v, nn, z, th, ro, "Ring")
        if i:
            v, nn = achse(-8 + st * i)
            gem(d, f"rd{i}", vadd(C, vmul(v, 4.55)), v, nn, 0.8, 0.27, "b", "Ring")
    return finish(d, never=("hsk", "kr", "kb", "hk", "hau", "ra", "rc", "re", "w", "sb", "l", "hk"))

"""Anvilarch – Hybrid Moltenarch + Stokehorn (Feuer), Mythic, Grösse 9. Schmiede-Drache auf vier Beinen, Vorderkörper hoch.

Erkennungsmerkmal: Amboss auf dem geraden Rücken und riesiger Schmiedehammer am Schwanz. Blasebalg-Flügel mit Falten zwischen
Messingrippen, zwei lange Zangenhörner halten ein glühendes Stück Eisen, Glutfugen in Hals und Schwanz.
Gelenke: Neck..Neck3, TongL/TongR (Zangenhörner), Wing/WingTip, Leg*/Front*, Anvil, Tail1..4, Hammer.
"""
from dragons._bausteine import *

PAL = palette(
    (0.36, 0.54, 0.82),            # g   Stahlblau
    light=(0.70, 0.82, 0.98),      # gl  blanker Stahl
    dark=(0.23, 0.33, 0.58),       # gd  dunkler Stahl
    darker=(0.13, 0.15, 0.26),     # gdd Gusseisen
    belly=(1.0, 0.84, 0.40),       # b   Messing hell
    belly_dark=(0.92, 0.60, 0.16), # bd  Messing
    mouth=(1.0, 0.36, 0.08),       # p   Glutorange
    mouth_dark=(0.66, 0.18, 0.08), # pd  Balgleder
    eye=(1.0, 0.66, 0.12),         # am  Glut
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


def eyes(d, k, W, e=1.2, z=0.36, pup=0.12, ring="gdd"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh") or p.name in ("hroof", "hbrt", "hju"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pup * e, 0.09 * e, 0.19 * e), (x + 0.065 - pup * e / 2, s * (y + 0.07 - 0.045 * e), z), "k")


def polar(nr):
    """Flügelebene der linken Seite mit Normale nr: f(o, Winkel, r, up), Winkel 0 = oben, 90 = nach aussen/hinten, up = Versatz."""
    nr = norm(nr)
    e1 = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
    e2 = cross(e1, nr)

    def f(o, a, r, up=0.0):
        a = math.radians(a)
        return vadd(vadd(o, vmul(nr, up)), vadd(vmul(e1, r * math.cos(a)), vmul(e2, r * math.sin(a))))
    return f, nr


def build():
    d = Dino("Anvilarch", PAL, "Sauropod", 0.53)
    Q = [(-9.0, 0, 5.9, 0.62, 0.62), (-8.5, 0, 4.2, 0.76, 0.76), (-6.8, 0, 2.95, 1.0, 1.0), (-4.4, 0, 3.4, 1.4, 1.4), (-2.6, 0, 4.0, 2.05, 2.1), (-0.7, 0, 4.15, 1.9, 1.9), (1.0, 0, 4.7, 2.5, 2.6),
         (2.3, 0, 5.9, 1.65, 1.75), (2.75, 0, 7.3, 1.2, 1.25), (2.75, 0, 8.6, 1.02, 1.05), (3.4, 0, 9.5, 0.95, 1.0)]
    S = leib(d, Q, 16, 4, 7, tails=4, necks=3, ring=None, fin=None, belly="bd")
    for i, q in enumerate(S):
        if (q["u"] > 0.6 or q["u"] < 0.28) and q["w"] < 1.6:                       # Hals- und Schwanzplatten mit Glutfuge
            if i % 2 == 0:
                next(p for p in d.parts if p.name == f"sb{i}").role = "gd"
            else:
                d.add(f"gf{i}", "box", (0.14, q["w"] * 1.04, q["h"] * 1.04), q["at"](q["L"] * 0.56, 0, 0), cols(q["x"], q["y"], q["z"]), "am", q["j"])
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "su3"))
    k = dhead(d, (3.45, 0, 9.2), pitch(-6), 1.95, parent=S[-1]["j"], jaw_open=16, skull=(0.98, 0.9, 0.68), snout=(1.02, 0.6, 0.4), bridge=0.66, taper=0.86, nose="bump",
              brow=20, eye=1.15, upper=2, lower=1, fang=1.4, cheek=False, top="bd", lip="gdd", under="gd")
    eyes(d, k, 0.9, 1.25, 0.38)
    for p in d.parts:
        if p.name in ("hjw", "hjb"):
            p.role = "gd"
    # Zangenhörner: Bogen nach aussen, Backen treffen sich, dazwischen glühendes Eisen
    for sd, s in SIDES:
        jt = f"Tong{sd}"
        d.joint(jt, "Head", k.p((-0.15, 0.3 * s, 0.6)))
        H = [k.p((x, s * y, z)) for x, y, z in ((-0.12, 0.3, 0.5), (-0.42, 0.78, 1.0), (-0.75, 1.0, 1.7), (-0.95, 0.72, 2.4), (-0.98, 0.3, 2.8))]
        for i in range(4):
            w = (0.62, 0.54, 0.46, 0.4)[i]
            d.beam(f"zh{sd}{i}", H[i], H[i + 1], w, w, "bd" if i < 3 else "gl", jt, up=(1, 0, 0), extend=0.2)
        d.beam(f"zm{sd}", vlerp(H[0], H[1], 0.55), vlerp(H[0], H[1], 0.8), 0.8, 0.8, "gdd", jt, up=(1, 0, 0))
        d.beam(f"zb{sd}", H[4], vadd(H[4], k.dir((-0.12, 0.02 * s, 0.95))), 0.34, 0.62, "gl", jt, up=(1, 0, 0), extend=0.25)      # Zangenbacke
        k.blade(f"wk{sd}", (-0.1, s * 0.46, 0.25), (-0.8, s * 0.85, 0.12), 0.46, (0, s, 0.6), 0.16, "bd")
    d.add("ge", "box", (0.62, 1.0, 0.62), k.p((-1.04, 0, 3.12)), k.f.r, "am", "TongL")
    # Amboss auf dem Rücken: Fuss, Taille, Bahn, Horn, Glutfleck
    d.joint("Anvil", "Body", (-2.3, 0, 5.1))
    d.box("af", (2.1, 1.7, 0.42), (-2.35, 0, 5.25), "gdd", "Anvil"), d.box("ag", (1.7, 1.35, 0.3), (-2.35, 0, 5.55), "gd", "Anvil")
    d.box("at", (1.05, 0.95, 0.8), (-2.35, 0, 6.0), "gdd", "Anvil")
    d.box("ab", (2.5, 1.5, 0.72), (-2.55, 0, 6.65), "gdd", "Anvil"), d.box("ac", (2.56, 1.56, 0.2), (-2.55, 0, 7.05), "gl", "Anvil")
    blade(d, "ah", (-1.32, 0, 6.72), (0.35, 0, 6.95), 1.3, (0, 0, 1), 0.62, "gdd", "Anvil")
    blade(d, "ai", (-1.32, 0, 7.06), (0.3, 0, 7.06), 1.2, (0, 0, 1), 0.16, "gl", "Anvil")
    d.box("aj", (0.8, 0.8, 0.12), (-2.7, 0, 7.18), "am", "Anvil", rot=yaw(12))
    for sd, s in SIDES:
        d.beam(f"ar{sd}", (-2.35, 0.75 * s, 5.4), (-2.35, 1.24 * s, 4.1), 0.5, 0.2, "bd", "Anvil", up=(0, s, 0.4))                  # Messinggurt
    for p in d.parts:                                            # Amboss grösser, Horn zeigt nach hinten
        if p.joint == "Anvil" and p.name[:2] != "ar":
            q = (-2.35, 0, 5.05)
            v = vmul(vsub(p.pos, q), 1.3)
            p.pos, p.size = vadd(q, (-0.35 - v[0], v[1], v[2])), vmul(p.size, 1.3)
            p.rot = mmul(yaw(180), p.rot)
    # Blasebalg-Flügel: Rippen abwechselnd vor und hinter der Ebene = Falten
    f, nr = polar((0.7, 0.55, 0.2))
    A, E, W = (1.0, 1.1, 5.7), (0.4, 2.2, 6.7), (0.45, 2.9, 7.8)
    G = ((-16, 4.7), (4, 5.2), (24, 5.5), (44, 5.4), (64, 5.1), (84, 4.7), (104, 4.2))
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(A)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(A), M(E), 0.62, 0.62, "g", jw, extend=0.35), d.beam(f"wb{sd}", M(E), M(W), 0.54, 0.54, "g", jw, extend=0.3)
        d.box(f"wh{sd}", (0.9, 0.9, 0.9), M(W), "b", jt, rot=rot(roll(45), pitch(35)))
        T = [f(W, g, L, 0.34 * (1 if i % 2 else -1)) for i, (g, L) in enumerate(G)]
        for i, t in enumerate(T):
            edge = i in (0, 6)
            d.beam(f"wr{sd}{i}", M(W), M(vlerp(W, t, 1.06)), 0.42 if edge else 0.2, 0.62 if edge else 0.24, "gl" if edge else "bd", jt, up=M(nr))
            if i < 6:
                tri(d, f"wm{sd}{i}", M(W), M(t), M(T[i + 1]), 0.1, "p" if i % 2 == 0 else "pd", jt)
        tri(d, f"wo{sd}", M(E), M(T[6]), M((-0.7, 1.0, 5.2)), 0.1, "pd", jw), tri(d, f"wp{sd}", M(E), M((-0.7, 1.0, 5.2)), M(A), 0.12, "p", jw)
        # Schulterplatte mit glühender Niete, Hüftniete
        d.box(f"sp{sd}", (1.5, 0.38, 1.4), (1.0, 1.36 * s, 5.1), "bd", rot=mmul(roll(-20 * s), pitch(-16)))
        gem(d, f"sn{sd}", (1.02, 1.6 * s, 5.12), (0, 0, 1), (0, s, 0.35), 0.8, 0.2, "am")
        gem(d, f"hg{sd}", (-2.6, 1.3 * s, 3.9), (0, 0, 1), (0, s, 0), 1.1, 0.24, "bd")
    drake_legs4(d, -2.5, 1.2, 1.0, 3.6, 1.32, wf=1.25, toes=3, stance=1.14, nail="b", dark="gdd", claw=0.3, bend=1.2)
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)
    q = next(q for q in S if q["j"] == "Neck")
    d.add("kg", "box", (0.42, q["w"] * 1.24, q["h"] * 1.2), q["c"], cols(q["x"], q["y"], q["z"]), "bd", "Neck")
    # Hammer am Schwanz
    e, v = Q[0][:3], norm((-0.15, 0, 1))
    d.joint("Hammer", S[0]["j"], e)
    d.beam("hs", vadd(e, (0, 0, -0.2)), vadd(e, vmul(v, 1.1)), 0.5, 0.5, "bd", "Hammer", up=(1, 0, 0))
    c, R0 = vadd(e, vmul(v, 1.95)), pitch(-8)
    d.add("hk", "box", (2.6, 1.5, 1.5), c, R0, "gdd", "Hammer")
    for i, x in enumerate((-0.95, 0.95)):
        d.add(f"hb{i}", "box", (0.34, 1.66, 1.66), vadd(c, mvec(R0, (x, 0, 0))), R0, "bd", "Hammer")
        d.add(f"hf{i}", "box", (0.5, 1.8, 1.8), vadd(c, mvec(R0, (x * 1.58, 0, 0))), R0, "gl", "Hammer")
    d.add("hg", "box", (0.9, 1.6, 0.42), c, R0, "am", "Hammer"), d.add("ht", "box", (0.62, 0.62, 0.3), vadd(c, mvec(R0, (0, 0, 0.85))), R0, "bd", "Hammer")
    for p in d.parts:                                            # Hammerkopf wuchtig
        if p.name[:2] in ("hk", "hb", "hf", "hg", "ht") and p.joint == "Hammer":
            p.pos, p.size = vadd(c, vmul(vsub(p.pos, c), 1.32)), vmul(p.size, 1.32)
    return finish(d, never=("w", "hs", "sb", "a", "hk", "hb", "hf", "zh", "zb", "ge", "hau", "hsk", "hsn", "lth", "ltk", "lsh", "lfe", "vth", "vtk", "vsh"))

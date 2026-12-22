"""Vinethyst – Hybrid Amethron + Rankwing (Kristall + Tempel), Legendary, Grösse 8. Langhals-Drache aus dem Kristallweinberg.

Erkennungsmerkmal: leuchtende Amethyst-Trauben hängen vom sehr hohen Hals, von den Flügeln und vom Schwanz. Zwei grosse
fünflappige Weinblatt-Flügel, dunkelgrüne Ranken winden sich um Hals und Schwanz, ein Rankenkranz umgibt den Kopf.
Gelenke: Neck..Neck4, Wing/WingTip, GrapeL/R (Flügeltrauben), Grape1..3 (Halstrauben), Tail1..4, TailGrape.
"""
from dragons._bausteine import *

PAL = palette(
    (0.86, 0.66, 0.92),            # g   Malve
    light=(0.42, 0.78, 0.30),      # gl  Weinblatt
    dark=(0.12, 0.46, 0.24),       # gd  Ranke dunkelgrün
    darker=(0.30, 0.14, 0.44),     # gdd Traubendunkel
    belly=(1.0, 0.93, 0.92),       # b   Creme-Rosa
    belly_dark=(0.56, 0.20, 0.86), # bd  Amethyst
    mouth=(0.94, 0.42, 0.58),
    eye=(0.86, 0.46, 1.0),         # am  Amethystlicht
)


def prof(*st):
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def eyes(d, k, W, e=1.2, z=0.36):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.065 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def traube(d, name, c, z, j, par, leaf=True):
    """Kristalltraube: hängt am Punkt c, sechs Kristallbeeren (3-2-1), oben ein Blatt. z = Grösse."""
    d.joint(j, par, c)
    R0 = rot(roll(45), pitch(35))
    for i, (x, y, h, r) in enumerate(((0.3, 0.0, 0.4, "am"), (-0.16, 0.3, 0.42, "bd"), (-0.16, -0.3, 0.38, "bd"), (0.02, 0.17, 0.82, "am"), (0.02, -0.17, 0.86, "bd"),
                                      (0.0, 0.0, 1.24, "am"))):
        d.box(f"{name}{i}", ((0.46 if i < 5 else 0.38) * z,) * 3, vadd(c, (x * z, y * z, -h * z)), r, j, rot=R0)
    if leaf:
        gem(d, name + "l", vadd(c, (0, 0, -0.06 * z)), (1, 0, 0.2), (0.25, 0, 1), 0.95 * z, 0.1, "gl", j)


def build():
    d = Dino("Vinethyst", PAL, "Sauropod", 0.7)
    P = smooth([(-7.4, 0, 3.3), (-6.3, 0, 2.2), (-4.6, 0, 2.2), (-2.9, 0, 3.15), (-1.3, 0, 3.75), (0.3, 0, 3.8), (1.5, 0, 4.7), (2.2, 0, 6.2), (2.3, 0, 7.9),
                (2.05, 0, 9.5), (2.5, 0, 10.9), (3.5, 0, 11.4)], 18)
    S = serpent(d, P, prof((0, 0.36, 0.36), (0.22, 0.86, 0.86), (0.36, 1.75, 1.8), (0.46, 1.55, 1.5), (0.56, 2.25, 2.4), (0.68, 1.3, 1.4), (0.85, 0.98, 1.0), (1, 0.86, 0.9)),
                body=(0.32, 0.6), tails=4, necks=4, ring=None, fin=None, belly="b", extend=0.3)
    for i, q in enumerate(S):                                    # runde Flanken
        if q["w"] > 1.5:
            d.add(f"rb{i}", "box", (q["L"] + 0.3, q["w"] * 1.15, q["h"] * 0.6), q["c"], cols(q["x"], q["y"], q["z"]), "g", q["j"])
    for i in (1, 2, 3, 11, 12, 13, 14, 15):                      # Ranke windet sich um Schwanz und Hals: schräge Bänder
        q = S[i]
        Rm = mmul(cols(q["x"], q["y"], q["z"]), mmul(yaw(24 if i % 2 else -24), pitch(14)))
        d.add(f"ra{i}", "box", (0.28, q["w"] * 1.26, q["h"] * 1.22), q["c"], Rm, "gd", q["j"])
        if i > 3:
            s = 1 if i % 2 else -1
            gem(d, f"rl{i}", q["at"](0.1, s * q["w"] * 0.72, q["h"] * 0.2), vadd(q["x"], (0, 0.5 * s, 0)), (0.5, s, 0.2), 0.75, 0.1, "gl", q["j"])
    k = dhead(d, vadd(P[-1], (0.05, 0, -0.2)), pitch(-14), 1.65, parent=S[-1]["j"], jaw_open=17, skull=(0.95, 0.86, 0.66), snout=(1.05, 0.56, 0.36), bridge=0.7, taper=0.82,
              nose="bump", brow=12, eye=1.25, upper=3, lower=1, tooth=0.12, fang=1.2, cheek=False, top="bd", lip="bd", under="b")
    d.remove(lambda p: p.name in ("hroof", "hju", "hbrt", "su0", "su1", "su2"))
    eyes(d, k, 0.86, 1.25, 0.37)
    # Rankenkranz: Ring hinter den Augen, Blätter zeigen nach aussen, oben zwei Blatthörner
    pt = lambda a, r: k.p((-0.16, r * math.cos(math.radians(a)), 0.34 + r * 0.95 * math.sin(math.radians(a))))  # noqa: E731
    for i in range(8):
        d.beam(f"kr{i}", pt(45 * i + 22.5, 0.7), pt(45 * i + 67.5, 0.7), 0.27, 0.27, "gd", "Head", up=k.dir((1, 0, 0)), extend=0.14)
        if i not in (5,):
            a = 45 * i + 45
            L = 1.5 if a in (45, 135) else 1.15
            o = vsub(pt(a, 1.0), pt(a, 0.0))
            gem(d, f"kb{i}", vadd(pt(a, 1.02), k.dir((-0.12, 0, 0))), o, k.dir((1, 0, 0.1)), L, 0.16, "gl", "Head")
    # Halstrauben hängen an Stielen vor dem Hals
    for n, i in enumerate((15, 12)):
        q = S[i]
        a, c = q["at"](0, 0, -q["h"] * 0.4), vadd(q["c"], (1.05 + 0.15 * n, 0, 0.45))
        traube(d, f"tr{n}", c, 1.25 + 0.15 * n, f"Grape{n + 1}", q["j"])
        d.beam(f"ts{n}", a, c, 0.16, 0.16, "gd", q["j"], extend=0.1)
    # Weinblatt-Flügel
    A, E, W = (0.45, 1.0, 5.0), (-0.3, 2.1, 6.1), (-0.15, 3.0, 7.2)
    nr = norm((0.66, 0.6, 0.2))
    fit = lambda v: norm(vsub(v, vmul(nr, dot(v, nr))))  # noqa: E731
    u, w = fit((0.0, 0.3, 1.0)), fit((-1.0, 0.9, 0.0))
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        jw, jt, n = f"Wing{sd}", f"WingTip{sd}", M(nr)
        d.joint(jw, "Body", M(A)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(A), M(E), 0.56, 0.56, "gd", jw, extend=0.4), d.beam(f"wb{sd}", M(E), M(W), 0.44, 0.44, "gd", jw, extend=0.3)
        low = None
        for i, (g, L, B) in enumerate(((-22, 3.3, 2.1), (16, 4.7, 2.5), (54, 5.2, 2.6), (92, 4.4, 2.4), (130, 3.4, 2.1))):
            a = math.radians(g)
            v = vadd(vmul(u, math.cos(a)), vmul(w, math.sin(a)))
            o = vadd(W, vmul(nr, 0.05 * (i % 2)))
            m = vadd(o, vmul(v, L * 0.6))
            blade(d, f"wi{sd}{i}", M(vadd(m, vmul(v, 0.01))), M(vadd(o, vmul(v, -0.3))), B, n, 0.11, "gl", jt)
            blade(d, f"wt{sd}{i}", M(m), M(vadd(o, vmul(v, L))), B, n, 0.11, "gl", jt)
            d.beam(f"wr{sd}{i}", M(o), M(vadd(o, vmul(v, L * 0.86))), 0.2, 0.26, "gd", jt, up=n)
            low = m if i == 4 else low
            if i == 3:
                tip = vadd(o, vmul(v, L * 0.78))
        R0 = (-1.2, 0.85, 4.4)
        tri(d, f"wo{sd}", M(W), M(low), M(E), 0.09, "gl", jw), tri(d, f"wp{sd}", M(E), M(low), M(R0), 0.09, "gl", jw), tri(d, f"wq{sd}", M(E), M(R0), M(A), 0.09, "gl", jw)
        traube(d, f"tw{sd}", M(vadd(tip, (0, 0, -0.1))), 1.45, f"Grape{sd}", jt, leaf=False)
        gem(d, f"hg{sd}", (-2.4, 1.05 * s, 3.55), (0, 0, 1), (0, s, 0.1), 0.85, 0.2, "bd")
    drake_legs4(d, -2.3, 0.75, 0.86, 3.2, 1.12, wf=1.02, toes=2, stance=1.1, nail="bd", dark="gd", claw=0.3, bend=1.35)
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)
    # Schwanz: Rebe mit Kristalltraube
    e = vadd(P[0], (-0.5, 0, 0.15))
    d.beam("zs", P[0], e, 0.26, 0.26, "gd", S[0]["j"], extend=0.2)
    traube(d, "zt", vadd(e, (0, 0, 0.1)), 1.7, "TailGrape", S[0]["j"])
    return finish(d, first=("hut", "hlt", "hno", "rl"), never=("wi", "wt", "wo", "wp", "wq", "sb", "tr", "tw", "zt", "kr"))

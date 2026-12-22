"""Amphimaw – Hybrid Doublemaw + Obsidile (Feuer), Legendary, Grösse 7. Langer flacher Krokodil-Drache mit zwei gleichen Enden.

Erkennungsmerkmal: vorne und hinten je ein langer Hals mit gleich grossem Krokodilkopf, beide ziehen in ihre Richtung. Vordere
Hälfte flaschengrün mit Goldzacken (Obsidile), hintere weinrot mit Glaszacken; kurze breite Flügel genau in der Mitte.
Gelenke: Neck, Neck2, Head, Jaw, Tail1..3 (hinterer Hals), Maw, MawJaw (hinterer Kopf wie bei Doublemaw), Wing/WingTip, Leg*/Front*.
"""
from dragons._bausteine import *

PAL = palette(
    (0.10, 0.56, 0.36),            # g   Flaschengrün
    light=(0.74, 0.94, 1.0),       # gl  Rauchglas hell
    dark=(0.05, 0.34, 0.24),       # gd  Dunkelgrün
    darker=(0.66, 0.10, 0.24),     # gdd Weinrot
    belly=(0.98, 0.88, 0.66),      # b   Sand
    belly_dark=(1.0, 0.76, 0.20),  # bd  Gold
    mouth=(0.96, 0.44, 0.40),
    mouth_dark=(0.42, 0.05, 0.15), # pd  dunkles Weinrot
    eye=(1.0, 0.86, 0.24),         # am  Bernstein
)


def prof(*st):
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def krokokopf(d, at, R0, sc, j, jj, parent, pre, main, top, horn_r, nail):
    """Langer flacher Krokodilkopf: Augenwülste, Nasenwulst, viele Zähne, zwei Hörner."""
    k = dhead(d, at, R0, sc, j=j, jj=jj, parent=parent, pre=pre, jaw_open=24, skull=(0.95, 0.98, 0.56), snout=(1.55, 0.62, 0.3), bridge=0.45, taper=0.76,
              nose="bump", brow=None, upper=4, lower=2, tooth=0.19, fang=1.2, cheek=False, main=main, top=top, lip=top, under="b", jaw=(0.96, 0.2))
    d.remove(lambda p: p.name in (pre + "brt", pre + "ju", pre + "roof") or p.name[:3] in (pre + "so", pre + "ey", pre + "pu", pre + "sh"))
    x = k.a["x1"]
    for sd, s in SIDES:
        k.box(f"wu{sd}", (0.56, 0.34, 0.36), (x - 0.24, s * 0.37, 0.6), top)                       # Augenwulst
        k.box(f"av{sd}", (0.4, 0.26, 0.24), (x - 0.12, s * 0.445, 0.56), "am")
        k.box(f"aw{sd}", (0.13, 0.13, 0.25), (x + 0.03, s * 0.53, 0.56), "k")
        k.horn(f"ho{sd}", (-0.2, s * 0.32, 0.5), (-0.95, s * 0.35, 0.4), 1.35, 0.25, 2, 20, (0, 1, 0), horn_r, "b")
        k.blade(f"oh{sd}", (-0.1, s * 0.44, 0.2), (-0.72, s * 0.9, 0.14), 0.42, (0.3, 0, 1), 0.14, horn_r)
    return k


def build():
    d = Dino("Amphimaw", PAL, "Sprawler", 0.73)
    P = smooth([(-5.35, 0.75, 6.1), (-5.0, 0.6, 5.1), (-4.9, 0.35, 4.0), (-3.9, 0.1, 2.95), (-2.4, 0, 2.5), (0, 0, 2.4), (2.4, 0, 2.5), (3.9, 0, 2.95), (4.75, 0, 3.9), (4.75, 0, 4.9), (5.1, 0, 5.75)], 16)
    S = serpent(d, P, prof((0, 0.78, 0.8), (0.24, 0.95, 0.95), (0.36, 1.9, 1.15), (0.5, 1.75, 1.1), (0.64, 1.9, 1.15), (0.77, 0.95, 0.95), (1, 0.78, 0.8)),
                body=(0.33, 0.68), tails=3, necks=2, ring=None, fin=None)
    n = len(S)
    for i, q in enumerate(S):
        hinten = i < n / 2
        if hinten:
            next(p for p in d.parts if p.name == f"sb{i}").role = "gdd"
        if q["w"] > 1.2:                                          # runde Flanken
            d.add(f"rb{i}", "box", (q["L"] + 0.2, q["w"] * 1.14, q["h"] * 0.6), q["c"], cols(q["x"], q["y"], q["z"]), "gdd" if hinten else "g", q["j"])
        h = q["h"] * 0.5
        if i % 2 == (1 if hinten else 0) and 0 < i < n - 1:      # Zacken zeigen vom Kopf weg
            s = 1 if hinten else -1
            L = 0.95 if 4 < i < n - 5 else 0.75
            blade(d, f"za{i}", q["at"](-0.2 * s, 0, h - 0.1), q["at"](0.35 * s, 0, h + L), 0.72, q["y"], 0.2, "gl" if hinten else "bd", q["j"], mat="Glass" if hinten else None)
    a = P[-1]
    krokokopf(d, vadd(a, (0.1, 0, -0.2)), pitch(-5), 1.42, "Head", "Jaw", S[-1]["j"], "h", "g", "gd", "bd", "bd")
    a = P[0]
    krokokopf(d, vadd(a, (-0.1, 0, -0.2)), rot(yaw(172), pitch(-5)), 1.42, "Maw", "MawJaw", S[0]["j"], "m", "gdd", "pd", "gl", "gl")
    # kurze breite Flügel: Mittelrippe hoch, zu beiden Seiten gleich geschwungen
    T = [(2.5, 2.3, 4.35), (1.75, 4.0, 5.2), (0, 4.9, 6.5), (-1.75, 4.0, 5.2), (-2.5, 2.3, 4.35)]
    for sd, s in SIDES:
        A, W = mirror((0, 0.8, 2.75), s), mirror((0, 2.0, 4.3), s)
        F, B = mirror((1.15, 0.9, 2.75), s), mirror((-1.15, 0.9, 2.75), s)
        t = [mirror(p, s) for p in T]
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", A), d.joint(jt, jw, W)
        d.beam(f"wa{sd}", A, W, 0.44, 0.44, "bd", jw, extend=0.2)
        d.box(f"wk{sd}", (0.5,) * 3, W, "bd", jt, rot=rot(roll(45), pitch(35)))
        for i, p in enumerate(t):
            d.beam(f"wf{sd}{i}", W, p, 0.2, 0.2, "bd" if i < 3 else "gl", jt, extend=0.1)
        for i in range(4):
            m = vlerp(vlerp(t[i], t[i + 1], 0.5), W, 0.16)
            r = ("g", "gd", "pd", "gdd")[i]
            tri(d, f"wm{sd}{i}", W, t[i], m, 0.1, r, jt), tri(d, f"wn{sd}{i}", W, m, t[i + 1], 0.1, r, jt)
        for q, e, r, nm in ((F, t[0], "gd", "v"), (B, t[4], "pd", "h")):
            tri(d, f"wo{nm}{sd}", A, W, e, 0.1, r, jw), tri(d, f"wp{nm}{sd}", A, e, q, 0.1, r, jw)
    # kurze gespreizte Beine, vorne grün mit Gold, hinten weinrot mit Glaskrallen
    for sd, s in SIDES:
        drake_leg(d, sd, s, (2.0, 0.85, 2.35), (2.05, 1.6, 1.5), (2.35, 1.75, 0.16), 0.95, ("FrontUpper", "FrontLower", "FrontFoot"), pre="v", front=True, main="g", dark="gd", nail="bd", claw=0.36, toes=2)
        drake_leg(d, sd, s, (-2.0, 0.85, 2.35), (-2.05, 1.6, 1.5), (-2.05, 1.75, 0.16), 0.95, main="gdd", dark="pd", nail="gl", claw=0.36, toes=2)
    # Naht in der Mitte: Goldgurt
    d.box("na", (0.44, 2.12, 1.24), (0, 0, 2.4), "bd")
    for p in d.parts:                                            # Farbnaht unter dem Gurt: kein Flackern
        if p.name in ("sb7", "rb7"):                             # hintere Hälfte minimal schlanker
            p.size = (p.size[0], p.size[1] * 0.95, p.size[2] * 0.95)
    return finish(d, never=("wm", "wn", "wo", "wp", "wa", "wf", "za", "rb", "hsn", "msn", "hwu", "mwu", "hav", "mav"))

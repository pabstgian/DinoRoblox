"""Koilong – Hybrid Jadelong + Jadefin (Tempel), Mythic, Grösse 8. Koi, der im Aufstieg zum Drachen wird.

Erkennungsmerkmal: steigt als grosses S fast senkrecht aus dem Wasser hoch; unten rot-weiss gescheckter Koi mit breiter Schleierflosse
(Jadefin), nach oben immer mehr Goldschuppen, oben goldener Drachenkopf mit jungem Geweih und Barteln (Jadelong). Zwei Schleierflossen
als Flügel. Gelenke: Neck, Neck2, Wing/WingTip, FlipperFront (Klauenarme), Fin (Bauchflossen), Tail1..4, Water (Spritzkranz).
"""
from dragons._bausteine import *

PAL = palette(
    (0.95, 0.20, 0.14),            # g   Koirot
    light=(1.0, 0.50, 0.40),       # gl  Schleierrot
    dark=(0.72, 0.08, 0.10),       # gd  Dunkelrot
    darker=(0.36, 0.80, 0.96),     # gdd Wasserblau
    belly=(1.0, 0.98, 0.95),       # b   Weiss
    belly_dark=(1.0, 0.74, 0.18),  # bd  Gold
    mouth=(0.92, 0.32, 0.36),
    eye=(1.0, 0.90, 0.40),         # am  Goldlicht
)


def prof(*st):
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def eyes(d, k, W, e=1.2, z=0.36, ring="gd"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.14 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.08 * e, s * (y + 0.065 - 0.045 * e), z), "k")


def build():
    d = Dino("Koilong", PAL, "MarineReptile", 0.61)
    P = smooth([(-2.6, 0, 2.3), (-1.5, 0, 1.55), (0.1, 0, 1.6), (1.35, 0, 2.6), (1.45, 0, 4.1), (0.45, 0, 5.3), (-0.75, 0, 6.4), (-1.0, 0, 7.8), (-0.2, 0, 9.0), (0.75, 0, 9.9), (1.3, 0, 10.6)], 17)
    S = serpent(d, P, prof((0, 0.42, 0.5), (0.12, 0.8, 0.95), (0.3, 1.45, 1.6), (0.5, 1.5, 1.6), (0.68, 1.3, 1.4), (0.85, 1.05, 1.1), (1, 0.92, 0.96)),
                body=(0.36, 0.7), tails=4, necks=2, up=(-1, 0, 0.25), ring=None, fin=None)
    n = len(S)
    fl = {1: "g", 2: "b", 3: "g", 4: "g", 5: "b", 6: "g", 7: "g", 8: "b", 9: "g", 10: "bd", 11: "g"}
    for i, q in enumerate(S):
        if i < 10:
            d.remove(lambda p: p.name == f"su{i}")
        body = next(p for p in d.parts if p.name == f"sb{i}")
        body.role = fl.get(i, "b" if i < 2 else "bd")
        if q["w"] > 1.0:                                         # runde Flanken
            d.add(f"rb{i}", "box", (q["L"] + 0.22, q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), body.role, q["j"])
        if i > 3:                                                # Schuppen: unten weiss-rot, nach oben Gold
            r = ("b" if body.role == "g" else "g") if i < 8 else ("bd" if body.role != "bd" else "g")
            for sd, s in SIDES:
                gem(d, f"sc{i}{sd}", q["at"](0, s * (q["w"] * 0.58 + 0.02), 0.02), q["x"], q["y"], min(q["h"] * 0.72, 0.95), 0.1, r, q["j"])
        if 3 < i < n - 1 and i % 2 == 0:                         # Rückenflosse, oben Goldzacken
            blade(d, f"zn{i}", q["at"](0.25, 0, q["h"] * 0.42), q["at"](-0.5, 0, q["h"] * 0.5 + (0.95 if i < 11 else 0.7)), 1.0, q["y"], 0.14, "g" if i > 9 else "gl", q["j"])
    # Drachenkopf in Gold
    k = dhead(d, vadd(P[-1], (0.1, 0, -0.32)), pitch(-2), 1.75, parent=S[-1]["j"], jaw_open=20, skull=(0.95, 0.96, 0.7), snout=(1.0, 0.68, 0.38), bridge=0.6, taper=0.88, nose="bump",
              brow=14, eye=1.3, upper=3, lower=1, tooth=0.15, fang=1.5, cheek=False, main="bd", top="g", lip="g", under="b", jaw=(0.95, 0.22))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, 0.96, 1.25, 0.42)
    for sd, s in SIDES:
        a = k.p((-0.1, s * 0.26, 0.68))                          # junges Geweih mit zwei Enden
        m = vadd(a, vmul(norm((-0.55, 0.38 * s, 1)), 0.85))
        d.beam(f"ge{sd}0", a, m, 0.3, 0.3, "b", "Head", extend=0.12)
        d.beam(f"ge{sd}1", m, vadd(m, vmul(norm((-0.75, 0.25 * s, 0.75)), 0.95)), 0.23, 0.23, "b", "Head", extend=0.1)
        d.beam(f"ge{sd}2", m, vadd(m, vmul(norm((0.55, 0.3 * s, 0.9)), 0.72)), 0.21, 0.21, "b", "Head", extend=0.1)
        a = k.p((k.a["xe"] - 0.18, s * 0.32, 0.2))               # Barteln
        whisker(d, f"ba{sd}", smooth([a, vadd(a, (0.55, 0.7 * s, 0.1)), vadd(a, (0.35, 1.35 * s, -0.8)), vadd(a, (-0.25, 1.6 * s, -1.7))], 4), 0.17, "g", tip_role="b")
        k.blade(f"oh{sd}", (-0.12, s * 0.46, 0.4), (-0.85, s * 1.0, 0.55), 0.5, (0.35, 0, 1), 0.12, "gl")
    mane(d, "ma", k.p((-0.28, 0, 0.32)), k.dir((1, 0, 0)), (0, 0, 1), 0.66, 1.35, 9, 0.75, ("g", "gd"), "Head", back=1.0, arc=(-30, 210))
    # Schleierflossen als Flügel: weiche Bahnen, die nach hinten unten wehen
    q = S[12]
    Sh = vadd(q["c"], (0.15, 0.55, 0.2))
    W = vadd(Sh, (-0.25, 1.5, 1.0))
    T = [vadd(W, p) for p in ((-0.4, 2.7, 2.3), (-1.5, 3.7, 0.9), (-2.4, 3.7, -1.0), (-2.7, 2.5, -2.7), (-2.2, 0.9, -3.5))]
    Ro = vadd(q["c"], (-0.4, 0.5, -1.5))
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        S_, W_, R_ = (mirror(p, s) for p in (Sh, W, Ro))
        t = [mirror(p, s) for p in T]
        d.joint(jw, q["j"], S_), d.joint(jt, jw, W_)
        d.beam(f"wa{sd}", S_, W_, 0.42, 0.42, "bd", jw, extend=0.2)
        d.box(f"wk{sd}", (0.46,) * 3, W_, "bd", jt, rot=rot(roll(45), pitch(35)))
        for i, p in enumerate(t):
            d.beam(f"wf{sd}{i}", W_, vlerp(W_, p, 0.96), 0.15, 0.17, "bd" if i == 0 else "g", jt)
        for i in range(4):
            m = vlerp(vlerp(t[i], t[i + 1], 0.5), W_, -0.1)      # Rand nach aussen gewölbt
            r = "gl" if i % 2 == 0 else "b"
            tri(d, f"wm{sd}{i}", W_, t[i], m, 0.08, r, jt, mat="Glass"), tri(d, f"wn{sd}{i}", W_, m, t[i + 1], 0.08, r, jt, mat="Glass")
        tri(d, f"wo{sd}", W_, t[4], R_, 0.08, "gl", jw, mat="Glass"), tri(d, f"wq{sd}", W_, R_, S_, 0.08, "gl", jw, mat="Glass")
    # zwei Klauenarme (oben schon Drache), Bauchflossen (unten noch Koi)
    q = S[13]
    for sd, s in SIDES:
        A = q["at"](0.1, s * q["w"] * 0.45, -0.35)
        B, C = vadd(A, (0.75, 0.5 * s, -0.7)), vadd(A, (1.65, 0.35 * s, -0.25))
        d.joint(f"FlipperFront{sd}", q["j"], A)
        d.beam(f"aa{sd}", A, B, 0.5, 0.55, "bd", f"FlipperFront{sd}", extend=0.2)
        d.beam(f"ab{sd}", B, C, 0.38, 0.4, "bd", f"FlipperFront{sd}", extend=0.2)
        for i in (-1, 0, 1):
            d.spike(f"ac{sd}{i + 1}", 0.2, 0.55, vadd(C, (0.05, 0.16 * i, 0)), (1, 0.4 * i, -0.35), "w", f"FlipperFront{sd}")
        p = S[6]
        a = p["at"](0, s * p["w"] * 0.5, -0.3)
        d.joint(f"Fin{sd}", p["j"], a)
        blade(d, f"bf{sd}", a, vadd(a, (0.35, 1.7 * s, -1.0)), 1.1, (0.6, 0.3 * s, 0.7), 0.1, "gl", f"Fin{sd}", mat="Glass")
    # breite Schleierflosse am Schwanz
    e = P[0]
    F = [vadd(e, p) for p in ((-0.9, 0, 2.7), (-2.0, 0, 2.2), (-2.7, 0, 1.0), (-2.75, 0, -0.35), (-2.0, 0, -1.4))]
    for i in range(4):
        m = vlerp(vlerp(F[i], F[i + 1], 0.5), e, 0.24)
        r = "g" if i in (0, 3) else "gl"
        tri(d, f"sf{i}", e, F[i], m, 0.12, r, "Tail4", mat="Glass"), tri(d, f"sg{i}", e, m, F[i + 1], 0.12, r, "Tail4", mat="Glass")
    for i in (0, 2, 4):
        d.beam(f"sr{i}", vlerp(e, F[i], -0.06), F[i], 0.2, 0.2, "gd", "Tail4")
    # Wasser: runder Spritzkranz, aus dem er aufsteigt
    c = (-0.35, 0, 0.62)
    d.joint("Water", "Root", c)
    for i in range(4):
        d.box(f"wx{i}", (3.4, 3.4 * math.tan(math.pi / 8), 0.3 + 0.02 * i), c, "gdd", "Water", rot=yaw(45 * i))
    for i in range(6):
        a = math.radians(60 * i + 30)
        o = (math.cos(a), math.sin(a), 0)
        b = vadd(c, vmul(o, 1.35))
        blade(d, f"wy{i}", b, vadd(b, vadd(vmul(o, 0.75), (0, 0, 1.35 if i % 2 else 1.0))), 0.95, o, 0.2, "b" if i % 2 else "gdd", "Water")
    return finish(d, first=("sc", "zn", "hut", "hlt", "ac", "wf", "su"), never=("wm", "wn", "wo", "wq", "sb", "sf", "sg", "ge", "wx", "wy", "ma", "aa", "ab", "wa", "sr", "ba"))

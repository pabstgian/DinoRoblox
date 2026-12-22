"""Astrelope – Hybrid Constellar + Skystrider (Kristall + Eis), Legendary, Grösse 7. Antilopen-Drache auf Lichtstelzen.

Erkennungsmerkmal: extrem lange dünne Leuchtbeine (Sternbild-Linien von Constellar), jeder Huf ist ein Stern. Kleiner Leib, steiler
Hals, zwei sehr lange gerade Spiralhörner mit Sternspitzen, schmale steile Schleierflügel. Verlauf Rosa (vorne) zu Mitternachtsblau.
Gelenke: Neck, Neck2, Wing/WingTip, Leg*/Front*, Tail1..2.
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.56, 0.78),             # g   Rosa
    light=(0.50, 0.96, 1.0),       # gl  Lichtcyan
    dark=(0.62, 0.34, 0.86),       # gd  Violett (Mitte des Verlaufs)
    darker=(0.17, 0.17, 0.50),     # gdd Mitternachtsblau
    belly=(1.0, 0.90, 0.96),       # b   Perlrosa
    belly_dark=(0.34, 0.36, 0.86), # bd  Dämmerblau
    mouth=(0.95, 0.34, 0.52),
    eye=(1.0, 0.94, 0.50),         # am  Sternlicht
)


def prof(*st):
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def eyes(d, k, W, e=1.2, z=0.36, ring="gdd"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.075 * e, s * (y + 0.065 - 0.045 * e), z), "k")


def stern(d, name, c, nrm, r, th, j, role="am", up=(0, 0, 1), n=5):
    """Fünfzackiger Stern um c, Normale nrm, eine Zacke zeigt nach up."""
    nrm = norm(nrm)
    v = norm(vsub(up, vmul(nrm, dot(up, nrm))))
    u = cross(v, nrm)
    for i in range(n):
        a = math.radians(90 + 360 * i / n)
        o = vadd(vmul(u, math.cos(a)), vmul(v, math.sin(a)))
        blade(d, f"{name}{i}", c, vadd(c, vmul(o, r)), r * 0.66, nrm, th, role, j)


def build():
    d = Dino("Astrelope", PAL, "Ceratopsian", 0.76)
    P = smooth([(-2.7, 0, 6.75), (-2.0, 0, 6.55), (-1.2, 0, 6.4), (-0.1, 0, 6.35), (0.95, 0, 6.6), (1.55, 0, 7.4), (1.6, 0, 8.6), (1.65, 0, 9.7), (2.15, 0, 10.5)], 12)
    S = serpent(d, P, prof((0, 0.34, 0.34), (0.14, 0.8, 0.85), (0.24, 1.2, 1.25), (0.36, 0.84, 0.92), (0.5, 1.25, 1.5), (0.62, 0.78, 0.86), (1, 0.52, 0.56)),
                body=(0.14, 0.52), tails=2, necks=2, ring=None, fin=None)
    fb = ("gdd", "gdd", "gdd", "bd", "bd", "gd", "gd", "g", "g", "g", "g", "g")
    for i, q in enumerate(S):                                    # Farbverlauf Mitternacht -> Rosa
        next(p for p in d.parts if p.name == f"sb{i}").role = fb[i]
        if i in (5, 6, 7, 8, 9, 10):
            blade(d, f"zn{i}", q["at"](0.1, 0, q["h"] * 0.4), q["at"](-0.3, 0, q["h"] * 0.5 + 0.42), 0.5, q["y"], 0.12, "gdd", q["j"])
    k = dhead(d, vadd(P[-1], (0.05, 0, -0.2)), pitch(-8), 1.6, parent=S[-1]["j"], jaw_open=12, skull=(0.88, 0.74, 0.58), snout=(1.1, 0.44, 0.29), bridge=0.7, taper=0.72,
              nose="bump", brow=10, eye=1.35, upper=2, lower=0, fang=1.1, cheek=False, top="gdd", lip="gd", under="b", jaw=(0.94, 0.16))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "su0", "su1", "su2"))
    eyes(d, k, 0.74, 1.3, 0.34)
    stern(d, "ss", k.p((0.42, 0, 0.66)), k.dir((0.55, 0, 1)), 0.34, 0.14, "Head", up=k.dir((1, 0, 0)))
    for sd, s in SIDES:
        k.blade(f"oh{sd}", (-0.15, s * 0.34, 0.36), (-0.95, s * 0.92, 0.3), 0.42, (0.35, 0, 1), 0.1, "g")
        # Spiralhorn: lang und gerade, abwechselnd gedreht, Sternspitze
        a, v = k.p((-0.05, s * 0.2, 0.52)), norm(k.dir((-0.52, s * 0.2, 1)))
        L, n = 4.0, 6
        R0 = rot_x_to_dir(v, (1, 0, 0))
        for i in range(n):
            w = 0.44 - 0.045 * i
            d.add(f"hr{sd}{i}", "box", (L / n + 0.03, w, w), vadd(a, vmul(v, L * (i + 0.5) / n)), mmul(R0, roll(30 * i * s)), "gdd" if i % 2 == 0 else "gl", "Head")
        stern(d, f"hx{sd}", vadd(a, vmul(v, L + 0.3)), (0.7, 0.7 * s, 0.15), 0.62, 0.18, "Head", up=v)
    # Leuchtbeine: kurzer Schenkel, dann dünne Lichtstäbe mit Gelenkperle, Stern als Huf
    HL, FL = ("LegUpper", "LegLower", "Foot"), ("FrontUpper", "FrontLower", "FrontFoot")
    for sd, s, nm, pre, H, K, A, F, r in (
            ("L", 1, FL, "v", (0.95, 0.36, 6.3), (1.45, 0.5, 4.6), (1.75, 0.6, 2.4), (2.1, 0.66, 0.6), "gd"),
            ("R", -1, FL, "v", (0.95, 0.36, 6.3), (0.95, 0.5, 4.45), (0.85, 0.6, 2.3), (0.7, 0.66, 0.6), "gd"),
            ("L", 1, HL, "l", (-1.35, 0.36, 6.3), (-0.75, 0.52, 4.75), (-1.75, 0.6, 2.9), (-1.35, 0.66, 0.6), "gdd"),
            ("R", -1, HL, "l", (-1.35, 0.36, 6.3), (-1.15, 0.52, 4.65), (-2.5, 0.6, 3.0), (-2.6, 0.66, 0.6), "gdd")):
        H, K, A, F = (mirror(p, s) for p in (H, K, A, F))
        ju, jl, jf = (f"{n}{sd}" for n in nm)
        d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
        up = (1, 0, 0)
        d.beam(f"{pre}t{sd}", vadd(H, (0, 0, 0.2)), vlerp(H, K, 0.6), 0.7, 1.0 if pre == "v" else 1.25, r, ju, up=up)
        d.beam(f"{pre}u{sd}", vlerp(H, K, 0.45), K, 0.46, 0.6, r, ju, up=up, extend=0.1)
        d.box(f"{pre}k{sd}", (0.4,) * 3, K, "am", jl, rot=rot(roll(45), pitch(35)))
        d.beam(f"{pre}s{sd}", K, A, 0.26, 0.26, "gl", jl, up=up, extend=0.08)
        d.box(f"{pre}a{sd}", (0.34,) * 3, A, "am", jl, rot=rot(roll(45), pitch(35)))
        d.beam(f"{pre}f{sd}", A, F, 0.23, 0.23, "gl", jl, up=up, extend=0.08)
        stern(d, f"{pre}h{sd}", F, (0.72, 0.69 * s, 0), 0.74, 0.26, jf)
    # Schleierflügel: schmal, steil, vier Leuchtrippen, Verlauf Rosa -> Mitternachtsblau
    Sh, W = (0.7, 0.5, 7.0), (-0.2, 1.5, 8.2)
    T = [(-0.6, 3.2, 13.4), (-1.9, 4.0, 12.2), (-3.0, 4.2, 10.5), (-3.3, 3.5, 8.5)]
    Ro = (-0.85, 0.38, 6.75)
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        S_, W_, R_ = (mirror(p, s) for p in (Sh, W, Ro))
        t = [mirror(p, s) for p in T]
        d.joint(jw, "Body", S_), d.joint(jt, jw, W_)
        d.beam(f"wa{sd}", S_, W_, 0.32, 0.32, "gd", jw, extend=0.2)
        for i, p in enumerate(t):
            d.beam(f"wf{sd}{i}", W_, p, 0.16, 0.18, "gl", jt)
            d.box(f"wp{sd}{i}", (0.3,) * 3, p, "am", jt, rot=rot(roll(45), pitch(35)))
        for i, r in enumerate(("g", "gd", "bd")):
            m = vlerp(vlerp(t[i], t[i + 1], 0.5), W_, 0.12)
            tri(d, f"wm{sd}{i}", W_, t[i], m, 0.07, r, jt), tri(d, f"wn{sd}{i}", W_, m, t[i + 1], 0.07, r, jt)
        tri(d, f"wo{sd}", W_, t[3], R_, 0.07, "gdd", jw), tri(d, f"wq{sd}", W_, R_, S_, 0.07, "gdd", jw)
    # Kometenpinsel
    e, v = P[0], norm(vsub(P[0], P[1]))
    d.box("kk", (0.5,) * 3, e, "am", "Tail2", rot=rot(roll(45), pitch(35)))
    for i, (y, z, L, r) in enumerate(((0, 0.45, 1.6, "gl"), (0.55, 0.1, 1.25, "g"), (-0.55, 0.1, 1.25, "g"), (0, -0.25, 1.15, "gd"))):
        w = norm(vadd(v, (0, y, z)))
        blade(d, f"kp{i}", e, vadd(e, vmul(w, L)), 0.42, (0, 1, 0) if y == 0 else (0, 0, 1), 0.14, r, "Tail2")
    return finish(d, neon=("am", "gl"), first=("ss", "zn", "wp", "kp", "su", "hoh", "hut", "hno", "hau", "hbw", "hx"),
                  never=("wm", "wn", "wo", "wq", "wf", "wa", "hr", "sb", "vh", "lh", "vs", "ls", "vf", "lf", "vt", "vu", "vk", "va", "lt", "lu", "lk", "la", "hsk", "hjw", "hsn", "hav", "haw", "kk"))

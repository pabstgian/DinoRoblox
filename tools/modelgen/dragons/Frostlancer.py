"""Frostlancer – Hybrid Vulknight + Frostmite, Legendary. Schlachtross-Drache im Trab, der Hals stolz gewölbt.

Erkennungsmerkmal: Turnier-Rüstung mit königsblauer Decke (gezackter Saum) und eine lange Lanze auf der Stirn. Flügel aus
silbernen Rüstungsplatten mit blauer Haut (Frostmite), Federbusch (Vulknight), am Schwanz ein Morgenstern an einer Kette.
Gelenke: Neck..Neck3, Wing/WingTip, Leg*/Front*, Tail1..2, Chain, MorningStar, Plume.
"""
from dragons._bausteine import *

PAL = palette(
    (0.88, 0.91, 0.98),            # g   Silberweiss
    light=(1.0, 1.0, 1.0),         # gl  poliert
    dark=(0.14, 0.32, 0.90),       # gd  Königsblau
    darker=(0.07, 0.13, 0.42),     # gdd Nachtblau
    belly=(0.42, 0.70, 1.0),       # b   Eisblau
    belly_dark=(0.56, 0.62, 0.76), # bd  Stahl
    mouth=(0.93, 0.40, 0.48),
    eye=(0.45, 0.95, 1.0),         # am  Eislicht
)


def leib(d, Q, n, hip, chest, bevel=1.0, frole="g", **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), frole, q["j"])
    return S


def eyes(d, k, W, e=1.2, z=0.36, pw=0.11):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.2 * e), (x + 0.065 - 0.1 * e, s * (y + 0.07 - 0.045 * e), z), "k")


def bein(d, sd, s, H, K, A, F, w, names, pre, fd, main="g", dark="gd", nail="w", shin=None, fs=1.0, claws=2, thigh=1.6):
    """Laufbein: Hüfte, Knie, Ferse, Ballen; fd = Richtung der Zehen, fs = Grösse der Pfote."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    up, fd = (0, 0.05, 1), norm(fd)
    m = vlerp(H, K, 0.6)
    d.beam(f"{pre}th{sd}", vadd(H, vmul(norm(vsub(H, K)), w * 0.35)), m, w * 0.95, w * thigh, main, ju, up=up, extend=w * 0.1)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.4), K, w * 0.76, w * 1.0, main, ju, up=up, extend=w * 0.3)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.58, w * 0.66, shin or main, jl, up=up, extend=w * 0.3)
    d.beam(f"{pre}fe{sd}", A, F, w * 0.5, w * 0.5, dark, jf, up=up, extend=w * 0.26)
    b = vadd(F, vmul(fd, w * 0.6 * fs))
    d.beam(f"{pre}fo{sd}", vadd(F, vmul(fd, -w * 0.18)), b, w * 0.8 * fs, w * 0.36 * fs, dark, jf, up=up)
    for t in range(claws):
        q = -1 + 2 * t / (claws - 1)
        d.spike(f"{pre}cl{sd}{t}", w * 0.26 * fs, w * 0.6 * fs, vadd(b, (0, q * w * 0.27 * fs, -0.02)), vadd(fd, (0, q * 0.16, -0.12)), nail, jf)


def build():
    d = Dino("Frostlancer", PAL, "Ceratopsian", 0.6)
    Q = [(-5.9, 0, 5.3, 0.42, 0.42), (-5.0, 0, 5.2, 0.62, 0.62), (-3.8, 0, 4.4, 0.95, 0.95), (-2.4, 0, 4.0, 1.6, 1.75), (-0.7, 0, 3.95, 1.4, 1.45),
         (1.2, 0, 4.25, 1.75, 2.05), (2.35, 0, 5.4, 1.25, 1.5), (2.75, 0, 6.7, 1.0, 1.2), (3.35, 0, 7.8, 0.88, 1.0), (4.35, 0, 8.05, 0.8, 0.86)]
    S = leib(d, Q, 13, 3, 6, tails=2, necks=3, ring=None, fin=None, belly="gd")
    for i, q in enumerate(S):                                     # Rüstungsschienen: Hals und Schwanz im Wechsel blau
        if q["j"] != "Body" and i % 2:
            next(p for p in d.parts if p.name == f"sb{i}").role = "bd" if q["j"][:4] == "Neck" else "gd"
        if q["j"][:4] == "Neck":                                  # Kammplatten
            blade(d, f"km{i}", q["at"](0.1, 0, q["h"] * 0.42), q["at"](-0.55, 0, q["h"] * 0.5 + 0.65), 0.75, q["y"], 0.2, "gd" if i % 2 == 0 else "gl", q["j"])
    k = dhead(d, (4.55, 0, 7.65), pitch(-20), 1.45, parent=S[-1]["j"], jaw_open=13, skull=(0.95, 0.84, 0.64), snout=(1.05, 0.54, 0.36), bridge=0.7,
              taper=0.76, nose="bump", brow=20, eye=1.15, upper=2, lower=1, fang=1.3, top="bd", lip="gd", under="gd", cheek=False)
    d.remove(lambda q: q.name in ("hroof", "hsktop", "hju", "hbrt", "su0", "su1", "hnosL", "hnosR"))
    eyes(d, k, 0.84, 1.2, 0.36)
    # Stirnlanze: zeigt nach vorne, blau-weisse Spirale
    a, v = k.p((0.42, 0, 0.6)), norm((1, 0, 0.16))
    p = lambda t: vadd(a, vmul(v, t))  # noqa: E731
    d.beam("hq0", p(-0.35), p(0.3), 0.62, 0.62, "gd", "Head")
    d.beam("hq1", p(0.25), p(0.48), 1.05, 1.05, "bd", "Head")
    for i, (x, y, w) in enumerate(((0.4, 1.7, 0.52), (1.7, 2.95, 0.43), (2.95, 4.1, 0.34))):
        d.beam(f"hl{i}", p(x), p(y), w, w, "gl" if i % 2 == 0 else "gd", "Head", extend=0.03)
    d.add("hle", "pyramid", (0.32, 0.32, 1.5), p(4.8), rot_to_dir(v), "am", "Head")
    for sd, s in SIDES:                                          # Rossstirn-Klappen, Ohrhörner
        k.blade(f"wk{sd}", (-0.2, s * 0.46, 0.32), (0.4, s * 0.48, -0.22), 0.46, (0, 1, 0), 0.12, "gd")
        k.horn(f"ho{sd}", (-0.24, s * 0.32, 0.56), (-0.85, s * 0.42, 0.5), 1.1, 0.24, 2, -14, (0, 1, 0), "bd", "gl")
    d.joint("Plume", "Head", k.p((-0.2, 0, 0.66)))
    for i, (x, g, L) in enumerate(((0.0, 100, 1.15), (-0.16, 126, 1.45), (-0.3, 152, 1.5))):
        q = (math.cos(math.radians(g + 14)), 0, math.sin(math.radians(g + 14)))
        blade(d, f"fb{i}", k.p((x, 0, 0.6)), vadd(k.p((x, 0, 0.6)), vmul(q, L * 1.45)), 0.75, (0, 1, 0), 0.26 + 0.03 * (i % 2), "gd" if i != 1 else "b", "Plume")
    # Flügel: Plattenarm, Plattenfinger, blaue Haut
    Sh, E, W = (0.95, 0.85, 5.1), (0.35, 2.0, 6.5), (0.75, 3.1, 7.9)
    T = [(-0.35, 5.2, 11.3), (-2.4, 5.7, 9.6), (-3.5, 5.0, 7.5), (-3.3, 3.6, 5.6)]
    bat_wing(d, Sh, E, W, T, (-1.1, 0.7, 4.75), bone=0.24, th=0.08, sag=0.2, inner_sag=0.2, membrane="gd", membrane2="b", bone_role="bd",
             finger_role="bd", claw="gl", pre="w")
    d.remove(lambda q: q.name[:3] in ("wfi", "wcl"))             # Finger stecken unter den Platten
    nr = norm(cross(vsub(T[1], W), vsub(T[2], W)))
    nr = nr if nr[0] > 0 else vmul(nr, -1)
    for sd, s in SIDES:
        M = lambda q: mirror(q, s)  # noqa: E731,B023
        n = M(nr)
        for i, t in enumerate(T):                                 # je Finger: breite Platte + Klinge
            o = vmul(nr, 0.1 + 0.03 * i)
            a, b = vadd(W, o), vadd(t, o)
            m = vlerp(a, b, 0.5)
            plate(d, f"wp{sd}{i}", M(vlerp(a, b, 0.05)), M(m), 0.72, 0.16, n, "g", f"WingTip{sd}")
            blade(d, f"wq{sd}{i}", M(m), M(vlerp(a, b, 1.08)), 0.7, n, 0.13, "gl", f"WingTip{sd}")
        for i, (a, b, q) in enumerate(((Sh, E, 0.95), (E, W, 0.8))):   # Armschienen
            o = vmul(nr, 0.2)
            plate(d, f"wr{sd}{i}", M(vadd(vlerp(a, b, 0.1), o)), M(vadd(vlerp(a, b, 0.95), o)), q, 0.2, n, "g" if i else "gl", f"Wing{sd}")
        gem(d, f"wg{sd}", M(vadd(W, vmul(nr, 0.3))), M((0, 0, 1)), n, 0.75, 0.24, "am", f"WingTip{sd}")
    # Turnierdecke: Bahnen vom Rücken bis übers Knie, gezackter Saum
    for sd, s in SIDES:
        for i, (x, yt, zt, yb, zb) in enumerate(((-2.85, 1.08, 4.85, 1.58, 2.75), (-1.45, 1.08, 4.75, 1.56, 2.6), (-0.05, 1.02, 4.68, 1.42, 2.8))):
            a, b = (x, yt * s, zt), (x - 0.1, yb * s, zb)
            n = norm(cross((1, 0, 0), vsub(b, a)))
            n = n if n[1] * s > 0 else vmul(n, -1)
            o = vmul(n, 0.02 * i)
            a, b = vadd(a, o), vadd(b, o)
            plate(d, f"tu{sd}{i}", a, b, 1.44, 0.14, n, "gd")
            blade(d, f"tv{sd}{i}", b, vadd(b, vmul(norm(vsub(b, a)), 0.85)), 1.44, n, 0.14, "gl")
            if i < 2:
                gem(d, f"tw{sd}{i}", vadd(vlerp(a, b, 0.52), vmul(n, 0.1)), vsub(b, a), n, 0.95, 0.12, "b" if i == 1 else "gl")
        d.box(f"sp{sd}", (1.3, 0.36, 1.15), (1.35, 1.0 * s, 4.75), "gl", rot=mmul(roll(-20 * s), pitch(-22)))       # Schulterplatte
        gem(d, f"sr{sd}", (1.35, 1.24 * s, 4.75), (0, 0, 1), (0, s, 0.25), 0.66, 0.14, "gd")
    d.box("tr0", (3.8, 2.14, 0.2), (-1.5, 0, 4.88), "gd", rot=pitch(4))       # Decke über dem Rücken
    # Beine: Trab (linkes Vorder- und rechtes Hinterbein gehoben)
    HL, FL = ("LegUpper", "LegLower", "Foot"), ("FrontUpper", "FrontLower", "FrontFoot")
    kw = dict(dark="bd", nail="gd", shin="gd", fs=1.15)
    bein(d, "L", 1, (-2.4, 0.7, 3.6), (-2.6, 0.85, 2.2), (-3.65, 0.85, 1.45), (-3.6, 0.85, 0.2), 0.95, HL, "l", (1, 0, 0), **kw)
    bein(d, "R", -1, (-2.4, 0.7, 3.6), (-1.35, 0.85, 2.45), (-2.3, 0.85, 1.6), (-1.95, 0.85, 0.95), 0.95, HL, "l", (0.9, 0, -0.45), **kw)
    bein(d, "R", -1, (1.2, 0.72, 3.8), (0.95, 0.86, 2.2), (1.15, 0.86, 0.95), (1.3, 0.86, 0.2), 0.85, FL, "v", (1, 0, 0), **kw)
    bein(d, "L", 1, (1.2, 0.72, 3.8), (2.75, 0.9, 3.2), (2.65, 0.9, 1.95), (2.35, 0.9, 1.3), 0.85, FL, "v", (0.35, 0, -0.9), **kw)
    # Brustplatte
    q = next(q for q in S if q["j"] == "Neck")
    g = q["at"](-0.1, 0, -q["h"] * 0.62)
    gem(d, "ks", g, q["x"], vmul(q["z"], -1), 1.35, 0.26, "gl", "Neck")
    gem(d, "kt", vadd(g, vmul(q["z"], -0.1)), q["x"], vmul(q["z"], -1), 0.8, 0.26, "am", "Neck")
    # Kette und Morgenstern
    e = Q[0][:3]
    C = [e, (-6.5, 0, 4.9), (-6.85, 0, 4.2), (-7.0, 0, 3.3)]
    d.joint("Chain", S[0]["j"], e)
    d.box("ck", (0.6,) * 3, e, "bd", "Chain", rot=pitch(30))
    for i in range(3):
        a, b = C[i], C[i + 1]
        x = norm(vsub(b, a))
        y = (0, 1, 0)
        r = cols(x, y, cross(x, y))
        d.add(f"cl{i}", "box", (vlen(vsub(b, a)) * 1.12, 0.36 if i % 2 else 0.14, 0.14 if i % 2 else 0.36), vlerp(a, b, 0.5), r, "bd", "Chain")
    m = (-7.05, 0, 2.75)
    d.joint("MorningStar", "Chain", C[-1])
    ball(d, "ms", m, 0.78, "gd", "MorningStar", simple=True)
    for i, v in enumerate(((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, -1))):
        v = norm(v)
        blade(d, f"mt{i}", vadd(m, vmul(v, 0.5)), vadd(m, vmul(v, 1.3)), 0.5, (0, 1, 0) if abs(v[1]) < 0.5 else (1, 0, 0), 0.34, "gl", "MorningStar")
    return finish(d, never=("hsk", "hsn", "hbr", "hjw", "wp", "wq", "wm", "wr", "tu", "tv", "tr", "sp", "hl", "hq", "sb", "ks", "kt", "hau", "cl", "ms", "mt", "lth", "ltk", "lsh", "lfe", "vth", "vtk", "vsh", "vfe"))

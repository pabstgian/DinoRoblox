"""Harlequor – Hybrid Opalgor + Basaltor, Legendary. Schildkröten-Drache mit hohem Kuppelpanzer und weit vorgestrecktem Hals.

Erkennungsmerkmal: Kuppel aus schwarzen Basaltplatten, auf jeder leuchtet eine Opalraute in einer anderen Farbe. Zwei breite, tiefe
Flügel klappen unter dem Panzer hervor, bunt wie Kirchenfenster; Säbelbeine, Knubbelhörner, Morgenstern aus Opal.
Gelenke: Neck, Neck2, Shell, Wing/WingTip, Leg*/Front*, Tail1..3.
"""
from dragons._bausteine import *

PAL = palette(
    (0.27, 0.25, 0.36),            # g   Basaltschwarz
    light=(0.25, 0.95, 0.88),      # gl  Opal Türkis
    dark=(0.62, 0.36, 1.0),        # gd  Opal Violett
    darker=(0.13, 0.12, 0.19),     # gdd Fugenschwarz
    belly=(1.0, 0.42, 0.70),       # b   Opal Rosa
    belly_dark=(1.0, 0.78, 0.20),  # bd  Opal Gold
    mouth=(1.0, 0.36, 0.34),
    eye=(0.60, 1.0, 0.35),         # am  Opal Grün
)
BUNT = ("gl", "b", "bd", "gd", "am")


def eyes(d, k, W, e=1.2, z=0.36, pw=0.13):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.075 - 0.045 * e), z), "k")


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


def bein(d, sd, s, H, K, A, F, w, names, pre, fd, main="g", dark="gd", nail="w", nails=2, claw=0.75):
    """Bein aus Punkten: Hüfte, Knie, Ferse, Ballen; fd = Richtung der Zehen."""
    H, K, A, F, fd = (mirror(p, s) for p in (H, K, A, F, fd))
    ju, jl, jf = (f"{n}{sd}" for n in names)
    d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, A)
    up, fd = (0, 0.05, 1), norm(fd)
    m = vlerp(H, K, 0.6)
    d.beam(f"{pre}th{sd}", vadd(H, vmul(norm(vsub(H, K)), w * 0.35)), m, w * 0.95, w * 1.6, main, ju, up=up, extend=w * 0.1)
    d.beam(f"{pre}tk{sd}", vlerp(H, K, 0.4), K, w * 0.76, w * 1.0, main, ju, up=up, extend=w * 0.3)
    d.beam(f"{pre}sh{sd}", K, A, w * 0.56, w * 0.64, main, jl, up=up, extend=w * 0.3)
    d.beam(f"{pre}fe{sd}", A, F, w * 0.5, w * 0.5, dark, jf, up=up, extend=w * 0.26)
    b = vadd(F, vmul(fd, w * 0.6))
    d.beam(f"{pre}fo{sd}", vadd(F, vmul(fd, -w * 0.12)), b, w * 0.9, w * 0.34, dark, jf, up=up)
    for t in range(nails):
        q = -1 + 2 * t / max(1, nails - 1)
        d.spike(f"{pre}cl{sd}{t}", w * 0.3, w * claw, vadd(b, (0, q * w * 0.29, 0)), vadd(fd, (0, q * 0.16, -0.12)), nail, jf)


def build():
    d = Dino("Harlequor", PAL, "Armored", 0.84)
    Q = [(-6.7, 0, 2.3, 0.46, 0.46), (-5.6, 0, 1.75, 0.62, 0.62), (-4.4, 0, 1.95, 0.95, 0.9), (-3.0, 0, 2.55, 1.6, 1.3), (-0.6, 0, 2.6, 2.9, 1.7), (1.7, 0, 2.7, 1.9, 1.5),
         (2.8, 0, 3.0, 1.15, 1.15), (4.0, 0, 3.75, 0.95, 1.0), (5.2, 0, 4.75, 0.86, 0.9)]
    S = leib(d, Q, 12, 3, 5, bevel=2.4, tails=3, necks=2, ring=None, fin="gd", fin_h=0.4, belly="bd")
    d.remove(lambda p: p.name[:3] in ("sf0", "sf3", "sf4", "sf5", "sf6", "sf7") or p.name in ("su0", "su1", "su2", "su4", "su5"))
    for i, q in enumerate(S):                                    # Opalrauten an Hals und Schwanz
        if i in (1, 2, 8):
            for sd, s in SIDES:
                gem(d, f"op{i}{sd}", q["at"](0, s * (q["w"] * 0.5 + 0.02), 0.04), q["x"], q["y"], q["h"] * 0.66, 0.1, BUNT[i % 5], q["j"])
    k = dhead(d, (5.35, 0, 4.6), pitch(2), 1.62, parent=S[-1]["j"], jaw_open=15, skull=(1.0, 0.92, 0.66), snout=(0.95, 0.62, 0.4), bridge=0.62, taper=0.8,
              nose="bump", brow=16, eye=1.15, upper=2, lower=2, fang=1.4, cheek=False, top="gdd", lip="bd", under="bd", jaw=(0.95, 0.22))
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof"))
    eyes(d, k, 0.92, 1.25, 0.36, 0.12)
    for sd, s in SIDES:                                          # dicke Knubbelhörner
        a = k.p((-0.12, s * 0.34, 0.6))
        v = norm(k.dir((-0.55, s * 0.5, 0.9)))
        d.beam(f"kn{sd}0", a, vadd(a, vmul(v, 0.62)), 0.56, 0.56, "g", "Head", extend=0.1)
        d.add(f"kn{sd}1", "box", (0.8, 0.8, 0.62), vadd(a, vmul(v, 0.8)), rot_to_dir(v), "gd", "Head")
        d.add(f"kn{sd}2", "box", (0.66, 0.66, 0.74), vadd(a, vmul(v, 0.8)), mmul(rot_to_dir(v), yaw(45)), "gd", "Head")
        k.blade(f"wb{sd}", (-0.2, s * 0.44, 0.3), (-0.85, s * 0.78, 0.2), 0.44, (0.2, s, 0.3), 0.14, "gl")
    # Kuppelpanzer
    C, R = (-0.65, 0, 2.95), (2.75, 2.35, 2.75)
    d.joint("Shell", "Body", C)
    for i, (sx, sy, z0, h) in enumerate(((0.94, 0.94, 0.0, 0.62), (0.86, 0.86, 0.3, 0.9), (0.68, 0.68, 0.9, 0.98), (0.42, 0.42, 1.6, 0.78))):
        for q in range(2 if i in (1, 2) else 1):
            a, b = (1.0, 0.72) if q == 0 else (0.72, 1.0)
            d.box(f"sf_{i}{q}", (2 * R[0] * sx * a * 0.94, 2 * R[1] * sy * b * 0.94, h), (C[0], 0, C[2] + z0 + h / 2 + 0.01 * q), "gdd", "Shell")
    for r, (ph, n, w, hh) in enumerate(((13, 11, 1.38, 1.3), (39, 9, 1.32, 1.34), (65, 5, 1.32, 1.3), (90, 1, 1.35, 1.35))):
        for i in range(n):
            a = math.radians(360 * (i + 0.5 * (r % 2)) / n)
            p = math.radians(ph)
            u = (math.cos(p) * math.cos(a), math.cos(p) * math.sin(a), math.sin(p))
            c = vadd(C, (u[0] * R[0], u[1] * R[1], u[2] * R[2]))
            nn = norm((u[0] / R[0], u[1] / R[1], u[2] / R[2])) if r < 3 else (0, 0, 1)
            up = norm(vsub((0, 0, 1), vmul(nn, nn[2]))) if r < 3 else (1, 0, 0)
            Rm = cols(cross(up, nn), up, nn)
            d.add(f"pl{r}{i}", "box", (w * (1.0 if r else 1.04), hh, 0.34), vadd(c, vmul(nn, -0.1)), Rm, "g", "Shell")
            gem(d, f"or{r}{i}", vadd(c, vmul(nn, 0.08)), up, nn, 1.08 if r < 3 else 1.2, 0.16, BUNT[(i * 2 + r) % 5 if not (r == 0 and i == 10) else 3], "Shell")
    # Flügel: klappen unter dem Panzerrand hervor, breit und tief
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        M = lambda p: mirror(p, s)  # noqa: E731
        Sh, W = (0.9, 1.7, 2.75), (1.35, 4.0, 3.75)
        T = [(0.5, 7.4, 4.9), (-1.9, 7.3, 3.3), (-3.5, 6.0, 1.9), (-4.0, 4.1, 1.05), (-3.0, 2.1, 1.3)]
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(W))
        d.beam(f"wa{sd}", M(vadd(Sh, (-0.2, -0.5, -0.45))), M(W), 0.46, 0.46, "g", jw, extend=0.2)
        d.box(f"wk{sd}", (0.56,) * 3, M(W), "gdd", jt, rot=rot(roll(45), pitch(35)))
        for i, t in enumerate(T):
            d.beam(f"wf{sd}{i}", M(W), M(t), 0.3 if i == 0 else 0.22, 0.3 if i == 0 else 0.22, "g", jt, extend=0.1)
        for i in range(4):
            mid = vlerp(vlerp(T[i], T[i + 1], 0.5), W, 0.2)
            tri(d, f"wm{sd}{i}", M(W), M(T[i]), M(mid), 0.08, BUNT[i], jt)
            tri(d, f"wn{sd}{i}", M(W), M(mid), M(T[i + 1]), 0.12, BUNT[(i + 1) % 5], jt)
        tri(d, f"wo{sd}", M(Sh), M(W), M(T[4]), 0.08, "gd", jw)
    # Säbelbeine: weit gebogen, Klinge an der Wade
    HL, FL = ("LegUpper", "LegLower", "Foot"), ("FrontUpper", "FrontLower", "FrontFoot")
    for sd, s in SIDES:
        bein(d, sd, s, (-2.1, 1.2, 2.3), (-1.7, 2.05, 1.7), (-2.35, 2.05, 0.75), (-2.05, 2.0, 0.2), 0.95, HL, "l", (1, 0.12, -0.05), dark="gdd", nail="bd", claw=0.7)
        bein(d, sd, s, (1.0, 1.2, 2.2), (1.3, 2.05, 1.6), (1.35, 2.15, 0.7), (1.75, 2.05, 0.2), 0.95, FL, "v", (1, 0.12, -0.05), dark="gdd", nail="bd", claw=0.7)
        for x, nm in ((-2.0, f"LegLower{sd}"), (1.32, f"FrontLower{sd}")):
            blade(d, f"sa{sd}{nm[0]}", (x, 2.3 * s, 1.3), (x - 0.95, 2.5 * s, 2.1), 0.62, (0.1, s, 0.1), 0.14, "gl", nm)
    # Morgenstern aus Opal
    c = vadd(Q[0][:3], (-0.6, 0, 0.35))
    ball(d, "ms", c, 0.68, "gd", "Tail3", simple=True)
    for i, v in enumerate(((-1, 0, 0.3), (0, 1, 0), (0, -1, 0), (-0.2, 0, 1), (-0.3, 0, -1), (-0.75, 0.75, 0.1), (-0.75, -0.75, 0.1))):
        d.spike(f"mt{i}", 0.44, 0.75, vadd(c, vmul(norm(v), 0.52)), v, BUNT[i % 5], "Tail3")
    return finish(d, keep=162, neon_names=("or", "op", "mt", "wm", "wn", "wo"), never=("hau", "hsk", "hsn", "hbw",  "vfe", "lfo", "vfo", "lfe", "ltk", "vtk", "pl", "or", "sf_", "wm", "wn", "wo", "wf", "wa", "sb", "lth", "lsh", "vth", "vsh", "kn", "ms"))

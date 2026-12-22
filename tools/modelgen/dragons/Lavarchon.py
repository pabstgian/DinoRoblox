"""Lavarchon – Hybrid Infernarch + Moltenarch (Feuer), Secret, Grösse 10. Schreitender Lavakaiser aus schwarzem Basalt.

Erkennungsmerkmal: ein Umhang aus fliessender Lava über den ganzen Rücken, Flügel als Lavafälle (glühende Bahnen hängen vom
Basaltarm herab). Krone aus sechs Basalthörnern (Infernarch-Kaiser), drei Lavaschwänze (Moltenarch), die am Boden zusammenfliessen.
Gelenke: Neck..Neck3, Wing/WingTip, Leg*/Front*, Tail1..3, TailL1/TailL2, TailR1/TailR2.
"""
from dragons._bausteine import *

PAL = palette(
    (0.27, 0.25, 0.31),            # g   Basalt
    light=(1.0, 0.52, 0.06),       # gl  Lava orange
    dark=(0.93, 0.20, 0.05),       # gd  Lava rot
    darker=(0.15, 0.13, 0.18),     # gdd schwarzer Basalt
    belly=(0.44, 0.41, 0.49),      # b   heller Basalt
    belly_dark=(0.62, 0.09, 0.06), # bd  erkaltende Lava
    mouth=(1.0, 0.50, 0.12), mouth_dark=(0.62, 0.12, 0.05),
    teeth=(1.0, 0.90, 0.72),       # w
    eye=(1.0, 0.86, 0.22),         # am  weissglühendes Gelb
)


def leib(d, Q, n, hip, chest, bevel=1.0, **kw):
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
    for i, q in enumerate(S):
        if q["w"] > bevel:
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), "g", q["j"])
    return S


def eyes(d, k, W, e=1.2, z=0.36):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), "gdd")
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (0.13 * e, 0.09 * e, 0.19 * e), (x + 0.065 - 0.065 * e, s * (y + 0.075 - 0.045 * e), z), "k")


def ferse(d):
    """Ferse minimal schmaler als der Lauf: kein Flackern."""
    for p in d.parts:
        if p.name[1:3] == "fe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)


def keil(d, name, D, a, b, th, role, j="Body", mat=None):
    """Ein Keil: rechter Winkel bei D, Katheten a und b (Vektoren)."""
    x, z = norm(a), norm(b)
    d.add(name, "wedge", (vlen(a), th, vlen(b)), vadd(D, vmul(vadd(a, b), 0.5)), cols(x, cross(z, x), z), role, j, LOD_CORE, mat)


def build():
    d = Dino("Lavarchon", PAL, "Sauropod", 0.57)
    Q = [(-3.1, 0, 3.7, 1.1, 1.1), (-1.8, 0, 3.9, 1.7, 1.8), (-0.3, 0, 4.0, 1.45, 1.4), (1.4, 0, 4.6, 2.1, 2.35), (2.6, 0, 5.8, 1.35, 1.45), (2.75, 0, 7.2, 1.02, 1.1),
         (2.5, 0, 8.5, 0.9, 0.95), (3.2, 0, 9.5, 0.84, 0.88)]
    S = leib(d, Q, 11, 1, 4, bevel=1.35, tails=1, necks=3, ring=None, fin=None, belly="gl", up=(-0.3, 0, 1))
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.22)), pitch(-3), 1.85, parent=S[-1]["j"], jaw_open=16, skull=(0.95, 0.86, 0.64), snout=(1.05, 0.54, 0.36), bridge=0.65,
              taper=0.76, nose="bump", brow=22, eye=1.15, upper=2, lower=1, tooth=0.14, fang=1.3, cheek=False, top="gdd", lip="gl", under="gd")
    d.remove(lambda p: p.name in ("hbrt", "hroof", "hju", "hsktop", "su0"))
    eyes(d, k, 0.86, 1.2, 0.36)
    for p in d.parts:
        if p.name[:2] == "su" or p.name == "hto":
            p.material = "Neon"
    # Krone: Glutreif und sechs Basalthörner mit glühender Spitze
    k.box("kr", (0.8, 0.98, 0.16), (-0.02, 0, 0.68), "am")
    for i, (x, y, L, a) in enumerate(((0.28, 0.17, 1.15, 88), (0.0, 0.36, 1.6, 112), (-0.3, 0.44, 1.9, 138))):
        for sd, s in SIDES:
            v = (math.cos(math.radians(a)), s * (0.16 + 0.2 * i), math.sin(math.radians(a)))
            k.horn(f"ho{sd}{i}", (x, s * y, 0.66), v, L, 0.3, 2, -12, (0, 1, 0), "gdd", "am", taper=0.62)
    # Lavafälle: Basaltarm im Bogen, daran hängen glühende Bahnen
    A = (1.2, 1.0, 5.6)
    arm = smooth([A, (0.5, 2.3, 7.6), (-0.7, 3.7, 8.8), (-2.2, 5.1, 9.0), (-3.7, 6.3, 8.2)], 28)
    nb = norm((0.7, 0.71, 0.0))
    for sd, s in SIDES:
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", mirror(A, s)), d.joint(jt, jw, mirror(arm[14], s))
        for i, (a, b, w) in enumerate(((0, 7, 0.78), (7, 14, 0.66), (14, 21, 0.56), (21, 28, 0.44))):
            d.beam(f"wa{sd}{i}", mirror(arm[a], s), mirror(arm[b], s), w, w, "g" if i % 2 == 0 else "gdd", jw if i < 2 else jt, extend=0.3)
        d.spike(f"wk{sd}", 0.44, 1.0, mirror(arm[14], s), (0.35, 0.2 * s, 1), "b", jt)
        n = mirror(nb, s)
        for i in range(8):
            t = 3 + 3.45 * i
            c = vlerp(arm[int(t)], arm[min(28, int(t) + 1)], t - int(t))
            j = jw if t < 14 else jt
            L = (2.5, 4.2, 5.1, 5.7, 4.9, 5.3, 4.0, 3.0)[i]
            o = 0.05 * (i % 2)
            q = lambda z: mirror(vadd(vadd(c, (-0.1, 0, -z)), vmul(nb, o)), s)  # noqa: E731,B023
            plate(d, f"wf{sd}{i}", q(0.1), q(L * 0.42), 1.02, 0.18, n, "am", j)
            plate(d, f"wg{sd}{i}", q(L * 0.38), q(L * 0.76), 0.98, 0.24, n, "gl", j, mat="Neon")
            blade(d, f"wh{sd}{i}", q(L * 0.72), q(L), 0.94, n, 0.3, "gd", j)
    # Umhang: Lava fliesst über Rücken und Flanken
    for i, q in enumerate(S):
        if q["j"] not in ("Body", "Tail1", "Neck") or i == 0:
            continue
        w, h = q["w"] * (1.16 if q["w"] > 1.35 else 1), q["h"]
        d.add(f"uo{i}", "box", (q["L"] * 1.1, w * 0.8, 0.26), q["at"](0, 0, h * 0.52), cols(q["x"], q["y"], q["z"]), "am", q["j"])
        for sd, s in SIDES:
            z0, L = h * 0.5, h * (0.62 if i % 2 else 0.95)
            out = w * 0.5 + 0.12
            a, b = q["at"](0, s * w * 0.42, z0), q["at"](0, s * out, z0 - L)
            if q["c"][0] < -0.4:                               # über der Hüfte weit und lang wie ein Umhang
                x, top = q["c"][0], q["c"][2] + z0
                a, b = (x, s * w * 0.36, top + 0.02), (x, s * 1.62, top - 0.45)
                nn = norm(cross(vsub(b, a), (1, 0, 0)))
                plate(d, f"ur{sd}{i}", a, b, q["L"] * 1.08, 0.24 + 0.02 * (i % 2), nn, "am", q["j"])
                a, b = vadd(b, (0, 0, 0.1)), (x, s * 1.78, top - (2.0 if i % 2 else 2.5))
            nn = norm(cross(vsub(b, a), q["x"]))
            plate(d, f"up{sd}{i}", a, b, q["L"] * 1.06, 0.22 + 0.02 * (i % 2), nn, "gl", q["j"], mat="Neon")
            if i % 2 == 0 and q["j"] != "Neck":
                blade(d, f"uq{sd}{i}", b, vadd(b, vmul(norm(vsub(b, a)), 0.75)), q["L"] * 0.98, nn, 0.2, "bd" if i % 4 else "gd", q["j"])
    # Beine: schreitet, Füsse versetzt; Glutrisse an Schulter und Hüfte
    FN = ("FrontUpper", "FrontLower", "FrontFoot")
    for sd, s in SIDES:
        dx = 0.55 * s
        drake_leg(d, sd, s, (-1.8, 0.85, 3.7), (-1.8 - dx * 0.5, 1.1, 2.1), (-1.85 - dx, 1.15, 0.18), 1.15, dark="gdd", nail="gl", claw=0.36, toes=2)
        drake_leg(d, sd, s, (1.4, 1.0, 4.2), (1.45 + dx * 0.6, 1.2, 2.3), (1.55 + dx * 1.7, 1.25, 0.17), 1.08, FN, dark="gdd", nail="gl", claw=0.36, toes=2, pre="v", front=True)
        gem(d, f"sg{sd}", (1.4, 1.36 * s, 3.55), (0, 0, 1), (0, s, 0.1), 0.95, 0.3, "am")
    ferse(d)
    # drei Lavaströme, die am Boden zusammenfliessen
    e = Q[0][:3]
    Z = (-7.9, 0, 0.35)
    for nm, y, z, pre in (("Tail", 0.0, 1.1, "ta"), ("TailL", 1.9, 0.6, "tb"), ("TailR", -1.9, 0.6, "tc")):
        P = smooth([vadd(e, (0.2, y * 0.15, 0)), (-4.3, y * 0.75, 2.9 + z * 0.4), (-5.5, y, 1.5), (-6.6, y * 0.75, 0.55), Z], 6)
        J = [f"{nm}{2 if nm == 'Tail' else 1}", f"{nm}{3 if nm == 'Tail' else 2}"]
        d.joint(J[0], "Tail1", P[0]), d.joint(J[1], J[0], P[3])
        for i in range(6):
            w = (0.86, 0.8, 0.74, 0.7, 0.68, 0.64)[i] * (1.1 if y == 0 else 0.9)
            d.beam(f"{pre}{i}", P[i], P[i + 1], w, w, ("am", "am", "am", "gl", "gl", "gl")[i] if y else ("gl", "gl", "gl", "am", "am", "am")[i], J[i // 3], extend=0.2)
            if i < 4 and y == 0:                               # Basaltkruste obenauf
                m = vlerp(P[i], P[i + 1], 0.5)
                d.beam(f"{pre}k{i}", vlerp(P[i], P[i + 1], 0.2), vlerp(P[i], P[i + 1], 0.8), w * 1.16, w * 0.64, "gdd", J[i // 3], extend=0.0)
                d.parts[-1].pos = vadd(d.parts[-1].pos, (0, 0, w * 0.32))
    for i, (r, h, c) in enumerate(((1.6, 0.22, "gd"), (1.05, 0.34, "am"))):   # Lavasee
        for g in range(3):
            d.box(f"ls{i}{g}", (r * 2, r * 1.15, h + 0.01 * g), vadd((Z[0] - 0.2, 0, 0.03 * i), (0, 0, h / 2)), c, "Tail3", rot=yaw(60 * g + 14 * i))
    return finish(d, neon_names=("ta0", "ta1", "ta2", "ta3", "ta4", "ta5", "tb0", "tb1", "tb2", "tb3", "tb4", "tb5", "tc0", "tc1", "tc2", "tc3", "tc4", "tc5"),
                  first=("lcl", "vcl"), never=("lto", "vto", "lfo", "vfo", "hsk", "hsn", "hbr", "hbw", "hjw", "hau", "wa", "wf", "wg", "wh", "uo", "up", "sb", "ta", "tb", "tc", "lt", "lsh", "lf", "vth", "vtk", "vsh", "vfo", "ls", "hho", "hkr"))

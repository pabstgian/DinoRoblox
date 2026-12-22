"""Gloomreap – Hybrid Grimsoot + Cavernip, Legendary. Hagerer Wyvern mit krummem Rücken, der vornüber hängt.

Erkennungsmerkmal: die Daumen der Fledermausflügel sind zwei riesige Knochensensen mit leuchtender Schneide. Knochengesicht in einer
Kapuze, aus der grosse Lauschohren ragen, Wirbelkamm, am Schwanz pendelt ein Knochenring.
Gelenke: Neck, Neck2, EarL/R, Wing/WingTip, ScytheL/R, Leg*, Tail1..3, Pendulum.
"""
from dragons._bausteine import *

PAL = palette(
    (0.47, 0.30, 0.76),            # g   Nachtviolett
    light=(0.80, 0.50, 1.0),      # gl  helles Violett (Flughaut)
    dark=(0.28, 0.17, 0.50),       # gd  dunkles Violett
    darker=(0.13, 0.08, 0.27),     # gdd Nacht
    belly=(1.0, 0.95, 0.84),       # b   Knochen
    belly_dark=(0.84, 0.79, 0.66), # bd  Knochen Schatten
    mouth=(0.98, 0.52, 0.72),
    eye=(0.36, 1.0, 0.88),         # am  Echolicht
)


def leib(d, Q, n, hip, chest, bevel=1.0, body=None, **kw):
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
            d.add(f"rb{i}", "box", (q["L"] + 0.25 * q["w"], q["w"] * 1.16, q["h"] * 0.58), q["c"], cols(q["x"], q["y"], q["z"]), kw.get("role", "g"), q["j"])
    return S

def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")

def ferse(d):
    """Ferse minimal schmaler: kein Flackern gegen den Lauf."""
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)

def sichel(d, name, P, W, inn, th, j, role="w", edge=None):
    """Sense: P = Aussenkante (n+1 Punkte), W = Breite je innerem Stück (n-2), inn = Richtung nach innen (Funktion von Punkt und
    Tangente). Mitte aus Platten, beide Enden je ein Dreieck. edge = Farbrolle der leuchtenden Schneide innen."""
    n = len(P) - 1
    for i in range(1, n - 1):
        a, b, w = P[i], P[i + 1], W[i - 1]
        o = inn(vlerp(a, b, 0.5), vsub(b, a))
        nrm = norm(cross(vsub(b, a), o))
        a, b = vlerp(a, b, -0.04), vlerp(a, b, 1.04)
        plate(d, f"{name}s{i}", vadd(a, vmul(o, w / 2)), vadd(b, vmul(o, w / 2)), w, th + 0.02 * (i % 2), nrm, role, j)
        if edge:
            a, b = vlerp(a, b, 0.1), vlerp(a, b, 0.9)
            plate(d, f"{name}k{i}", vadd(a, vmul(o, w)), vadd(b, vmul(o, w)), w * 0.24, th * 1.5 + 0.02 * (i % 2), nrm, edge, j)
    for e, (p, q, w) in enumerate(((P[1], P[0], W[0]), (P[n - 1], P[n], W[-1]))):
        o = inn(p, vsub(p, q) if e else vsub(q, p))
        tri(d, f"{name}t{e}", p, vadd(p, vmul(o, w * 0.94)), q, th, role, j)


def build():
    d = Dino("Gloomreap", PAL, "Pterosaur", 0.6)
    Q = [(-6.6, 0, 6.1, 0.34, 0.34), (-5.6, 0, 5.2, 0.44, 0.44), (-4.2, 0, 4.4, 0.62, 0.62), (-2.8, 0, 4.0, 0.88, 0.9), (-1.5, 0, 4.1, 1.2, 1.2), (-0.3, 0, 5.2, 1.0, 1.05), (0.8, 0, 6.35, 1.75, 1.8),
         (2.1, 0, 6.5, 1.1, 1.2), (3.1, 0, 5.9, 0.88, 0.95), (3.6, 0, 5.0, 0.82, 0.88)]
    S = leib(d, Q, 13, 4, 7, bevel=1.35, tails=3, necks=2, ring=None, fin="b", fin_h=0.75, fin_every=1, belly="gd")
    d.remove(lambda p: p.name in ("su0", "su1", "su2", "sf0a", "sf0b", "sf2a", "sf2b", "sf12a", "sf12b", "sf11a", "sf11b"))
    k = dhead(d, (3.7, 0, 4.7), pitch(-14), 1.68, parent=S[-1]["j"], jaw_open=17, skull=(0.9, 0.84, 0.64), snout=(1.02, 0.54, 0.34), bridge=0.72, taper=0.76,
              nose="flat", brow=24, eye=1.2, upper=4, lower=2, tooth=0.15, fang=1.3, cheek=False, main="b", top="bd", lip="gd", under="bd")
    d.remove(lambda p: p.name in ("hroof", "hju", "hsktop"))
    eyes(d, k, 0.84, 1.35, 0.35)
    # Kapuze
    k.box("ki", (0.62, 0.98, 0.9), (-0.42, 0, 0.36), "gdd")
    for sd, s in SIDES:
        k.box(f"kw{sd}", (0.8, 0.17, 1.0), (-0.46, s * 0.58, 0.3), "g", r=roll(-7 * s))
        k.box(f"kx{sd}", (0.78, 0.76, 0.18), (-0.44, s * 0.3, 0.96), "g", r=rot(pitch(6), roll(-30 * s)))
        k.box(f"ky{sd}", (0.24, 0.8, 0.24), (0.0, s * 0.31, 1.0), "gl", r=rot(pitch(6), roll(-30 * s)))
        k.box(f"kv{sd}", (0.24, 0.27, 0.86), (-0.02, s * 0.62, 0.36), "gl", r=roll(-7 * s))
    k.blade("kz", (-0.5, 0, 0.72), (-1.9, 0, 1.0), 1.0, (0, 1, 0), 0.62, "g")
    for sd, s in SIDES:                                          # Lauschohren
        a, b = (-0.3, 0.5 * s, 0.92), (-0.75, 1.5 * s, 2.25)
        nr = (0.9, -0.1 * s, 0.35)
        d.joint(f"Ear{sd}", "Head", k.p(a))
        n0 = len(d.parts)
        k.blade(f"oa{sd}", a, b, 0.95, nr, 0.17, "g")
        k.blade(f"ob{sd}", vadd(vlerp(a, b, 0.06), (0.05, 0, 0.02)), vadd(vlerp(a, b, 0.86), (0.05, 0, 0.02)), 0.6, nr, 0.17, "p")
        for p in d.parts[n0:]:
            p.joint = f"Ear{sd}"
    # Rippen an der Brust
    for sd, s in SIDES:
        for i, (x, z, w) in enumerate(((1.35, 6.3, 0.98), (0.75, 6.05, 1.02), (0.2, 5.5, 0.84))):
            d.beam(f"ri{sd}{i}", (x - 0.25, s * w, z + 0.35), (x + 0.25, s * w * 0.92, z - 0.75), 0.2, 0.2, "b", up=(0, 1, 0))
        drake_leg(d, sd, s, (-1.35, 0.66, 3.85), (-0.85, 0.95, 2.1), (-0.7, 1.05, 0.19), 1.0, dark="gdd", nail="b", claw=0.4, toes=3, foot=1.15)
        d.box(f"lk{sd}", (0.3, 0.6, 0.6), (-0.1, 1.0 * s, 2.15), "b", f"LegLower{sd}", rot=pitch(20))
    ferse(d)
    # Fledermausflügel, der Daumen ist eine Sense
    Sh, E, W = (0.55, 0.85, 6.7), (-0.5, 2.3, 8.0), (0.7, 4.0, 9.4)
    tips = [(-1.6, 7.6, 10.6), (-3.6, 7.6, 7.9), (-4.3, 5.7, 5.7), (-3.9, 3.2, 4.7)]
    bat_wing(d, Sh, E, W, tips, (-1.5, 0.5, 4.7), bone=0.28, th=0.1, sag=0.26, inner_sag=0.2, membrane="gl", membrane2="g", bone_role="gd", finger_role="gdd", claw="b")
    d.remove(lambda p: p.name[:3] == "wcl")
    for sd, s in SIDES:
        j = f"Scythe{sd}"
        c0 = mirror(W, s)
        d.joint(j, f"WingTip{sd}", c0)
        e1 = norm((0.80, 0.60 * s, 0.0))
        P0 = lambda a, r: vadd(c, vadd(vmul(e1, r * math.cos(math.radians(a))), (0, 0, r * math.sin(math.radians(a)))))  # noqa: E731
        c = vadd(c0, vadd(vmul(e1, 1.75), (0, 0, -0.2)))
        P = [P0(168 - 23.5 * i, 2.0 + 0.14 * i) for i in range(9)]
        d.beam(f"sg{sd}", vadd(c0, (0, 0, -0.35)), vadd(c0, (0, 0, 0.8)), 0.46, 0.46, "gdd", j, up=(1, 0, 0))
        sichel(d, f"sc{sd}", P, [0.62, 0.86, 0.98, 1.0, 0.9, 0.7], lambda p, v: norm(vsub(vadd(c, (0, 0, -0.2)), p)), 0.2, j, "b", "am")
    # Pendel mit Knochenring
    e = Q[0][:3]
    d.joint("Pendulum", S[0]["j"], e)
    T = smooth([e, (-7.3, 0, 6.4), (-7.9, 0, 5.9), (-8.0, 0, 5.0)], 3)
    for i in range(3):
        d.beam(f"pe{i}", T[i], T[i + 1], 0.3 - 0.02 * i, 0.3 - 0.02 * i, "g", "Pendulum", up=(0, 1, 0), extend=0.1)
    c = (-8.0, 0, 3.9)
    for i in range(8):
        a, b = (vadd(c, (1.0 * math.cos(math.radians(45 * q + 22.5)), 0, 1.0 * math.sin(math.radians(45 * q + 22.5)))) for q in (i, i + 1))
        d.beam(f"pr{i}", a, b, 0.4, 0.36 + 0.03 * (i % 2), "b" if i % 2 == 0 else "bd", "Pendulum", up=(0, 1, 0), extend=0.1)
    d.box("pk", (0.5, 0.3, 0.5), c, "am", "Pendulum", rot=pitch(45))
    d.beam("pl", (-8.0, 0, 5.0), c, 0.14, 0.14, "gdd", "Pendulum")
    return finish(d, never=("w", "sc", "sg", "pr", "pe", "pl", "sb", "hau", "hsk", "hsn", "hbw", "hk", "hoa", "hob", "lth", "ltk", "lsh", "lfe"), keep=158)

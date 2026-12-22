"""Ibexcrag – Hybrid Ramgoroth + Capriflam (Feuer), Legendary, Grösse 7. Steinbock-Drache balanciert auf einer Basaltsäule.

Erkennungsmerkmal: alle vier schwarzen Füsse stehen eng zusammen auf einer hohen Basaltsäule. Zwei sehr lange gerippte Bogenhörner
schwingen bis zum Rücken, zwei schmale Flügel mit je drei Fingern stehen hoch, am Schwanz ein kleines Feuerbüschel.
Gelenke: Neck, Neck2, Wing/WingTip, Leg*/Front*, Tail1..3, Flame. Die Säule gehört zu Body.
"""
from dragons._bausteine import *

PAL = palette(
    (0.80, 0.36, 0.17),            # g   Rostbraun
    light=(1.0, 0.52, 0.14),       # gl  Glutorange (Flughaut)
    dark=(0.56, 0.21, 0.12),       # gd  dunkler Rost
    darker=(0.17, 0.14, 0.19),     # gdd schwarze Socken
    belly=(1.0, 0.88, 0.66),       # b   Horn hell, Bauch
    belly_dark=(0.45, 0.42, 0.52), # bd  Basalt
    mouth=(0.95, 0.44, 0.36),
    eye=(1.0, 0.82, 0.22),         # am  Lava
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


def hexa(d, name, c, x, nrm, f, th, role, j, mat=None):
    """Sechseck aus drei gedrehten Quadern: f = Schlüsselweite, x = Richtung einer flachen Seite."""
    x = norm(x)
    y = cross(nrm, x)
    for i in range(3):
        a = math.radians(60 * i)
        v = vadd(vmul(x, math.cos(a)), vmul(y, math.sin(a)))
        plate(d, f"{name}{i}", vadd(c, vmul(v, -f / 2)), vadd(c, vmul(v, f / 2)), f / 3 ** 0.5, th, nrm, role, j, mat=mat)


def build():
    d = Dino("Ibexcrag", PAL, "Ceratopsian", 0.76)
    T = 4.3                                                    # Oberkante der Säule
    Q = [(-3.6, 0, T + 4.6, 0.36, 0.36), (-3.7, 0, T + 3.5, 0.46, 0.46), (-2.9, 0, T + 2.75, 0.7, 0.72), (-1.7, 0, T + 2.95, 1.3, 1.35), (-0.5, 0, T + 3.0, 1.1, 1.1),
         (0.8, 0, T + 3.4, 1.55, 1.7), (1.75, 0, T + 4.5, 1.05, 1.15), (1.9, 0, T + 5.6, 0.8, 0.86), (2.3, 0, T + 6.5, 0.72, 0.76)]
    S = leib(d, Q, 13, 3, 6, tails=3, necks=2, ring=None, fin="gdd", fin_h=0.45, fin_every=2, belly="b")
    k = dhead(d, vadd(Q[-1][:3], (0.05, 0, -0.18)), pitch(-8), 1.45, parent=S[-1]["j"], jaw_open=13, skull=(0.95, 0.82, 0.64), snout=(1.05, 0.5, 0.34), bridge=0.75,
              taper=0.72, nose="bump", brow=20, eye=1.15, upper=2, lower=1, fang=1.1, cheek=False, top="gd", lip="b", under="b")
    d.remove(lambda p: p.name in ("hbrt", "hroof", "hju", "su0", "su1", "su2") or p.name[:3] in ("sf0", "sf2", "sf8") or p.name in ("sf10a", "sf10b", "sf12a", "sf12b"))
    eyes(d, k, 0.82, 1.15, 0.36)
    k.blade("ba", (0.75, 0, -0.16), (0.5, 0, -1.25), 0.5, (0, 1, 0), 0.24, "b", jaw=True)      # Ziegenbart
    # Bogenhörner: gerippt, vom Scheitel in weitem Bogen bis zum Rücken
    for sd, s in SIDES:
        P = [k.p(p) for p in ((0.18, s * 0.24, 0.55), (0.12, s * 0.36, 1.35), (-0.35, s * 0.52, 2.05), (-1.1, s * 0.68, 2.4), (-1.95, s * 0.82, 2.25), (-2.65, s * 0.92, 1.65),
                              (-3.05, s * 0.98, 0.8))]
        for i in range(6):
            w = 0.5 - 0.055 * i
            d.beam(f"ho{sd}{i}", P[i], P[i + 1], w * 0.86, w, "b", "Head", extend=0.12)
            m = vlerp(P[i], P[i + 1], 0.55)
            v = vmul(norm(vsub(P[i + 1], P[i])), 0.12)
            d.beam(f"hr{sd}{i}", vsub(m, v), vadd(m, v), w * 1.15, w * 1.32, "gdd" if i % 2 else "gl", "Head")
        d.spike(f"ht{sd}", 0.2, 0.7, P[6], vsub(P[6], P[5]), "am", "Head")
        k.blade(f"oh{sd}", (-0.2, s * 0.4, 0.36), (-0.95, s * 1.0, 0.3), 0.36, (0.3, 0, 1), 0.12, "g")
    # schmale hohe Flügel mit drei Fingern
    bat_wing(d, (0.55, 0.7, T + 3.9), (-0.55, 1.75, T + 5.2), (-0.75, 2.9, T + 6.9), [(-1.5, 4.9, T + 10.2), (-2.9, 4.9, T + 9.1), (-3.8, 4.2, T + 7.5)], (-1.5, 0.55, T + 3.5),
             bone=0.27, th=0.08, sag=0.22, membrane="gl", membrane2="gd", bone_role="gd", finger_role="gdd", claw="b", inner_sag=0.25)
    # Beine: oben breit, Füsse eng zusammen; schwarze Socken
    for sd, s in SIDES:
        drake_leg(d, sd, s, (-1.6, 0.68, T + 2.95), (-1.3, 0.72, T + 1.6), (-0.7, 0.46, T + 0.15), 0.92, dark="gdd", nail="b", claw=0.32, toes=2)
        drake_leg(d, sd, s, (0.85, 0.72, T + 2.9), (0.95, 0.76, T + 1.55), (0.65, 0.44, T + 0.15), 0.84, ("FrontUpper", "FrontLower", "FrontFoot"), dark="gdd", nail="b", claw=0.32,
                  toes=2, pre="v", front=True)
        gem(d, f"sg{sd}", (0.85, 0.86 * s, T + 3.6), (0, 0, 1), (0, s, 0.1), 0.8, 0.14, "am")
    for p in d.parts:
        if p.name[1:3] == "sh":
            p.role = "gdd"
    ferse(d)
    # Feuerbüschel am Schwanz
    e = Q[0][:3]
    d.joint("Flame", S[0]["j"], e)
    for i, (v, L, r) in enumerate((((-0.1, 0, 1), 1.5, "am"), ((-0.75, 0, 0.8), 1.15, "gl"), ((0.55, 0, 0.85), 1.15, "gl"))):
        blade(d, f"fl{i}", vadd(e, (0, 0, -0.15)), vadd(e, vmul(norm(v), L)), 0.66, (0, 1, 0), 0.3 - 0.04 * i, r, "Flame", mat="Neon")
    # Basaltsäule: hohes Sechseck in der Mitte, niedrigere daneben, glühende Fugen
    for i, (x, y, r, h) in enumerate(((0.0, 0.0, 1.32, T - 0.06), (1.35, 1.35, 0.8, 2.3), (1.55, -0.95, 0.85, 1.5), (-1.3, -1.35, 0.85, 2.7), (-1.6, 1.0, 0.8, 1.7), (0.1, -1.75, 0.7, 0.9))):
        f = r * 3 ** 0.5
        for q in range(3):
            d.box(f"bs{i}{q}", (f, r, h - 0.01 * q), (x, y, (h - 0.01 * q) / 2), "bd" if i != 1 and i != 4 else "gdd", rot=yaw(60 * q + 8 * i))
    for q in range(3):                                         # Deckplatte
        d.box(f"bt{q}", (1.42 * 3 ** 0.5, 1.42, 0.2 + 0.01 * q), (0, 0, T - 0.1), "gdd", rot=yaw(60 * q))
    for i, (z, w) in enumerate(((3.3, 0.14), (2.0, 0.16))):    # Glutringe
        for q in range(3):
            d.box(f"bg{i}{q}", (1.36 * 3 ** 0.5, 1.36, w), (0, 0, z), "am", rot=yaw(60 * q))
    return finish(d, first=("lcl", "vcl"), never=("lto", "vto", "lfo", "vfo", "hsk", "hsn", "hbr", "hbw", "hjw", "hau", "bs", "bt", "bg", "ho", "sb", "wup", "wfo", "wfi", "wm", "lt", "ls", "vth", "vtk", "vsh", "vfo", "lfe", "fl", "hba", "hji"))

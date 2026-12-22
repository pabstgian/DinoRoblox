"""Vulturox – Hybrid Wyvernox + Cinderbeak, Legendary. Geier-Drache, der krumm auf seinem Horst hockt.

Erkennungsmerkmal: weisser Federkragen um einen nackten blassrosa Hals, der tief nach vorne hängt; die Schultern stehen höher als der
kahle Kopf. Hochgezogene Flügel fallen wie ein zerfranster Mantel, der Schwanz endet in einer Knochenhand.
Gelenke: Neck..Neck3, Wing/WingTip, Leg*, Tail1..3, Hand (Knochenhand), Wattle (Hautlappen).
"""
from dragons._bausteine import *

PAL = palette(
    (0.52, 0.32, 0.26),            # g   Dunkelbraun
    light=(0.93, 0.45, 0.16),      # gl  Rostorange (Flügelmitte)
    dark=(0.36, 0.20, 0.19),       # gd  tiefes Braun
    darker=(0.21, 0.12, 0.15),     # gdd fast Schwarz
    belly=(1.0, 0.98, 0.94),       # b   weisse Kragenfedern
    belly_dark=(0.96, 0.84, 0.60), # bd  Knochen, Horn
    mouth=(1.0, 0.68, 0.68),       # p   blassrosa Haut
    mouth_dark=(0.88, 0.20, 0.24), # pd  roter Hautlappen
    eye=(1.0, 0.84, 0.16),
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

def eyes(d, k, W, e=1.2, z=0.36, ring="gdd", pre="h", pw=0.13, shine=False):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name.startswith(tuple(pre + q for q in ("so", "ey", "pu", "sh"))))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pw * e, 0.09 * e, 0.19 * e), (x + 0.065 - pw / 2 * e, s * (y + 0.07 - 0.045 * e), z), "k")
        if shine:
            k.box(f"ax{sd}", (0.07 * e, 0.06 * e, 0.07 * e), (x + 0.08 - pw / 2 * e, s * (y + 0.085 - 0.03 * e), z + 0.05 * e), "w", lod=LOD_DETAIL)

def polar(nr):
    """Flügelebene der linken Seite mit Normale nr: f(o, Winkel, r), Winkel 0 = oben, 90 = nach aussen/hinten, 180 = unten."""
    nr = norm(nr)
    e1 = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
    e2 = cross(e1, nr)

    def f(o, a, r, up=0.0):
        a = math.radians(a)
        return vadd(vadd(o, vmul(nr, up)), vadd(vmul(e1, r * math.cos(a)), vmul(e2, r * math.sin(a))))
    return f, nr

def ferse(d):
    """Ferse minimal schmaler: kein Flackern gegen den Lauf."""
    for p in d.parts:
        if p.name[:3] == "lfe":
            p.size = (p.size[0], p.size[1] * 0.92, p.size[2] * 0.92)


def build():
    d = Dino("Vulturox", PAL, "Avian", 0.68)
    # krummer Leib: Hüfte tief, Schultern ganz oben
    Q = [(-4.2, 0, 4.0, 0.42, 0.42), (-3.9, 0, 2.6, 0.55, 0.55), (-2.9, 0, 1.95, 0.8, 0.8), (-1.6, 0, 2.7, 1.5, 1.6), (-0.7, 0, 4.0, 1.75, 1.85), (0.3, 0, 5.3, 2.1, 2.1), (1.5, 0, 5.85, 1.4, 1.5)]
    S = leib(d, Q, 11, 3, 6, tails=3, necks=0, ring=None, fin="gdd", fin_h=0.5, fin_every=2, belly="gd")
    d.remove(lambda p: p.name in ("sf0a", "sf0b", "sf10a", "sf10b", "su0", "su1", "su2"))
    # nackter Hals: hängt als Bogen nach vorne unten
    H = smooth([(1.3, 0, 5.75), (2.5, 0, 5.95), (3.4, 0, 5.3), (3.7, 0, 4.3), (4.2, 0, 3.75)], 7)
    HW = (1.0, 0.95, 0.88, 0.82, 0.78, 0.76, 0.76)
    for i in range(7):
        j = ("Neck", "Neck", "Neck2", "Neck2", "Neck3", "Neck3", "Neck3")[i]
        if not d.has_joint(j):
            d.joint(j, {"Neck": "Body", "Neck2": "Neck", "Neck3": "Neck2"}[j], H[i])
        d.beam(f"na{i}", H[i], H[i + 1], HW[i], HW[i] * 1.08, "p", j, up=(0.6, 0, 1), extend=0.3 * HW[i])
        if i > 3:                                                # Hautfalten
            m = vlerp(H[i], H[i + 1], 0.45)
            v = vmul(norm(vsub(H[i + 1], H[i])), 0.09)
            d.beam(f"nf{i}", vsub(m, v), vadd(m, v), HW[i] * 1.14, HW[i] * 1.2, "pd" if i % 2 else "p", j, up=(0.6, 0, 1), lod=LOD_DETAIL)
    # Federkragen: zwei Reihen weisser Federn
    x = norm(vsub(H[1], H[0]))
    mane(d, "ka", vadd(H[0], (0.2, 0, 0.0)), x, (0, 0, 1), 0.6, 1.75, 12, 0.95, ("b", "w"), "Neck", back=0.75, th=0.18)
    mane(d, "kb", vadd(H[0], (0.6, 0, 0.05)), x, (0, 0, 1), 0.45, 1.2, 8, 0.9, ("w", "b"), "Neck", back=0.35, th=0.18)
    # kahler Kopf, Hornspitze am Oberkiefer, Kinnhörner, Hautlappen
    k = dhead(d, vadd(H[-1], (0.05, 0, -0.35)), pitch(-9), 1.72, parent="Neck3", jaw_open=12, skull=(0.92, 0.82, 0.64), snout=(1.05, 0.5, 0.36), bridge=0.8, taper=0.8,
              nose="flat", brow=22, eye=1.15, upper=1, lower=0, fang=0, hook=0.4, cheek=False, main="p", top="p", lip="bd", under="p")
    d.remove(lambda p: p.name in ("hbrt", "hju", "hroof", "hsktop") or p.name[:3] == "hut")
    for p in d.parts:
        if p.name[:3] == "hbw":
            p.role = "pd"
    eyes(d, k, 0.82, 1.25, 0.36)
    k.box("sp", (0.36, 0.44, 0.38), (k.a["xe"] - 0.12, 0, 0.21), "bd")
    d.joint("Wattle", "Head", k.p((0.42, 0, 0.6)))
    k.blade("wl0", (0.42, 0, 0.6), (0.72, 0, 1.08), 0.5, (0, 1, 0), 0.3, "pd")                         # roter Lappen auf der Stirn
    k.blade("wl1", (0.12, 0, 0.6), (-0.12, 0, 1.14), 0.6, (0, 1, 0), 0.26, "pd")
    for p in d.parts:
        if p.name[:3] == "hwl":
            p.joint = "Wattle"
    k.blade("wt", (0.55, 0, -0.2), (0.4, 0, -0.95), 0.6, (0, 1, 0), 0.2, "pd", jaw=True)               # und unter dem Kinn
    for sd, s in SIDES:
        k.horn(f"kh{sd}", (0.0, s * 0.38, 0.12), (-0.75, s * 0.75, -0.25), 0.95, 0.22, 2, 14 * s, (0, 0, 1), "bd", "w")
    # Mantelflügel: Arm hoch über die Schulter, Federn hängen herab
    f, nr = polar((0.70, 0.58, 0.16))
    Sh = (0.45, 0.95, 5.6)
    E = f(Sh, 24, 2.2)                                           # Arm liegt ganz in der Flügelebene
    W = f(E, 60, 1.9)
    for sd, s in SIDES:
        M = lambda p: mirror(p, s)  # noqa: E731
        n = M(nr)
        jw, jt = f"Wing{sd}", f"WingTip{sd}"
        d.joint(jw, "Body", M(Sh)), d.joint(jt, jw, M(W))
        d.box(f"sh{sd}", (1.5, 0.7, 1.5), M((0.15, 1.05, 5.55)), "gd", rot=mmul(roll(-24 * s), pitch(35)))
        d.beam(f"wa{sd}", M(Sh), M(E), 0.62, 0.62, "gd", jw, extend=0.3)
        d.beam(f"wb{sd}", M(E), M(W), 0.52, 0.52, "gd", jw, extend=0.25)
        d.box(f"wk{sd}", (0.66,) * 3, M(W), "bd", jt, rot=rot(roll(45), pitch(35)))
        d.spike(f"wc{sd}", 0.34, 1.1, M(vadd(W, (0.1, 0.1, 0.35))), M((0.35, 0.2, 1)), "bd", jt)
        d.spike(f"we{sd}", 0.34, 0.95, M(vadd(E, (0, 0, 0.35))), M((-0.2, -0.1, 1)), "bd", jw)
        for i in range(8):                                       # von aussen nach innen
            t = i / 7
            p = vlerp(W, E, t * 1.75) if t < 0.571 else vlerp(E, Sh, (t - 0.571) * 1.7)
            a = 140 + 46 * t
            L = (5.0, 5.9, 5.3, 6.1, 5.2, 5.4, 4.3, 3.7)[i]
            j = jt if i < 3 else jw
            u = 0.05 * i
            A0, A1, A2, A3 = f(p, a, 0, u), f(p, a, L * 0.36, u), f(p, a, L * 0.7, u), f(p, a, L, u)
            plate(d, f"wf{sd}{i}", M(A0), M(A1), 1.12, 0.14, n, "g" if i % 2 else "gd", j)
            plate(d, f"wg{sd}{i}", M(vlerp(A1, A2, -0.02)), M(A2), 1.16, 0.12, n, "gl" if i % 2 else "g", j)
            blade(d, f"wh{sd}{i}", M(vlerp(A2, A3, 0.005)), M(A3), 1.16, n, 0.15, "gdd", j)
        # Hockbeine mit grossen Fängen
        drake_leg(d, sd, s, (-1.1, 0.85, 2.95), (-0.5, 1.15, 1.75), (-0.6, 1.2, 0.18), 1.15, dark="bd", nail="gdd", claw=0.4, foot=1.25)
        d.box(f"hf{sd}", (0.8, 0.86, 0.5), (-0.55, 1.18 * s, 1.35), "gd", f"LegLower{sd}", rot=pitch(20))
    ferse(d)
    # Knochenhand am Schwanz
    e = Q[0][:3]
    d.joint("Hand", S[0]["j"], e)
    n = norm((0.62, -0.78, 0.1))
    f2 = lambda a, r, b=(0, 0, 0): vadd(vadd(e, b), vadd(vmul((0, 0, 1), r * math.cos(math.radians(a))), vmul(norm(cross(n, (0, 0, 1))), r * math.sin(math.radians(a)))))  # noqa: E731
    plate(d, "kn0", f2(0, -0.2), f2(0, 0.4), 0.42, 0.42, n, "bd", "Hand")
    plate(d, "kn1", f2(0, 0.35), f2(0, 1.25), 1.15, 0.34, n, "bd", "Hand")
    for i, (a, x, L) in enumerate(((-26, -0.46, 1.5), (-8, -0.15, 1.8), (10, 0.17, 1.75), (28, 0.48, 1.4), (74, 0.5, 1.0))):
        b = f2(90, x, (0, 0, 1.2 if i < 4 else 0.55))
        up = lambda q, g: vadd(q, vsub(f2(g, 1), e))  # noqa: E731
        v1 = vsub(f2(a, 1), e)
        m = vadd(b, vmul(v1, L * 0.5))
        v2 = norm(vadd(vsub(f2(a * 0.4, 1), e), vmul(n, 0.75)))                                          # Finger krümmen sich zum Griff
        d.beam(f"kf{i}", b, m, 0.24, 0.26, "bd", "Hand", up=n, extend=0.05)
        d.beam(f"kg{i}", m, vadd(m, vmul(v2, L * 0.42)), 0.21, 0.23, "bd", "Hand", up=n, extend=0.05)
        d.spike(f"kc{i}", 0.2, 0.5, vadd(m, vmul(v2, L * 0.42 + 0.02)), v2, "gdd", "Hand")
    return finish(d, keep=145, never=("wf", "wg", "wh", "wa", "wb", "ka", "kb", "na", "kn", "kf", "hau", "hav", "haw", "hbw", "hsk", "hsn", "hwl", "hwt", "hjw", "hjb", "sb", "lth", "ltk", "lsh", "lfe"))

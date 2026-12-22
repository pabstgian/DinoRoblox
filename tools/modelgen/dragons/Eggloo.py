"""Eggloo – Hybrid Emberchick + Rimewaddle (Feuer + Eis), Common, Grösse 2. Kugelrundes Küken-Drachenbaby im Watschelgang.

Erkennungsmerkmal: steckt bis zum Bauch in einer Eierschale aus versetzten Eisblöcken wie in einem Iglu, oben gezackter Rand.
Flammenschopf, runde Stummelflügel aus drei dicken Federn, weisser Bauch, kleines Fächerschwänzchen.
Gelenke: Neck, Wing/WingTip, LegUpper/Foot, Tail1, Shell (Eisschale).
"""
from dragons._bausteine import *

PAL = palette(
    (1.0, 0.64, 0.34),             # g   Pfirsichorange
    light=(0.86, 0.97, 1.0),       # gl  Schneeblock
    dark=(0.96, 0.40, 0.16),       # gd  Glutorange
    darker=(0.62, 0.22, 0.14),     # gdd Rostbraun
    belly=(1.0, 0.98, 0.93),       # b   Bauch weiss
    belly_dark=(0.52, 0.82, 1.0),  # bd  Eisblock
    mouth=(0.97, 0.42, 0.42),
    eye=(1.0, 0.82, 0.20),         # am  Flammengelb
)


def eyes(d, k, W, e=1.2, z=0.36, pup=0.12, ring="gdd"):
    """Augen um die vordere Schädelkante: von vorne, schräg und von der Seite sichtbar (Braue von dhead bleibt)."""
    d.remove(lambda p: p.name[:3] in ("hso", "hey", "hpu", "hsh") or p.name in ("hroof", "hbrt", "hju"))
    x, y = k.a["x1"], W / 2
    for sd, s in SIDES:
        k.box(f"au{sd}", (0.42 * e, 0.2 * e, 0.3 * e), (x + 0.02 - 0.21 * e, s * (y + 0.02 - 0.1 * e), z), ring)
        k.box(f"av{sd}", (0.32 * e, 0.15 * e, 0.21 * e), (x + 0.045 - 0.16 * e, s * (y + 0.045 - 0.075 * e), z), "am")
        k.box(f"aw{sd}", (pup * e, 0.09 * e, 0.19 * e), (x + 0.065 - pup * e / 2, s * (y + 0.07 - 0.045 * e), z), "k")


def polar(nr):
    """Flügelebene der linken Seite mit Normale nr: f(o, Winkel, r, up), Winkel 0 = oben, 90 = nach aussen/hinten, up = Versatz."""
    nr = norm(nr)
    e1 = norm(vsub((0, 0, 1), vmul(nr, nr[2])))
    e2 = cross(e1, nr)

    def f(o, a, r, up=0.0):
        a = math.radians(a)
        return vadd(vadd(o, vmul(nr, up)), vadd(vmul(e1, r * math.cos(a)), vmul(e2, r * math.sin(a))))
    return f, nr


def build():
    d = Dino("Eggloo", PAL, "Avian", 0.57)
    d.joint("Body", "Root", (0, 0, 2.2))
    for i in range(4):                                           # runder Leib: zwei achteckige Lagen
        d.box(f"ko{i}", (3.24, 3.24 * 0.414, 1.7), (0, 0, 2.55), "g", rot=yaw(45 * i))
        d.box(f"kp{i}", (2.6, 2.6 * 0.414, 0.62), (0, 0, 3.6), "g", rot=yaw(45 * i))
    d.box("ba", (0.5, 1.4, 1.3), (1.42, 0, 2.55), "b"), d.box("bc", (0.5, 1.0, 1.75), (1.45, 0, 2.6), "b")
    # Eisschale: dunkler Kern, zwei Reihen versetzter Blöcke, gezackter Rand
    d.joint("Shell", "Body", (0, 0, 1.4))
    for i in range(2):
        d.box(f"ek{i}", (2.05, 2.05, 1.6), (0, 0, 1.4), "bd", "Shell", rot=yaw(45 * i))
    n = 8
    for i in range(n):
        for r, (z, h, R) in enumerate(((0.8, 0.58, 1.42), (1.42, 0.62, 1.72), (2.08, 0.66, 1.86))):
            a = math.radians(360 / n * (i + 0.5 * (r % 2)))
            d.box(f"e{'pqr'[r]}{i}", (0.55, 2 * R * math.tan(math.pi / n) * 1.0, h), (R * math.cos(a), R * math.sin(a), z + 0.03 * (i % 2)), "gl" if (i + r) % 2 else "bd", "Shell",
                  rot=rot(yaw(math.degrees(a)), pitch(-17 + 9 * r)))
        if i % 2 == 0:
            a = math.radians(360 / n * (i + 0.5))
            R = 1.86
            o, t = (math.cos(a), math.sin(a), 0), (-math.sin(a), math.cos(a), 0)
            c = vadd(vmul(o, R), (0, 0, 2.3))
            blade(d, f"ez{i}", c, vadd(c, vadd(vmul(o, 0.1), (0, 0, 0.72))), 1.3, o, 0.42, "gl" if i % 4 else "bd", "Shell")
    # Füsse: ein Schritt nach vorne
    for sd, s in SIDES:
        x = 0.35 + 0.35 * s
        H, F = (0.3 * x, 0.72 * s, 0.9), (x, 0.82 * s, 0.17)
        d.joint(f"LegUpper{sd}", "Body", H), d.joint(f"Foot{sd}", f"LegUpper{sd}", F)
        d.beam(f"lt{sd}", H, F, 0.56, 0.56, "g", f"LegUpper{sd}", up=(1, 0, 0), extend=0.1)
        d.box(f"lf{sd}", (0.95, 0.82, 0.32), vadd(F, (0.22, 0, 0)), "gd", f"Foot{sd}", rot=yaw(8 * s))
        for t in (-1, 1):
            d.spike(f"lc{sd}{t + 1}", 0.28, 0.42, vadd(F, (0.68, 0.26 * t, -0.02)), (1, 0.2 * t, -0.15), "w", f"Foot{sd}")
    # Hals und Kopf
    d.joint("Neck", "Body", (0.1, 0, 3.8))
    d.beam("na", (0.0, 0, 3.9), (0.22, 0, 4.7), 1.35, 1.3, "g", "Neck", up=(1, 0, 0), extend=0.2)
    d.beam("nb", (0.66, 0, 4.0), (0.86, 0, 4.6), 0.85, 0.2, "b", "Neck", up=(1, 0, 0))
    k = dhead(d, (0.35, 0, 4.65), pitch(2), 1.75, parent="Neck", jaw_open=20, skull=(0.92, 1.0, 0.78), snout=(0.68, 0.6, 0.34), bridge=0.75, taper=0.78, nose="flat",
              brow=-6, eye=1.3, eye_z=0.5, upper=0, lower=0, fang=0, cheek=False, top="gd", lip="gd", under="b")
    eyes(d, k, 1.0, 1.55, 0.42, pup=0.17)
    for i, (y, L, W) in enumerate(((0.01, 0.97, 0.47), (0.27, 0.68, 0.4), (-0.27, 0.68, 0.4))):      # Flammenschopf
        a, b = (-0.02 - 0.12 * (i > 0), y, 0.73), (-0.3, y * 1.7, 0.78 + L)
        k.blade(f"fa{i}", a, b, W, (1, 0, 0.3), 0.26, "gd")
        k.blade(f"fi{i}", vadd(a, (0, 0, -0.05)), vlerp(a, b, 0.62), W * 0.6, (1, 0, 0.3), 0.38, "am")
    # runde Stummelflügel: drei dicke Federn
    f, nr = polar((0.62, 0.66, 0.15))
    for sd, s in SIDES:
        A, n = (0.0, 1.38, 3.35), mirror(nr, s)
        jw, jt = d.joint(f"Wing{sd}", "Body", mirror(A, s)), d.joint(f"WingTip{sd}", f"Wing{sd}", mirror(f(A, 60, 0.5), s))
        d.box(f"wa{sd}", (0.72, 0.6, 0.72), mirror(A, s), "gd", jw, rot=pitch(45))
        for i, (g, L) in enumerate(((34, 2.2), (68, 2.4), (102, 2.0))):
            o = lambda r: mirror(f(A, g, r, 0.07 * i), s)  # noqa: E731
            plate(d, f"wf{sd}{i}", o(0.1), o(L * 0.62), 1.12, 0.3, n, "g" if i != 1 else "gd", jt)
            blade(d, f"wt{sd}{i}", o(L * 0.61), o(L * 1.12), 1.12, n, 0.26, "b", jt)
    for i, (x, z, h, j) in enumerate(((-0.6, 4.45, 0.3, "Neck"), (-1.22, 3.75, 0.4, "Body"))):       # Rückenzacken
        blade(d, f"rz{i}", (x + 0.1, 0, z - 0.05), (x - 0.72, 0, z + h), 0.7, (0, 1, 0), 0.24, "gd", j)
    # Fächerschwänzchen
    d.joint("Tail1", "Body", (-1.35, 0, 2.7))
    d.beam("ta", (-1.35, 0, 2.95), (-2.1, 0, 3.3), 0.66, 0.56, "g", "Tail1", extend=0.1)
    for i, a in enumerate((-34, 0, 34)):
        v = norm((-0.75, math.sin(math.radians(a)) * 1.1, 0.75 * math.cos(math.radians(a))))
        p = (-1.95, 0.12 * (i - 1), 3.25 + 0.05 * (i % 2))
        plate(d, f"tf{i}", p, vadd(p, vmul(v, 0.95)), 0.62, 0.2 + 0.04 * (i % 2), (0.7, 0, 0.7), "gd" if i == 1 else "g", "Tail1")
        blade(d, f"tg{i}", vadd(p, vmul(v, 0.93)), vadd(p, vmul(v, 1.4)), 0.62, (0.7, 0, 0.7), 0.18 + 0.04 * (i % 2), "am", "Tail1")
    return finish(d, never=("ko", "kp", "ek", "ep", "eq", "ez", "wf", "wg", "wt", "hau", "hsk", "hsn", "hbw", "hfa", "tf"))

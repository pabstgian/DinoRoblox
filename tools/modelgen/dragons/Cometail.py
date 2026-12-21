"""Cometail – Kristall-Insel, Epic, Grösse 5. Pfeilschneller Kometendrache mit Deltaflügeln und Feuerschweif.

Erkennungsmerkmal: gestreckter Pfeilkörper, zwei glatte dreieckige Deltaflügel und ein sehr langer Leuchtschweif, der von
Weissgelb über Orange nach Pink ausläuft. Fliegt steil nach oben, Beine angelegt. Gelenke zusätzlich: Trail, Trail2 (Schweif).
"""
from dragons._bausteine import *

PAL = palette(
    (0.10, 0.74, 0.90),            # g   Kometencyan
    light=(1.0, 0.62, 0.20),       # gl  Schweif orange
    dark=(0.10, 0.36, 0.70),       # gd  Tiefblau
    darker=(0.07, 0.16, 0.38),     # gdd
    belly=(0.88, 0.98, 1.0),       # b   Eisweiss
    belly_dark=(1.0, 0.36, 0.58),  # bd  Schweif pink
    mouth=(0.96, 0.42, 0.50),
    eye=(1.0, 0.92, 0.45),         # am  Schweif weissgelb
)


def at(q, dx, dy, dz):
    """Punkt am Körperstück q (serpent): dx vorwärts, dy links, dz zum Rücken."""
    return vadd(q["c"], vadd(vmul(q["x"], dx), vadd(vmul(q["y"], dy), vmul(q["z"], dz))))


def prof(*st):
    """Körperdicke: Stützstellen (u, Breite, Höhe), dazwischen linear."""
    def f(u):
        for (a, w0, h0), (b, w1, h1) in zip(st, st[1:]):
            if u <= b:
                t = (u - a) / (b - a)
                return w0 + (w1 - w0) * t, h0 + (h1 - h0) * t
        return st[-1][1:]
    return f


def bahn(t, y, z, L):
    """Punkt t (0..1) auf einer Schweifbahn, die nach hinten auffächert."""
    return (-3.4 - 6.6 * L * t, y * (0.35 + 1.5 * t), 2.1 + z * (0.4 + 1.6 * t) + 0.35 * math.sin(3.3 * t))


def build():
    d = Dino("Cometail", PAL, "Pterosaur", 0.76)
    P = smooth([(-3.6, 0, 2.1), (-2.4, 0, 2.2), (-1.0, 0, 2.35), (0.4, 0, 2.45), (1.5, 0, 2.7), (2.2, 0, 3.0)], 9)
    S = serpent(d, P, prof((0, 0.5, 0.45), (0.35, 0.85, 0.75), (0.6, 1.15, 0.95), (0.8, 0.8, 0.78), (1, 0.6, 0.62)),
                body=(0.36, 0.72), tails=2, necks=2, ring=None, fin="gd", fin_h=0.42)
    # Kopf: lange Pfeilspitze
    k = dhead(d, vadd(P[-1], (0.05, 0, -0.18)), pitch(-3), 1.12, parent=S[-1]["j"], jaw_open=13, skull=(0.95, 0.84, 0.58), snout=(1.35, 0.52, 0.3),
              bridge=0.5, taper=0.6, nose="flat", brow=18, eye=1.15, upper=5, lower=3, fang=1.0, top="gd", lip="gd", cheek=False)
    k.blade("ns", (1.35, 0, 0.26), (1.1, 0, 0.78), 0.4, (0, 1, 0), 0.14, "b")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.1, s * 0.3, 0.5), (-1, s * 0.22, 0.28), 1.6, 0.22, 3, 4, (0, 1, 0), "b", "gl")
        k.blade(f"hf{sd}", (-0.1, s * 0.4, 0.3), (-1.3, s * 0.85, 0.2), 0.42, (0, 0, 1), 0.1, "gd")
    # Deltaflügel: glatte Dreiecke, vorne Leitkante, hinten brennende Kante
    for sd, s in SIDES:
        A, B, C = (1.0, 0.4 * s, 2.55), (-0.75, 1.9 * s, 3.75), (-2.9, 3.6 * s, 5.5)
        D, E = (-2.1, 0.35 * s, 2.3), (-2.2, 1.7 * s, 3.2)
        j, t = d.joint(f"Wing{sd}", "Body", A), d.joint(f"WingTip{sd}", f"Wing{sd}", B)
        d.beam(f"wa{sd}", A, B, 0.28, 0.24, "gd", j, extend=0.15)
        d.beam(f"wb{sd}", B, C, 0.2, 0.18, "gd", t, extend=0.1)
        tri(d, f"wc{sd}", A, B, D, 0.12, "g", j)
        tri(d, f"wd{sd}", B, D, E, 0.12, "g", j)
        tri(d, f"we{sd}", B, E, C, 0.12, "b", t)
        d.beam(f"wf{sd}", B, E, 0.14, 0.2, "gd", j)
        tri(d, f"wg{sd}", D, E, (-3.1, 1.0 * s, 2.55), 0.1, "gl", j)
        tri(d, f"wh{sd}", E, vlerp(E, C, 0.55), (-3.6, 2.3 * s, 3.6), 0.1, "gl", t)
        gem(d, f"wi{sd}", (-0.95, 1.12 * s, 3.03), (1, 0, 0), norm((0, -0.7 * s, 1)), 0.55, 0.22, "am", j)
        # kleines Höhenleitwerk hinten
        q = S[1]
        a = at(q, 0.1, s * q["w"] * 0.4, 0.1)
        blade(d, f"hl{sd}", a, vadd(a, (-1.1, 1.15 * s, 0.55)), 0.75, (0, -0.4 * s, 1), 0.12, "gd", q["j"])
        # angelegte Beine
        stump_leg(d, sd, s, (-0.6, 0.42, 2.0), (-1.0, 0.55, 1.65), (-1.75, 0.55, 1.5), 0.44, toes=2, dark="gd", knee=False, claw=0.32)
    # Kometenschweif: fünf lange Bahnen, gestaffelt in der Farbe
    d.joint("Trail", S[0]["j"], P[0]), d.joint("Trail2", "Trail", (-6.2, 0, 2.2))
    for i, (y, z, L, w) in enumerate(((0, 0.15, 1.0, 0.75), (0.5, 0.0, 0.82, 0.55), (-0.5, 0.0, 0.82, 0.55), (0, -0.35, 0.7, 0.5), (0, 0.6, 0.72, 0.5))):
        nr = norm((0.05, -y * 0.5, 1)) if y else (0, 1, 0)
        pts = [bahn(t, y, z, L) for t in (0, 0.24, 0.5, 0.74, 1.0)]
        for m, (r, jn) in enumerate((("am", "Trail"), ("gl", "Trail"), ("bd", "Trail2"))):
            plate(d, f"tr{i}{m}", vadd(pts[m], (0.08, 0, 0)), pts[m + 1], w * (1 - 0.16 * m), 0.2 - 0.03 * m, nr, r, jn)
        blade(d, f"ts{i}", vadd(pts[3], (0.05, 0, 0)), pts[4], w * 0.66, nr, 0.13, "bd", "Trail2")
    d.box("tk", (0.9, 0.62, 0.6), (-3.55, 0, 2.12), "am", "Trail", rot=roll(45))
    # Steigflug: das ganze Modell zeigt 16 Grad nach oben
    R0 = pitch(16)
    for p in d.parts:
        p.pos, p.rot = mvec(R0, p.pos), mmul(R0, p.rot)
    for n, q in d.joints.items():
        if n != "Root":
            q.pivot = mvec(R0, q.pivot)
    return finish(d, neon_names=("tr", "ts", "wg", "wh"), never=("tr", "ts"))

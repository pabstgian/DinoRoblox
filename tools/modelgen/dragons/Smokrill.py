"""Smokrill – Feuer-Insel, Rare, Grösse 4. Geflügelter Schlangendrache, dessen Leib zum Schwanz hin zu Rauch verblasst.

Erkennungsmerkmal: sauber gerollter Schlangenleib, oben feste dunkle Schuppen mit Glutfugen, zum Schwanz hin stufenweise
immer heller und dünner; breite Schwingen aus Rauchschleiern mit wehenden Zipfeln. Gelenke: Neck, Neck2, Wing/WingTip, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.60, 0.62, 0.74),            # g   Rauch mittel (blaugrau)
    light=(0.80, 0.82, 0.90),      # gl  Rauch hell
    dark=(0.40, 0.41, 0.55),       # gd  Rauch dunkel
    darker=(0.24, 0.23, 0.34),     # gdd feste Schuppen
    belly=(0.95, 0.96, 1.0),       # b   fast weisser Rauch
    belly_dark=(1.0, 0.45, 0.12),  # bd  Glutfuge (Neon)
    mouth=(0.95, 0.42, 0.36),
    eye=(1.0, 0.72, 0.16),         # am  Glut
)


def kette(d, n, P, S, J, parent="Body", role="g", belly=None, fin=None, fin_h=0.5, fin_w=0.6, fin_th=0.14):
    """Hals oder Schwanz entlang P (vom Rumpf weg): S = (Breite, Höhe) je Stück, J = Gelenk je Stück (wird angelegt).
    belly = Rolle der Platten an der Unter-/Vorderseite, fin = Rolle(n) der Rückenzacken."""
    last = parent
    for i in range(len(P) - 1):
        a, b, (w, h), j = P[i], P[i + 1], S[i], J[i]
        if j != last:
            d.joint(j, last, a)
            last = j
        u = norm(vsub(b, a))
        f = norm(cross((0, 1, 0), u if u[0] >= 0 or parent != "Body" or n != "ta" else vmul(u, -1)))      # Bauchseite
        d.beam(f"{n}{i}", a, b, w, h, role if isinstance(role, str) else role[i], j, up=vmul(f, -1), extend=0.24 * min(w, h))
        if belly:
            o = vmul(f, h / 2)
            d.beam(f"{n}u{i}", vadd(vlerp(a, b, 0.04), o), vadd(vlerp(a, b, 0.96), o), w * 0.66, h * 0.16 + 0.03,
                   belly if isinstance(belly, str) else belly[i % len(belly)], j, up=f)
        if fin:
            back = u if n == "ta" else vmul(u, -1)
            p = vadd(vlerp(a, b, 0.5), vmul(f, -0.42 * h))
            blade(d, f"{n}f{i}", p, vadd(p, vadd(vmul(f, -fin_h * (0.4 + 0.6 * h)), vmul(back, 0.42 * fin_h))), fin_w * (0.3 + 0.7 * h),
                  (0, 1, 0), fin_th, fin if isinstance(fin, str) else fin[i % len(fin)], j)


def build():
    d = Dino("Smokrill", PAL, "Pterosaur", 0.62)
    P = smooth([(-3.9, 0.5, 1.75), (-3.3, 0.95, 0.85), (-1.9, 1.35, 0.35), (-0.2, 1.35, 0.36), (0.95, 0.35, 0.42), (0.55, -1.0, 0.55), (-0.75, -1.15, 0.85),
                (-1.35, -0.25, 1.45), (-0.75, 0.15, 2.3), (0.05, 0, 3.05), (0.2, 0, 3.95), (0.45, 0, 4.75), (1.05, 0, 5.2)], 19)
    ST = ((0, 0.14), (0.3, 0.52), (0.55, 0.82), (0.72, 1.0), (0.8, 0.98), (0.9, 0.7), (1, 0.6))

    def dick(u):                                                   # Spitze -> dicke Brust -> Hals
        return [a + (b - a) * (u - x) / (y - x) for (x, a), (y, b) in zip(ST, ST[1:]) if x <= u <= y][0]
    Q = serpent(d, P, lambda u: (dick(u), dick(u)), body=(0.58, 0.82), tails=4, necks=2, ring=None, fin="gd", fin_h=0.6, fin_every=2, belly="b")
    C = ["b"] * 2 + ["gl"] * 3 + ["g"] * 4 + ["gd"] * 3 + ["gdd"] * 7     # Rauch verblasst gleichmässig
    for p in d.parts:
        i = int(p.name[2:].rstrip("ab"))
        r = C[i]
        if p.name[:2] == "sb":
            p.role = r
        elif p.name[:2] == "sf":
            p.role = {"b": "gl", "gl": "b", "g": "gl", "gd": "g", "gdd": "gd"}[r]
        elif i >= 12:
            p.role = "bd" if i % 2 else "gl"
    k = dhead(d, vadd(P[-1], (0.1, 0, -0.15)), pitch(-6), 1.25, parent=Q[-1]["j"], jaw_open=18, skull=(0.95, 0.84, 0.62), snout=(1.15, 0.5, 0.32),
              bridge=0.62, taper=0.74, nose="flat", brow=20, eye=1.2, upper=2, lower=1, tooth=0.13, fang=1.3, lip="gdd", main="gdd", top="gd",
              under="gl", cheek=False)
    for sd, s in SIDES:                                            # lange nach hinten geschwungene Hörner
        H = smooth([k.p(q) for q in ((-0.12, s * 0.26, 0.54), (-0.7, s * 0.42, 0.78), (-1.35, s * 0.46, 0.7), (-1.9, s * 0.4, 1.0))], 3)
        tube(d, f"ho{sd}", H, [(0.28, 0.28), (0.2, 0.2), (0.12, 0.12)], "gd", "Head")
        k.blade(f"ba{sd}", (-0.1, 0.38 * s, 0.25), (-0.9, 0.8 * s, 0.1), 0.34, (0.3, 0, 1), 0.1, "gl")
    # Rauchschwingen
    W, tips = (0.35, 2.3, 5.1), [(-1.1, 4.7, 6.5), (-2.1, 4.4, 5.0), (-2.2, 3.0, 3.7)]
    bat_wing(d, (0.15, 0.42, 3.5), (-0.1, 1.3, 4.5), W, tips, (-0.65, 0.35, 2.6), bone=0.17, th=0.07, sag=0.12, membrane="b", membrane2="gl",
             bone_role="gdd", finger_role="gd", claw="bd", inner_sag=0.12)
    for sd, s in SIDES:
        for i, t in enumerate(tips[:2]):                           # wehende Rauchzipfel
            v = norm(vsub(t, W))
            m = vadd(t, vadd(vmul(v, 0.55), (-0.25, 0, 0.0)))
            plate(d, f"zi{sd}{i}", mirror(vadd(t, vmul(v, -0.25)), s), mirror(m, s), 0.42 - 0.05 * i, 0.09, mirror((0.5, -0.4, 0.75), s), "b", f"WingTip{sd}")
            blade(d, f"zj{sd}{i}", mirror(vadd(m, vmul(v, -0.08)), s), mirror(vadd(m, vadd(vmul(v, 0.45), (-0.25, 0, 0.5))), s), 0.4 - 0.05 * i,
                  mirror((0.5, -0.4, 0.75), s), 0.09, "b", f"WingTip{sd}")
    return finish(d, neon=("am", "bd"))

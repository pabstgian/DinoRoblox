"""Ribbonar – Eis-Insel, Epic, Grösse 6. Festival-Drache aus einem hauchdünnen Nordlicht-Band.

Erkennungsmerkmal: der Körper ist ein flaches Band (Grün, Türkis, Violett), das in der Luft eine weite Schleife legt und
in drei Wimpeln endet; vorne ein bunter Tanzdrachen-Kopf mit Geweih, Mähne und langen Barteln.
Gelenke zusätzlich: Neck2, Tail1..4. Der Drache schwebt (keine Beine, keine Flügel).
"""
from dragons._bausteine import *

PAL = palette(
    (0.18, 0.76, 0.82),            # g   Türkis
    light=(0.42, 0.96, 0.56),      # gl  Nordlicht-Grün
    dark=(0.56, 0.34, 0.92),       # gd  Violett
    darker=(0.18, 0.14, 0.46),     # gdd Nacht
    belly=(0.95, 0.99, 1.0),       # b   Eisweiss
    belly_dark=(0.98, 0.55, 0.88), # bd  Rosa
    mouth=(0.95, 0.42, 0.60),
    eye=(0.90, 1.0, 0.45),         # am  Lichtgelb
)


def build():
    d = Dino("Ribbonar", PAL, "Other", 1.1)
    P = smooth([(-5.4, 0.9, 3.6), (-4.2, 0.5, 2.5), (-2.6, 0.1, 1.4), (-0.7, -0.5, 1.2), (0.9, -0.9, 2.2), (1.3, -0.8, 3.9),
                (0.2, -0.3, 5.3), (-1.4, 0.3, 5.3), (-2.4, 0.8, 4.0), (-1.7, 1.2, 2.7), (-0.1, 1.2, 2.3), (1.7, 0.8, 2.9), (3.0, 0.1, 4.2)], 20)
    n = 20
    names = [("Tail4", 0, 2), ("Tail3", 2, 5), ("Tail2", 5, 7), ("Tail1", 7, 10), ("Body", 10, 14), ("Neck", 14, 17), ("Neck2", 17, 20)]
    d.joint("Body", "Root", P[12])
    for nm, par, i in (("Tail1", "Body", 10), ("Tail2", "Tail1", 7), ("Tail3", "Tail2", 5), ("Tail4", "Tail3", 2), ("Neck", "Body", 14),
                       ("Neck2", "Neck", 17)):
        d.joint(nm, par, P[i])
    J = [nm for nm, a, b in names for _ in range(a, b)]
    z = (0, 0, 1)
    for i in range(n):
        a, b = P[i], P[i + 1]
        x = norm(vsub(b, a))
        z = norm(vsub(z, vmul(x, dot(z, x))))
        u = (i + 0.5) / n
        # Band schräg gestellt und sanft verdreht, damit die Fläche von vorne und von der Seite zu sehen ist
        zz = rotate_about(z, x, 48 + 22 * math.sin(u * 9))
        y = cross(zz, x)
        w = 1.75 * min(1.0, 0.5 + 2.2 * u) * (1.0 if u < 0.85 else 1 - 2.6 * (u - 0.85))
        L = vlen(vsub(b, a))
        c = vlerp(a, b, 0.5)
        R0 = cols(x, y, zz)
        for k, (o, ww, r, t) in enumerate(((0.33, 0.36, "gl", 0.1), (0.0, 0.34, "g", 0.12), (-0.33, 0.36, "gd", 0.1))):
            d.add(f"bd{i}{k}", "box", (L + 0.26, w * ww, t), vadd(c, vmul(y, o * w)), R0, r, J[i])
        d.add(f"bl{i}", "box", (L + 0.2, 0.09, 0.17), vadd(c, vmul(y, w * 0.505)), R0, "am", J[i])
        q = vadd(c, vmul(y, -w * 0.48))                        # Fransen an der violetten Kante
        if i % 2 == 0 or i > 13:
            continue
        blade(d, f"fr{i}", q, vadd(q, vadd(vmul(y, -0.42), vmul(x, -0.4))), L * 0.95, zz, 0.08, "bd", J[i])
    # drei Wimpel am Ende
    v = norm(vsub(P[0], P[1]))
    for i, (dy, r, L) in enumerate(((0.45, "gl", 1.7), (0.0, "g", 2.2), (-0.45, "gd", 1.7))):
        e = vadd(vadd(P[0], vmul(v, L)), (0, dy * 1.4, 0.55 * abs(dy) + 0.3))
        blade(d, f"wi{i}", vadd(P[0], (0.1, dy * 0.7, dy * -0.35)), e, 0.42, (0.3, 0.7, 1), 0.1, r, "Tail4")
    # Kopf: Tanzdrache
    N = P[-1]
    d.beam("nk", P[-2], vadd(N, (0.3, 0, 0.1)), 0.62, 0.62, "g", "Neck2", extend=0.2)
    k = dhead(d, vadd(N, (0.55, -0.05, -0.1)), rot(yaw(-8), pitch(2)), 1.35, parent="Neck2", jaw_open=20, skull=(0.95, 1.05, 0.72),
              snout=(0.95, 0.74, 0.4), bridge=0.6, taper=0.92, nose=None, brow=10, eye=1.4, eye_z=0.6, round_eye=True, upper=3, lower=2,
              fang=1.3, jaw=(0.94, 0.22), lip="bd", top="gd", cheek=False)
    xe = k.a["xe"]
    k.box("nz", (0.32, 0.56, 0.32), (xe - 0.12, 0, 0.48), "bd")
    for sd, s in SIDES:
        k.box(f"bb{sd}", (0.62, 0.26, 0.2), (0.32, s * 0.42, 0.86), "b", r=pitch(-14))
        antler(d, f"ge{sd}", k.p((-0.12, s * 0.28, 0.72)), (-0.75, 0.34 * s, 0.78), 1.7, 0.22, "b", "am", side=s, twigs=1)
        k.blade(f"oh{sd}", (-0.12, s * 0.5, 0.5), (-0.6, s * 1.1, 0.7), 0.4, (0.4, 0, 1), 0.1, "gl")
        a = k.p((xe - 0.2, s * 0.4, 0.25))
        whisker(d, f"ba{sd}", smooth([a, vadd(a, (0.45, 0.7 * s, 0.4)), vadd(a, (-0.1, 1.4 * s, 0.3)), vadd(a, (-1.2, 1.8 * s, -0.5))], 4),
                0.13, "bd", tip_role="am")
    mane(d, "ma", k.p((-0.3, 0, 0.34)), k.dir((1, 0, 0)), (0, 0, 1), 0.6, 1.15, 10, 0.6, ("gd", "gl", "bd"), "Head", back=0.85)
    return finish(d, never=("bd", "ge", "ba", "ma", "wi"))

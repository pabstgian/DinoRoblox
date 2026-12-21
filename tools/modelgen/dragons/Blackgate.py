"""Blackgate – Feuer-Insel, Legendary, Grösse 8. Festungsdrache: schwerer Vierbeiner mit erhobenem Hals und Burgtor-Maul.

Erkennungsmerkmal: der Unterkiefer ist eine Zugbrücke aus Holz und Eisen, vorne hängen drei Fallgitter-Zähne, Glut im Rachen;
Zinnen aus hellem Stein als Rückenkamm, breite Schwingen mit fast geradem Rand wie Burgbanner.
Gelenke: Neck, Neck2, Wing/WingTip, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.36, 0.38, 0.48),            # g   Schiefer
    light=(0.72, 0.73, 0.80),      # gl  Stein hell
    dark=(0.22, 0.22, 0.30),       # gd  Obsidian
    darker=(0.13, 0.12, 0.17),     # gdd Eisen
    belly=(0.78, 0.50, 0.26),      # b   Holz
    belly_dark=(0.52, 0.31, 0.16), # bd  Holz dunkel
    mouth=(0.90, 0.24, 0.14),      # p   Zunge, Flügelbanner
    mouth_dark=(0.50, 0.08, 0.06),
    eye=(1.0, 0.62, 0.12),         # am  Ofenglut
)


def kette(d, n, P, S, J, parent="Body", role="g", belly=None, fin=None, fin_h=0.5, fin_w=0.6, fin_th=0.14, fin_every=1):
    """Hals oder Schwanz entlang P (vom Rumpf weg): S = (Breite, Höhe) je Stück, J = Gelenk je Stück (wird angelegt).
    belly = Rolle der Platten an der Unter-/Vorderseite, fin = Rolle(n) der Rückenzacken."""
    last = parent
    for i in range(len(P) - 1):
        a, b, (w, h), j = P[i], P[i + 1], S[i], J[i]
        if j != last:
            d.joint(j, last, a)
            last = j
        u = norm(vsub(b, a))
        f = norm(cross((0, 1, 0), vmul(u, -1) if n == "ta" else u))       # Bauchseite
        d.beam(f"{n}{i}", a, b, w, h, role if isinstance(role, str) else role[i], j, up=vmul(f, -1), extend=0.24 * min(w, h))
        if belly:
            o = vmul(f, h / 2)
            d.beam(f"{n}u{i}", vadd(vlerp(a, b, 0.04), o), vadd(vlerp(a, b, 0.96), o), w * 0.66, h * 0.16 + 0.03,
                   belly if isinstance(belly, str) else belly[i % len(belly)], j, up=f)
        if fin and i % fin_every == 0:
            back = u if n == "ta" else vmul(u, -1)
            p = vadd(vlerp(a, b, 0.5), vmul(f, -0.42 * h))
            blade(d, f"{n}f{i}", p, vadd(p, vadd(vmul(f, -fin_h * (0.4 + 0.6 * h)), vmul(back, 0.42 * fin_h))), fin_w * (0.3 + 0.7 * h),
                  (0, 1, 0), fin_th, fin if isinstance(fin, str) else fin[(i // fin_every) % len(fin)], j)


def merlon(d, n, c, w, a, j):
    """Zinne: Steinblock mit zwei Zähnen (quer zum Rücken)."""
    R0 = pitch(a)
    d.add(f"{n}b", "box", (0.5, w, 0.34), c, R0, "gl", j)
    for sd, s in SIDES:
        d.add(f"{n}z{sd}", "box", (0.46, w * 0.36, 0.42), vadd(c, mvec(R0, (0, s * w * 0.32, 0.34))), R0, "gl", j)


def build():
    d = Dino("Blackgate", PAL, "Armored", 0.75)
    d.joint("Body", "Root", (-0.5, 0, 2.7))
    torso(d, [(-2.3, 0, 2.5), (-1.0, 0, 2.6), (0.55, 0, 3.0), (1.4, 0, 3.6)], [(1.6, 1.5), (1.45, 1.35), (2.15, 2.1), (1.4, 1.45)], belly="b", belly2="bd", keel=0.22)
    # kräftiger Hals nach oben
    N = smooth([(1.25, 0, 3.45), (2.05, 0, 4.15), (2.25, 0, 5.05), (2.85, 0, 5.75)], 5)
    kette(d, "ne", N, [(1.38, 1.4), (1.25, 1.28), (1.14, 1.16), (1.06, 1.08), (1.02, 1.02)], ["Neck", "Neck", "Neck2", "Neck2", "Neck2"], belly=("b", "bd"))
    k = dhead(d, (3.0, 0, 5.5), pitch(-4), 1.62, parent="Neck2", jaw_open=26, skull=(0.95, 1.0, 0.62), snout=(1.1, 0.8, 0.42),
              bridge=0.7, taper=0.94, nose="bump", brow=24, eye=1.05, eye_z=0.6, upper=0, lower=0, jaw=(0.97, 0.17), top="gd", lip="gdd",
              under="bd", cheek=False, socket="gdd")
    d.remove(lambda p: p.name in ("hjw", "hjb", "hju", "hto"))
    xe, L = k.a["xe"], k.a["chin"][0]
    for i in range(4):                                             # Unterkiefer = Zugbrücke
        k.box(f"br{i}", (L * 0.98, 0.205, 0.15), (L * 0.49, -0.3 + 0.2 * i, -0.08), "b" if i % 2 == 0 else "bd", jaw=True)
    for i, x in enumerate((0.45, 1.05)):
        k.box(f"be{i}", (0.12, 0.88, 0.22), (x, 0, -0.09), "gdd", jaw=True)
    k.box("bk", (0.18, 0.9, 0.26), (L - 0.05, 0, -0.07), "gdd", jaw=True)
    k.box("bt", (1.1, 0.32, 0.08), (0.75, 0, 0.03), "p", jaw=True)
    k.box("gm", (1.15, 0.56, 0.06), (0.75, 0, -0.03), "am")         # Glut im Rachen
    for sd, s in SIDES:
        k.blade(f"hf{sd}", (L - 0.1, s * 0.34, 0.0), (L + 0.02, s * 0.36, 0.46), 0.22, (0, 1, 0), 0.13, "w", jaw=True)
        for i in range(3):                                         # kurze Zähne an der Seite
            k.blade(f"zs{sd}{i}", (0.78 + 0.27 * i, s * 0.36, 0.03), (0.8 + 0.27 * i, s * 0.37, -0.24 - 0.04 * i), 0.17, (0, 1, 0), 0.1, "w")
    for i in range(3):                                             # Fallgitter nur vorne
        y = -0.26 + 0.26 * i
        k.box(f"gv{i}", (0.11, 0.11, 0.34), (xe - 0.05, y, -0.12), "gdd")
        k.fang(f"gw{i}", xe - 0.05, y, -0.27, 0.22, 0.15, lod=LOD_CORE)
    k.box("gx", (0.09, 0.72, 0.08), (xe - 0.05, 0, -0.12), "gdd")
    k.box("sy", (0.34, 0.92, 0.12), (0.0, 0, 0.66), "gl")           # Stirnzinnen
    for i in range(3):
        k.box(f"sz{i}", (0.3, 0.2, 0.22), (0.0, -0.34 + 0.34 * i, 0.8), "gl")
    for sd, s in SIDES:                                            # Hörner seitlich heraus und steil hoch
        H = smooth([k.p(q) for q in ((-0.12, 0.42 * s, 0.42), (-0.35, 0.95 * s, 0.5), (-0.5, 1.2 * s, 1.0), (-0.45, 1.1 * s, 1.65))], 4)
        tube(d, f"ho{sd}", H, [(0.48, 0.48), (0.42, 0.42), (0.33, 0.33), (0.22, 0.22)], "gdd", "Head")
        d.spike(f"hs{sd}", 0.2, 0.45, H[4], vsub(H[4], H[3]), "gl", "Head")
    # Zinnenkamm auf Hals, Rücken und Schwanz
    for i, (c, w, a, j) in enumerate((((0.45, 0, 4.2), 1.1, 24, "Body"), ((-1.55, 0, 3.45), 0.95, 5, "Body"))):
        merlon(d, f"zi{i}", c, w, a, j)
    for i, w in ((1, 0.95), (3, 0.8)):
        u = norm(vsub(N[i + 1], N[i]))
        c = vadd(vlerp(N[i], N[i + 1], 0.5), vmul((-u[2], 0, u[0]), (1.28, 0, 1.08)[i - 1] / 2 + 0.06))
        merlon(d, f"zn{i}", c, w, math.degrees(math.atan2(u[2], u[0])), "Neck" if i == 1 else "Neck2")
    # Banner-Schwingen
    bat_wing(d, (0.55, 0.95, 3.85), (0.0, 2.5, 5.5), (0.55, 4.2, 6.9), [(-0.9, 7.8, 8.2), (-2.4, 7.4, 6.2), (-3.2, 5.8, 4.6), (-3.0, 3.6, 3.6)], (-1.7, 0.7, 3.1),
             bone=0.34, th=0.09, sag=0.05, membrane="p", membrane2="pd", bone_role="g", finger_role="gdd", claw="gl", inner_sag=0.06)
    TP = [(-0.9, 7.8, 8.2), (-2.4, 7.4, 6.2), (-3.2, 5.8, 4.6), (-3.0, 3.6, 3.6)]
    for sd, s in SIDES:                                            # heller Saum wie bei einem Burgbanner
        for i in range(3):
            a, b, c = (mirror(p, s) for p in (TP[i], TP[i + 1], (0.55, 4.2, 6.9)))
            m = vlerp(vlerp(a, b, 0.5), c, 0.05)
            n = cross(vsub(a, c), vsub(b, c))
            for e, (p, q) in enumerate(((a, m), (m, b))):
                plate(d, f"bs{sd}{i}{e}", vlerp(p, c, 0.07), vlerp(q, c, 0.07), 0.4, 0.15, n, "gl", f"WingTip{sd}")
    # Schwanz mit eisernem Pfeil
    T = smooth([(-2.2, 0, 2.5), (-3.5, 0, 2.15), (-5.0, 0, 1.75), (-6.6, 0, 2.2)], 5)
    kette(d, "ta", T, [(1.25, 1.2), (1.02, 0.98), (0.82, 0.8), (0.62, 0.6), (0.44, 0.42)], ["Tail1", "Tail1", "Tail2", "Tail3", "Tail4"], belly="bd")
    for i, (c, w, a, j) in enumerate((((-2.9, 0, 3.0), 0.75, 12, "Tail1"), ((-4.0, 0, 2.55), 0.6, 10, "Tail2"))):
        merlon(d, f"zj{i}", c, w, a, j)
    for i, (x, y, z, n, r) in enumerate(((-8.3, 0, 2.95, (0, 1, 0), "gdd"), (-7.2, 0.95, 2.45, (0.25, 0, 1), "gl"), (-7.2, -0.95, 2.45, (0.25, 0, 1), "gl"),
                                         (-7.0, 0, 3.35, (0, 1, 0), "gl"))):
        blade(d, f"tp{i}", (-6.35, y * 0.25, 2.14), (x, y, z), 0.7, n, 0.26, r, "Tail4")
    drake_legs4(d, -1.95, 0.7, 0.98, 2.55, w=1.15, wf=1.1, dark="gd", nail="gl", claw=0.3)
    for sd, s in SIDES:                                            # Mauersteine auf Schulter und Schenkel
        for i, (x, z) in enumerate(((0.0, 0.32), (-0.3, 0.0), (0.32, 0.0))):
            d.box(f"st{sd}{i}", (0.5, 0.16, 0.24), (0.8 + x, 1.5 * s, 2.45 + z), "gd", f"FrontUpper{sd}")
            d.box(f"su{sd}{i}", (0.5, 0.16, 0.24), (-1.75 + x, 1.53 * s, 2.4 + z), "gd", f"LegUpper{sd}")
    return finish(d, first=("lto", "lcl", "vto", "vcl", "neu", "tb", "bs", "st", "su"), never=("ho", "zi", "zj", "zn", "hsk"))

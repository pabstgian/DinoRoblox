"""Cornukhan – Feuer-Insel, Mythic, Grösse 9. Geduckter Kriegsdrache, der zum Sturmangriff ansetzt.

Erkennungsmerkmal: EIN gewaltiges Stierhorn-Paar (seitlich heraus, dann nach vorne oben) mit Goldringen und Glutspitzen; hohe
Schultern, vorgestreckter Kopf, die alte Lava-Axt sitzt als Doppelklinge am Schwanz. Steil aufgestellte Schwingen mit Goldfingern.
Gelenke zusätzlich: Neck, Neck2, Wing/WingTip, Tail1..4.
"""
from dragons._bausteine import *

PAL = palette(
    (0.72, 0.32, 0.18),            # g   Rostrot
    light=(0.88, 0.50, 0.26),      # gl  helle Muskelplatten
    dark=(0.62, 0.13, 0.13),       # gd  Weinrot
    darker=(0.20, 0.14, 0.18),     # gdd Obsidian
    belly=(0.98, 0.84, 0.62),      # b   Sand
    belly_dark=(1.0, 0.74, 0.20),  # bd  Gold
    mouth=(0.95, 0.42, 0.34),
    eye=(1.0, 0.52, 0.08),         # am  Lava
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


def build():
    d = Dino("Cornukhan", PAL, "Ceratopsian", 0.61)
    d.joint("Body", "Root", (-0.3, 0, 2.7))
    # Rumpf: gewaltige Schultern, abfallender Rücken
    torso(d, [(-2.3, 0, 2.3), (-1.1, 0, 2.5), (0.4, 0, 3.05), (1.5, 0, 3.3)], [(1.4, 1.3), (1.25, 1.2), (2.2, 2.2), (1.4, 1.45)],
          belly="b", keel=0.2)
    for sd, s in SIDES:                                            # Kriegspanzer: Schulterplatte mit Goldrand
        d.box(f"sp{sd}", (1.3, 0.3, 1.25), (0.45, 1.12 * s, 3.45), "gdd", rot=mmul(roll(-20 * s), pitch(12)))
        d.box(f"sq{sd}", (1.42, 0.2, 0.24), (0.42, 1.27 * s, 2.86), "bd", rot=mmul(roll(-20 * s), pitch(12)))
        gem(d, f"sr{sd}", (0.45, 1.27 * s, 3.5), (0, 0, 1), (0, s, -0.35), 0.62, 0.16, "am")
        for i, (x, y, z, w, h, a) in enumerate(((-0.55, 0.88, 2.75, 0.62, 0.95, 12), (-1.95, 0.72, 2.5, 0.75, 0.7, 4))):       # helle Muskelplatten
            d.box(f"mu{sd}{i}", (w, 0.2, h), (x, y * s, z), "gl", rot=pitch(a))
    for i, (x, z, h) in enumerate(((0.75, 4.2, 1.0), (0.0, 4.05, 1.15), (-0.75, 3.55, 0.95), (-1.45, 3.15, 0.75), (-2.1, 2.95, 0.6))):
        blade(d, f"zr{i}", (x, 0, z - 0.25), (x - 0.55, 0, z + h * 0.8), 0.8, (0, 1, 0), 0.26, "gdd")
    # Hals: Stiernacken, aus den Schultern hoch und zum Angriff nach vorne geneigt
    N = smooth([(1.3, 0, 3.35), (2.1, 0, 4.2), (3.0, 0, 4.7), (3.8, 0, 4.6)], 4)
    kette(d, "ne", N, [(1.4, 1.45), (1.25, 1.3), (1.1, 1.15), (1.0, 1.02)], ["Neck", "Neck", "Neck2", "Neck2"], belly="b", fin="gdd", fin_h=0.8,
          fin_w=0.75, fin_th=0.24)
    d.beam("hb", vlerp(N[1], N[2], 0.35), vlerp(N[1], N[2], 0.75), 1.42, 1.5, "bd", "Neck")      # Goldreif
    k = dhead(d, (3.9, 0, 4.25), pitch(-12), 1.6, parent="Neck2", jaw_open=18, skull=(0.95, 0.96, 0.7), snout=(1.0, 0.7, 0.42),
              bridge=0.8, taper=0.86, nose="bump", brow=28, eye=1.0, upper=4, lower=3, tooth=0.15, fang=1.3, top="gd", lip="gdd", under="b",
              cheek=False)
    for sd, s in SIDES:
        H = smooth([k.p(q) for q in ((-0.1, 0.36 * s, 0.55), (-0.3, 1.0 * s, 0.85), (-0.1, 1.55 * s, 1.3), (0.5, 1.7 * s, 1.85), (1.2, 1.4 * s, 2.3))], 6)
        tube(d, f"ho{sd}", H, [(0.72, 0.72), (0.66, 0.66), (0.58, 0.58), (0.48, 0.48), (0.38, 0.38), (0.26, 0.26)], "gdd", "Head")
        d.spike(f"hs{sd}", 0.24, 0.6, H[6], vsub(H[6], H[5]), "am", "Head")
        d.beam(f"hr{sd}", vlerp(H[0], H[1], 0.62), H[1], 0.84, 0.84, "bd", "Head")
        d.beam(f"ht{sd}", vlerp(H[2], H[3], 0.6), H[3], 0.66, 0.66, "bd", "Head")
        k.blade(f"oh{sd}", (-0.22, 0.42 * s, 0.25), (-0.85, 0.95 * s, 0.1), 0.34, (0.3, 0, 1), 0.12, "g")
    # Schwingen steil aufgestellt, Finger aus Gold
    bat_wing(d, (0.35, 0.95, 3.9), (-0.6, 2.3, 6.1), (0.1, 3.7, 8.0), [(-1.2, 6.2, 11.0), (-3.4, 7.0, 9.1), (-4.6, 6.3, 6.7), (-4.1, 4.2, 4.6)],
             (-1.5, 0.6, 3.1), bone=0.36, th=0.08, sag=0.24, membrane="gd", membrane2="g", bone_role="gdd", finger_role="bd", claw="b", inner_sag=0.2)
    # Beine: vorne breit und tief, hinten zum Absprung geknickt
    drake_legs4(d, -1.95, 0.7, 0.95, 2.4, w=1.2, wf=1.25, dark="gdd", nail="b", claw=0.32, stance=1.18, toes=3)
    # Schwanz mit Lava-Axt
    T = smooth([(-2.2, 0, 2.3), (-3.6, 0, 1.85), (-5.0, 0, 1.75), (-6.2, 0, 2.3), (-7.0, 0, 3.3)], 6)
    kette(d, "ta", T, [(1.1, 1.05), (0.92, 0.88), (0.75, 0.72), (0.58, 0.56), (0.44, 0.44), (0.34, 0.34)],
          ["Tail1", "Tail1", "Tail2", "Tail2", "Tail3", "Tail4"], fin="gdd", fin_h=0.6, fin_w=0.8, fin_th=0.2, fin_every=2)
    u = norm(vsub(T[6], T[5]))
    q = (-u[2], 0, u[0])
    c = vadd(T[6], vmul(u, 0.35))
    d.beam("ax", vadd(T[6], vmul(u, -0.3)), vadd(T[6], vmul(u, 1.0)), 0.4, 0.4, "bd", "Tail4")
    for i, e in enumerate((1, -1)):                                # Doppelklinge mit glühender Schneide
        A, D = vadd(c, vadd(vmul(q, 0.1 * e), vmul(u, 0.32))), vadd(c, vadd(vmul(q, 0.1 * e), vmul(u, -0.28)))
        B, C = vadd(c, vadd(vmul(q, 1.25 * e), vmul(u, 1.05))), vadd(c, vadd(vmul(q, 1.25 * e), vmul(u, -0.85)))
        tri(d, f"ay{i}", A, B, C, 0.22, "gdd", "Tail4")
        tri(d, f"ax{i}", A, D, C, 0.22, "gdd", "Tail4")
        M = vadd(c, vadd(vmul(q, 1.62 * e), vmul(u, 0.1)))
        tri(d, f"az{i}", B, C, M, 0.2, "am", "Tail4")
    d.spike("aw", 0.36, 0.8, vadd(T[6], vmul(u, 0.95)), u, "am", "Tail4")
    return finish(d, first=("lto", "lcl", "vto", "vcl", "neu", "tb", "hlt", "hut"), never=("ho", "a", "hsk"))

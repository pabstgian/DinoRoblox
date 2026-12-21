"""Templargon – Tempel-Insel, Legendary, Grösse 7. Sitzender Wächterdrache in Bronzerüstung.

Erkennungsmerkmal: sitzt aufrecht wie eine Tempelstatue, Brust heraus, zwei halb offene Flügel, runder Brustschild mit
leuchtendem Kern, Schulterplatten und Beinschienen mit Stufenmuster, Kinnbart. Gelenke: Tail1..4, Neck, Neck2, Wing/WingTip.
"""
from dragons._bausteine import *

PAL = palette(
    (0.76, 0.29, 0.21),            # g   Terrakottarot
    light=(0.98, 0.74, 0.34),      # gl  Bronze hell
    dark=(0.55, 0.18, 0.17),       # gd  Dunkelrot
    darker=(0.30, 0.13, 0.13),     # gdd
    belly=(0.16, 0.58, 0.54),      # b   Patina-Türkis (Tücher, Flughaut)
    belly_dark=(0.80, 0.50, 0.20), # bd  Bronze dunkel
    mouth=(0.92, 0.42, 0.42),
    teeth=(0.98, 0.90, 0.72),      # w   Elfenbein (Hörner, Bauchplatten, Krallen)
    eye=(1.0, 0.90, 0.40),         # am  Goldlicht
)


def disc(d, name, f, r, th, role, j, n=2):
    """Runde Scheibe aus gekreuzten Quadern (Achse = lokal X des Rahmens)."""
    for i, a in enumerate((0, 45) if n == 2 else (0, 30, 60)):
        for q in range(2):
            w = r * 2 * math.cos(math.radians(22.5)) if n == 2 else r * 1.93
            h = r * 2 * math.sin(math.radians(22.5))
            d.box(f"{name}{i}{q}", (th, w if q == 0 else h, h if q == 0 else w), (0, 0, 0), role, j, frame=f, rot=roll(a))


def build():
    d = Dino("Templargon", PAL, "Sauropod", 1.1)
    d.joint("Body", "Root", (-0.7, 0, 1.6))
    f = Frame((-0.45, 0, 2.05), pitch(56))                     # Rücken: lokal X = nach vorne oben
    d.box("bo", (1.7, 1.45, 1.35), (-0.55, 0, 0.0), "g", frame=f)
    d.box("ch", (1.55, 1.6, 1.45), (0.75, 0, 0.0), "g", frame=f)
    d.box("cb", (1.1, 1.2, 0.3), (0.8, 0, 0.78), "gd", frame=f)
    for i in range(3):                                         # Bauchplatten unter dem Brustschild
        d.box(f"bp{i}", (0.34, 0.9 + 0.05 * i, 0.16), (-0.75 + 0.36 * i, 0, -0.7), "w", frame=f)
    for i in range(4):                                         # Rückenzacken mit Bronzesockel
        a = f.p((-1.2 + 0.62 * i, 0, 0.6 if i < 2 else 0.85))
        blade(d, f"rz{i}", a, vadd(a, f.dir((-0.45, 0, 0.62))), 0.6, (0, 1, 0), 0.18, "b")
    # Hinterbeine: angewinkelt, sitzt auf den Keulen
    for sd, s in SIDES:
        H, K, F = (-0.95, 0.72 * s, 0.95), (-0.1, 1.05 * s, 1.05), (-0.45, 1.08 * s, 0.2)
        ju, jl, jf = f"LegUpper{sd}", f"LegLower{sd}", f"Foot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
        d.box(f"ke{sd}", (1.5, 0.72, 1.25), (-0.72, 0.92 * s, 0.86), "g", ju, rot=pitch(14))
        d.box(f"kf{sd}", (1.1, 0.8, 0.9), (-0.7, 0.92 * s, 0.86), "g", ju, rot=pitch(14 + 45))
        d.box(f"ks{sd}", (0.52, 0.86, 0.52), (-0.66, 0.92 * s, 0.94), "gl", ju, rot=pitch(59))
        d.beam(f"us{sd}", K, F, 0.5, 0.52, "g", jl, up=(1, 0, 0), extend=0.2)
        d.box(f"fu{sd}", (1.2, 0.66, 0.32), vadd(F, (0.42, 0, -0.04)), "gd", jf)
        for i in range(3):
            d.spike(f"fc{sd}{i}", 0.2, 0.42, vadd(F, (0.98, (i - 1) * 0.21, -0.08)), (1, 0, -0.12), "w", jf)
        # Vorderbeine: gerade Säulen mit Bronzeschienen
        H, K, F = (0.45, 0.72 * s, 2.7), (0.62, 0.74 * s, 1.45), (0.75, 0.74 * s, 0.2)
        ju, jl, jf = f"FrontUpper{sd}", f"FrontLower{sd}", f"FrontFoot{sd}"
        d.joint(ju, "Body", H), d.joint(jl, ju, K), d.joint(jf, jl, F)
        d.beam(f"vo{sd}", H, K, 0.62, 0.68, "g", ju, up=(1, 0, 0), extend=0.3)
        d.beam(f"vu{sd}", K, F, 0.52, 0.54, "g", jl, up=(1, 0, 0), extend=0.15)
        d.beam(f"vs{sd}", vlerp(K, F, 0.12), vlerp(K, F, 0.86), 0.62, 0.64, "gl", jl, up=(1, 0, 0))
        for i in range(2):                                     # Stufenmuster
            d.beam(f"vr{sd}{i}", vlerp(K, F, 0.14 + 0.52 * i), vlerp(K, F, 0.28 + 0.52 * i), 0.7, 0.72, "bd", jl, up=(1, 0, 0))
        d.box(f"vk{sd}", (0.24, 0.24, 0.24), vadd(vlerp(K, F, 0.45), (0.3, 0, 0)), "am", jl, rot=roll(45))
        d.box(f"vf{sd}", (0.86, 0.66, 0.32), vadd(F, (0.2, 0, -0.04)), "gd", jf)
        for i in range(3):
            d.spike(f"vc{sd}{i}", 0.2, 0.4, vadd(F, (0.58, (i - 1) * 0.21, -0.08)), (1, 0, -0.12), "w", jf)
        # Schulterplatten: drei Stufen
        for i, (w, h, r) in enumerate(((1.15, 0.36, "gl"), (0.95, 0.34, "bd"), (0.72, 0.32, "gl"))):
            d.box(f"sp{sd}{i}", (w, 0.24, h), (0.42 + 0.03 * i, (0.96 + 0.08 * (2 - i)) * s, 3.2 - 0.32 * i), r, "Body", rot=roll(-10 * s))

    # Brustschild: runde Bronzescheibe mit leuchtendem Kern
    fs = Frame((1.05, 0, 2.35), pitch(-8))
    disc(d, "bs", fs, 0.88, 0.2, "bd", "Body")
    disc(d, "bt", Frame(fs.p((0.08, 0, 0)), fs.r), 0.68, 0.2, "gl", "Body")
    for i in range(4):                                         # Tempelmuster: vier Winkel
        a = 45 + 90 * i
        d.box(f"bm{i}", (0.12, 0.42, 0.12), fs.p((0.2, 0.44 * math.cos(math.radians(a)), 0.44 * math.sin(math.radians(a)))), "b", "Body",
              rot=mmul(fs.r, roll(a + 90)))
    d.box("bk1", (0.2, 0.42, 0.42), fs.p((0.2, 0, 0)), "am", "Body", rot=mmul(fs.r, roll(45)))
    d.box("bk2", (0.26, 0.26, 0.26), fs.p((0.22, 0, 0)), "am", "Body", rot=fs.r)
    # Hals: gebogen, mit Bronzeringen
    N = [(0.35, 0, 3.15), (0.55, 0, 3.95), (0.95, 0, 4.7)]
    d.joint("Neck", "Body", N[0]), d.joint("Neck2", "Neck", N[1])
    for i, (w, j) in enumerate(((0.95, "Neck"), (0.78, "Neck2"))):
        d.beam(f"ne{i}", N[i], N[i + 1], w, w, "g", j, up=(-1, 0, 0), extend=0.3)
        d.beam(f"nr{i}", vlerp(N[i], N[i + 1], 0.36), vlerp(N[i], N[i + 1], 0.64), w * 1.14, w * 1.14, "gl" if i else "bd", j, up=(-1, 0, 0))
        a = vadd(vlerp(N[i], N[i + 1], 0.8), (-0.35, 0, 0))
        blade(d, f"nz{i}", a, vadd(a, (-0.6, 0, 0.3)), 0.5, (0, 1, 0), 0.16, "b", j)
    # Kopf: Bronzehelm mit Stirnplatte, nach hinten gebogene Hörner, Kinnbart
    k = dhead(d, (1.02, 0, 4.6), pitch(-3), 1.32, parent="Neck2", jaw_open=11, skull=(0.95, 0.9, 0.68), snout=(0.92, 0.62, 0.36),
              bridge=0.7, taper=0.84, nose="bump", brow=17, eye=1.15, upper=3, lower=2, tooth=0.13, fang=1.3, top="gd", lip="gd", cheek=False,
              socket="gdd", under="w")
    k.box("he", (0.72, 0.66, 0.14), (0.02, 0, 0.74), "gl")
    k.box("hs", (0.5, 0.34, 0.1), (0.72, 0, 0.62), "gl", r=pitch(-26))
    k.box("hg", (0.12, 0.2, 0.2), (0.5, 0, 0.8), "am", r=roll(45))
    k.blade("hc", (0.2, 0, 0.75), (-0.75, 0, 1.4), 0.62, (0, 1, 0), 0.14, "b")
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.1, s * 0.36, 0.55), (-0.75, s * 0.55, 0.45), 1.5, 0.25, 3, 24, (0, -1, 0), "w", "gl")
        k.box(f"wp{sd}", (0.5, 0.08, 0.36), (-0.05, s * 0.48, 0.2), "bd")
        k.blade(f"oh{sd}", (-0.22, s * 0.48, 0.2), (-0.85, s * 0.85, 0.1), 0.4, (0.2, s, 0.4), 0.1, "gd")
    for i, (y, L) in enumerate(((0, 1.05), (0.17, 0.75), (-0.17, 0.75))):         # Kinnbart
        k.blade(f"kb{i}", (0.98 - 0.12 * (i > 0), y, -0.2), (0.78, y * 1.6, -0.2 - L), 0.3, (1, 0, 0.2), 0.14, "w" if i == 0 else "gl", jaw=True)
    # Flügel: gross, halb offen, Bronzegelenke
    bat_wing(d, (-0.15, 0.6, 3.25), (-0.75, 1.7, 4.35), (-0.45, 2.55, 5.75), [(-0.75, 4.4, 5.0), (-1.2, 4.0, 3.3), (-1.45, 2.85, 2.2)],
             (-1.05, 0.55, 2.0), bone=0.24, th=0.08, sag=0.2, inner_sag=0.22, membrane="b", membrane2="b", bone_role="g", finger_role="gl", claw="w")
    # Schwanz: liegt im Bogen um die linke Seite nach vorne
    T = [(-1.3, 0, 0.85), (-2.2, 0.15, 0.5), (-2.75, 0.95, 0.38), (-2.35, 1.9, 0.33), (-1.4, 2.35, 0.28), (-0.5, 2.25, 0.24)]
    J = ["Tail1", "Tail2", "Tail3", "Tail3", "Tail4"]
    for i, t in enumerate((0, 1, 2, 4)):
        d.joint(f"Tail{i + 1}", f"Tail{i}" if i else "Body", T[t])
    tube(d, "ta", T, [(0.85, 0.78), (0.7, 0.62), (0.58, 0.52), (0.48, 0.42), (0.36, 0.34)], "g", J)
    for i in (1, 3):
        a, b = vlerp(T[i], T[i + 1], 0.35), vlerp(T[i], T[i + 1], 0.6)
        d.beam(f"tr{i}", a, b, 0.84 - 0.13 * i, 0.76 - 0.11 * i, "gl", J[i])
    gem(d, "te", (0.0, 2.1, 0.26), (1, -0.2, 0), (0, 0, 1), 1.1, 0.24, "gl", "Tail4")
    gem(d, "tg", (0.0, 2.1, 0.36), (1, -0.2, 0), (0, 0, 1), 0.5, 0.2, "am", "Tail4")
    return finish(d, never=("bs", "ho"))

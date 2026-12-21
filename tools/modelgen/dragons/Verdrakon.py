"""Verdrakon – Tempel-Insel, Legendary, Grösse 7. Klassischer Drache: 4 Beine, 2 breite Flughaut-Flügel.

Erkennungsmerkmal: eine kleine Tempelruine auf dem Rücken (Stufen, Säulen, halber Giebel) und abgebrochene
Sandstein-Säulen statt Rückenstacheln an Hals und Schwanz. Der Schwanz endet in einer Säulentrommel mit
Kapitell (Angriff: Säulenhieb). Jadegrün mit Sandstein, Ranken und türkisen Runen.
"""
from dragons._bausteine import *

PAL = palette(
    (0.27, 0.56, 0.33),            # g   Jadegrün
    light=(0.55, 0.74, 0.32),      # gl  Moos, Flughaut
    dark=(0.16, 0.38, 0.25),       # gd  dunkles Grün
    darker=(0.33, 0.24, 0.16),     # gdd dunkler Stein, Augenhöhle
    belly=(0.90, 0.78, 0.53),      # b   Sandstein
    belly_dark=(0.72, 0.57, 0.35), # bd  Sandstein Schatten
    eye=(0.30, 0.95, 0.82),        # am  türkise Runen + Augen
)


def column(d, name, base, up, h, w, j, broken=False, foot=True):
    """Säule: Sockel, Schaft, Kapitell (oder schräg abgebrochen)."""
    R0 = rot_to_dir(up)
    u = norm(up)
    if foot:
        d.add(name + "b", "box", (w * 1.5, w * 1.5, w * 0.35), vadd(base, vmul(u, w * 0.15)), R0, "bd", j)
    d.add(name + "s", "box", (w, w, h), vadd(base, vmul(u, h / 2)), R0, "b", j)
    if broken:
        d.add(name + "x", "wedge", (w, w, w * 0.7), vadd(base, vmul(u, h + w * 0.34)), R0, "b", j)
    else:
        d.add(name + "k", "box", (w * 1.55, w * 1.55, w * 0.4), vadd(base, vmul(u, h + w * 0.1)), R0, "bd", j)


def build():
    d = Dino("Verdrakon", PAL, "Sauropod", 1.0)
    # Wirbelsäule: hoher S-Hals, breiter Rumpf, langer Schwanz
    pts = [(-6.0, 1.15), (-5.2, 0.95), (-4.3, 0.95), (-3.4, 1.2), (-2.5, 1.62), (-1.7, 2.05),
           (-0.8, 2.25), (0.3, 2.25), (1.35, 2.35),
           (1.95, 2.95), (2.3, 3.7), (2.75, 4.3)]
    wh = [(0.26, 0.26), (0.36, 0.36), (0.5, 0.5), (0.7, 0.68), (0.95, 0.9),
          (1.3, 1.25), (1.45, 1.4), (1.35, 1.35), (0.95, 0.95), (0.74, 0.76), (0.62, 0.64)]
    spine(d, pts, wh, 5, 3, 3, tail_joints=3, belly_from=2, stripes_on=(), scales_on=(), muscles_on=(),
          hip_u=0.1, shoulder_u=0.88, profile="keel", profile_on=("body",), top_stripe=True, keel_h=0.14)
    d.remove(lambda p: "bp" in p.name and not p.joint.startswith("Neck"))

    k = dhead(d, vadd(d.anchors["neck_end"], (0.12, 0, -0.12)), pitch(-8), 1.12, parent="Neck3", jaw_open=17,
              skull=(0.95, 0.88, 0.66), snout=(1.05, 0.6, 0.36), bridge=0.6, upper=4, lower=3, brow=18)
    for sd, s in SIDES:
        k.horn(f"ho{sd}", (-0.15, s * 0.28, 0.62), (-0.75, s * 0.2, 0.62), 1.35, 0.23, 3, 14, (0, -1, 0), "bd", "b")
        k.horn(f"hc{sd}", (-0.2, s * 0.42, 0.2), (-1, s * 0.5, 0.1), 0.6, 0.15, 1, 0, role="bd", tip_role="b")
        k.blade(f"ea{sd}", (-0.12, s * 0.42, 0.42), (-0.75, s * 1.0, 0.72), 0.42, (0.4, s * 0.3, 1), 0.05, "gl")
    k.box("rune", (0.2, 0.2, 0.07), (0.7, 0, 0.6), "am", r=rot(pitch(-24), yaw(45)))
    for t, (x, h) in enumerate(((1.3, 0.13), (1.05, 0.1))):
        k.blade(f"ns{t}", (x - 0.1, 0, 0.44), (x - 0.24, 0, 0.44 + h * 2.2), 0.24, (0, 1, 0), 0.08, "bd", lod=LOD_DETAIL)

    # Beine
    for sd, s in SIDES:
        k1 = 0.18 * s
        stump_leg(d, sd, s, (-0.85 - k1, 0.72, 1.95), (-0.72 - k1, 0.84, 1.05), (-1.0 - k1, 0.84, 0.14), 0.82)
        stump_leg(d, sd, s, (1.25 + k1, 0.66, 2.0), (1.02 + k1, 0.78, 1.1), (1.2 + k1, 0.78, 0.14), 0.7,
                  names=("FrontUpper", "FrontLower", "FrontFoot"), pre="f")

    # Flügel: breit und hoch, ganz vorne an der Schulter, damit die Ruine von der Seite sichtbar bleibt
    bat_wing(d, (1.3, 0.55, 2.85), (1.05, 1.75, 4.2), (1.55, 2.75, 5.15),
             [(1.15, 5.9, 6.0), (-0.1, 5.6, 4.3), (-0.75, 4.2, 3.1), (-0.65, 2.6, 2.6)],
             (0.1, 0.62, 2.8), bone=0.19, sag=0.24, membrane="gl", finger_role="gd")

    # Ruine auf dem Rücken: 2 Stufen, 3 Säulenpaare, vorne Gebälk mit halbem Giebel
    z = 2.98
    xr = -0.55
    d.box("ru1", (2.5, 1.42, 0.18), (xr, 0, z), "bd")
    d.box("ru2", (2.15, 1.16, 0.18), (xr, 0, z + 0.16), "b")
    zt = z + 0.24
    X = (xr + 0.8, xr, xr - 0.8)
    H = 1.35
    for i, (x, y, h, br) in enumerate(((X[0], 0.42, H, False), (X[0], -0.42, H, False), (X[1], 0.42, H, False),
                                       (X[1], -0.42, H, False), (X[2], 0.42, 0.55, True), (X[2], -0.42, 1.0, True))):
        column(d, f"col{i}", (x, y, zt), (0, 0, 1), h, 0.24, "Body", br)
    zg = zt + H + 0.17
    d.box("arch", (0.36, 1.26, 0.2), (X[0], 0, zg), "b")
    for sd, s in SIDES:
        d.box(f"archs{sd}", (1.05, 0.3, 0.2), (X[0] - 0.55, 0.42 * s, zg), "b")
    # halber Giebel: ein Keil steht noch, der andere ist abgebrochen
    d.box("gib1", (0.66, 0.34, 0.5), (X[0], 0.3, zg + 0.34), "b", rot=GABLE_L, shape="wedge")
    d.box("gib2", (0.3, 0.34, 0.24), (X[0], -0.13, zg + 0.22), "bd", rot=GABLE_R, shape="wedge")
    d.box("altar", (0.44, 0.4, 0.42), (X[1], 0, zt + 0.2), "bd")
    d.box("orb", (0.3, 0.3, 0.3), (X[1], 0, zt + 0.72), "am", rot=rot(roll(45), pitch(35)))
    # Ranken und Moos
    for i, (a, b) in enumerate((((X[0], 0.58, zg), (X[0], 0.58, zt + 0.45)), ((X[1] - 0.3, -0.59, zg + 0.05),
                                (X[1] - 0.3, -0.59, zt + 0.75)))):
        d.beam(f"vine{i}", a, b, 0.12, 0.07, "gl")
    for i, (x, y, w) in enumerate(((xr + 1.0, 0.0, 0.4), (xr - 0.95, 0.1, 0.5))):
        d.box(f"moss{i}", (w, 0.5, 0.08), (x, y, zt), "gl")
    d.box("moss2", (0.42, 0.36, 0.1), (X[0] - 0.75, -0.42, zg + 0.12), "gl")

    # Säulen als Rückenstacheln (Hals und Schwanz)
    for i, (kind, u, h, w, br) in enumerate((("neck", 0.2, 0.6, 0.2, True), ("neck", 0.52, 0.5, 0.17, False),
                                             ("neck", 0.82, 0.4, 0.14, True), ("tail", 0.93, 0.62, 0.21, False),
                                             ("tail", 0.76, 0.54, 0.18, True), ("tail", 0.59, 0.44, 0.15, False),
                                             ("tail", 0.42, 0.34, 0.13, True))):
        q = along(d, kind, u)
        up = q["frame"].dir((-0.28, 0, 1))
        column(d, f"sp{i}", d.spine.top(kind, u, -0.03), up, h, w, q["joint"], br, foot=False)
    # Schwanzkeule: Säulentrommel
    q = along(d, "tail", 0.0)
    fr = Frame(q["pos"], pitch(q["a"]))
    j = d.spine.last_tail_joint
    d.box("cl1", (0.2, 0.62, 0.62), (0.14, 0, 0), "bd", j, frame=fr)
    d.box("cl2", (0.75, 0.46, 0.46), (-0.3, 0, 0), "b", j, frame=fr)
    d.box("cl3", (0.22, 0.7, 0.7), (-0.74, 0, 0), "bd", j, frame=fr)
    d.box("cl4", (0.12, 0.5, 0.5), (-0.9, 0, 0), "b", j, frame=fr)
    d.box("clr", (0.2, 0.5, 0.2), (-0.3, 0, 0), "am", j, frame=fr, rot=pitch(45))
    # Runen an den Flanken
    for sd, s in SIDES:
        for i, u in enumerate((0.25, 0.55, 0.82)):
            q = along(d, "body", u)
            d.box(f"ru{sd}{i}", (0.2, 0.05, 0.2), (0, s * (q["w"] / 2 + 0.02), 0.05), "am", q["joint"], frame=q["frame"],
                  rot=pitch(45))
    for p in d.parts:   # DinoArt malt auf Rumpfteile namens s<Zahl> Streifen; Drachen tragen ihr eigenes Muster
        if p.joint == "Body" and p.name[:1] == "s" and p.name[1:].isdigit():
            p.name = "rumpf" + p.name[1:]
    return finish(d, first=("vine", "moss", "gib2"), never=("col", "arch", "hho"))

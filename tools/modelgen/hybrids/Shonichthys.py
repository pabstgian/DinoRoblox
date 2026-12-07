"""Shonichthys – Hybrid aus Shonisaurus und Ichthyosaurus (Stärke: viel HP). Bauplan MarineReptile.

Konzept: riesiger Wal-Fischsaurier im Orca-Look: tiefer, hängender Walrumpf, runder Melonenkopf mit langer
Nadelschnauze und Riesenauge, zwei Rückenflossen hintereinander, weisse Buckelwal-Flossen, Halbmond-Fluke.

Eltern-Merkmale:
- Shonisaurus: hoher Walrumpf mit hängendem Bauch, Kehlfurchen an Unterkiefer und Kehle, sehr lange
  Flossenpaare (vorne und hinten fast gleich lang), schwere Halbmond-Fluke mit grösserem unteren Lappen,
  Riesengrösse.
- Ichthyosaurus: runder Melonen-Schädel mit abgesetzter Nadelschnauze, riesiges Auge mit hellem Skleralring,
  dreieckige Hai-Rückenflosse, Gegenschattierung.
Hybrid-Eigenheit: ZWEI Rückenflossen hintereinander (grosse Hai-Flosse auf dem Rücken + zweite am
Schwanzstiel), weisse Buckelwal-Flossen, Höcker-Knubbel auf der Schnauze, heller Orca-Sattel.
Eigene Palette: Nachtblau-Schiefer mit Schneeweiss (Orca), Eis-Auge.
"""
from lib import *


# ---------------------------------------------------------------- Kopf (nach Ichthyosaurus, grösser + Kehlfurchen)
def melon_head(d, scale=1.0, jaw_open=10.0, tilt=0.0):
    """Melonen-Schädel + Nadelschnauze + Riesenauge mit Skleralring (Ichthyosaurus), dazu Kehlfurchen am
    Unterkiefer (Shonisaurus) und Höcker auf der Schnauze (Hybrid)."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=0.75, at_offset=(-0.1, 0.0, -0.12),
                 head_pivot=(0.05, 0.0, 0.08))
    hk.box("cran", (1.0, 0.9, 0.8), (0.3, 0, 0.28), "g")
    hk.box("crantop", (0.75, 0.66, 0.14), (0.28, 0, 0.72), "g")
    hk.box("cranback", (0.34, 0.74, 0.66), (-0.2, 0, 0.26), "g")
    hk.box("capetop", (0.85, 0.4, 0.05), (0.25, 0, 0.8), "gd")
    hk.box("forehead", (0.38, 0.56, 0.42), (0.9, 0, 0.32), "g")
    hk.box("rostrum", (1.75, 0.3, 0.2), (1.9, 0, 0.14), "g")
    hk.box("rosttop", (1.65, 0.16, 0.04), (1.85, 0, 0.255), "gd")
    hk.box("rosttip", (0.22, 0.22, 0.16), (2.82, 0, 0.12), "gd")
    hk.box("roof", (2.2, 0.24, 0.04), (1.7, 0, 0.03), "p")
    for k, x in enumerate((1.35, 1.75, 2.15)):
        hk.box(f"tuber{k}", (0.12, 0.14, 0.07), (x, 0, 0.29), "gdd", uniform=True)
    for side, s in SIDES:
        hk.box(f"nos{side}", (0.1, 0.04, 0.05), (1.08, 0.15 * s, 0.22), "k", lod=LOD_DETAIL)
        hk.box(f"lip{side}", (1.75, 0.03, 0.05), (1.9, 0.155 * s, 0.06), "bd")
        hk.box(f"cheek{side}", (0.55, 0.04, 0.24), (0.35, 0.46 * s, 0.06), "b")
        y = 0.46
        hk.box(f"sock{side}", (0.66, 0.04, 0.58), (0.42, s * y, 0.42), "gdd", stretch=False)
        hk.box(f"ring{side}", (0.54, 0.05, 0.48), (0.42, s * (y + 0.012), 0.42), "b", stretch=False)
        hk.box(f"eye{side}", (0.38, 0.06, 0.34), (0.42, s * (y + 0.022), 0.42), "am", stretch=False)
        hk.box(f"pup{side}", (0.16, 0.07, 0.22), (0.44, s * (y + 0.03), 0.42), "k", stretch=False)
        hk.box(f"shine{side}", (0.05, 0.075, 0.05), (0.37, s * (y + 0.034), 0.5), "w", stretch=False,
               lod=LOD_DETAIL)
        hk.set_anchor(f"eye_{side}", (0.42, s * y, 0.44), stretch=False)
        teeth_row(hk, f"ut{side}", 1.2, 2.65, 6, 0.12 * s, 0.03, (0.09, 0.12, 0.1), 0.04, True, tilt_scale=0.3)
    # Unterkiefer mit Kehlfurchen
    hk.box("jaw", (2.6, 0.28, 0.15), (1.5, 0, -0.07), "g", jaw=True)
    hk.box("jawbase", (0.9, 0.7, 0.26), (0.38, 0, -0.1), "g", jaw=True)
    hk.box("jawin", (2.35, 0.2, 0.03), (1.5, 0, 0.01), "pd", jaw=True)
    hk.box("tongue", (0.9, 0.16, 0.05), (0.8, 0, 0.04), "p", jaw=True)
    hk.box("chin", (2.2, 0.22, 0.05), (1.45, 0, -0.16), "b", jaw=True)
    hk.box("pleatbase", (0.85, 0.62, 0.05), (0.4, 0, -0.25), "b", jaw=True)
    for k, y in enumerate((-0.2, 0.0, 0.2)):
        hk.box(f"pleat{k}", (0.8, 0.04, 0.03), (0.4, y, -0.285), "bd", jaw=True, lod=LOD_CORE if k == 1 else LOD_DETAIL)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (2.35, 0.03, 0.04), (1.5, 0.145 * s, 0.0), "bd", jaw=True)
        teeth_row(hk, f"lt{side}", 1.25, 2.55, 5, 0.1 * s, 0.0, (0.08, 0.11, 0.09), 0.04, False, jaw=True,
                  tilt_scale=0.3)
    # Kehle mit Furchen (am Hals)
    hk.box("throat", (0.9, 0.9, 0.36), (-0.3, 0, -0.26), "b", j=hk.parent, stretch=False)
    for k, y in enumerate((-0.25, 0.0, 0.25)):
        hk.box(f"tpleat{k}", (0.85, 0.04, 0.03), (-0.3, y, -0.455), "bd", j=hk.parent, stretch=False,
               lod=LOD_DETAIL)
    hk.set_anchor("nose", (2.82, 0, 0.2))
    hk.set_anchor("skull_top", (0.3, 0, 0.8))
    hk.set_anchor("skull_back", (-0.3, 0, 0.45))
    hk.set_anchor("snout_top", (1.85, 0, 0.27))
    for side, s in SIDES:
        hk.set_anchor(f"brow_{side}", (0.42, 0.42 * s, 0.7))
        hk.set_anchor(f"cheek_{side}", (0.35, 0.46 * s, 0.06))
    hk.local["jaw_tip"] = (2.75, 0, -0.07)
    hk.anchors["jaw_tip"] = hk.p(hk.local["jaw_tip"], jaw=True)
    return hk


# ---------------------------------------------------------------- Rumpf
def whale_belly(d):
    """Hängender Walbauch (Shonisaurus) + weisse Flanken + dunkler Rücken, heller Orca-Sattel hinter der Flosse."""
    for sg in d.spine.of("body"):
        sag = (0.3, 0.38, 0.2)[sg.k]
        d.box(f"keel{sg.k}", (sg.L * 0.86, sg.w * 0.78, sag + 0.1), (0, 0, -sg.h / 2 - sag / 2 + 0.02), "b", sg.joint,
              frame=sg.frame)
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.94, 0.04, sg.h * 0.4), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                  "b", sg.joint, frame=sg.frame)
    for sg in d.spine.of("tail"):
        if sg.k >= 3:
            for side, s in SIDES:
                d.box(f"tflk{sg.idx}{side}", (sg.L * 0.94, 0.04, sg.h * 0.32),
                      (0, s * (sg.w / 2 + 0.005), -sg.h * 0.24), "b", sg.joint, frame=sg.frame)
    sg = d.spine.of("body")[0]
    for side, s in SIDES:
        d.box(f"saddle{side}", (sg.L * 0.6, 0.04, sg.h * 0.22), (-sg.L * 0.1, s * (sg.w / 2 + 0.012), sg.h * 0.3),
              "gl", sg.joint, frame=sg.frame)


def _dorsal(d, name, kinds, u, size):
    """Dreieckige, nach hinten geneigte Hai-Rückenflosse (Ichthyosaurus) in Grösse size."""
    q = along(d, kinds, u)
    top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 - 0.08)))
    fr = Frame(top, pitch(q["a"]))
    j = q["joint"]
    k = size
    d.wedge(name, (1.2 * k, 0.14, 1.05 * k), (-0.15 * k, 0, 0.525 * k), "g", j, frame=fr)
    d.wedge(name + "2", (0.6 * k, 0.15, 0.5 * k), (-0.45 * k, 0, 1.24 * k), "g", j, frame=fr)
    d.beam(name + "edge", fr.p((0.46 * k, 0, 0.0)), fr.p((-0.78 * k, 0, 1.5 * k)), 0.17, 0.1, "gd", j)
    d.box(name + "back", (0.09, 0.16, 0.95 * k), (-0.74 * k, 0, 0.62 * k), "gd", j, frame=fr, rot=pitch(-8))


def twin_dorsals(d):
    """Hybrid: grosse Hai-Rückenflosse auf dem Rücken + zweite, kleinere am Schwanzstiel."""
    _dorsal(d, "dfin", "body", 0.45, 1.4)
    _dorsal(d, "dfinb", "tail", 0.5, 0.95)


def heavy_fluke(d, up_h=1.45, low_h=2.0, root_chord=0.95, thick=0.16):
    """Halbmond-Schwanz (Shonisaurus): unterer Lappen grösser, Schwanz knickt nach unten."""
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    a = d.spine.of("tail")[0].a
    fr = Frame(tip, pitch(a))
    d.box("fluke", (0.8, thick + 0.06, 0.6), (0.1, 0, -0.05), "g", j, frame=fr)
    d.box("flukeedge", (0.1, thick + 0.08, 0.56), (-0.28, 0, -0.05), "gd", j, frame=fr)
    for nm, sg, height in (("u", 1, up_h), ("d", -1, low_h)):
        p = (0.15, 0, sg * 0.15)
        for k, (dx, dz) in enumerate(((-0.3, 1.0), (-0.7, 1.0), (-1.2, 1.0))):
            n = (dx * dx + dz * dz) ** 0.5
            seg = height / 3
            q2 = (p[0] + dx / n * seg, 0, p[2] + sg * dz / n * seg)
            d.beam(f"lobe{nm}{k}", fr.p(p), fr.p(q2), thick, root_chord * (1 - 0.27 * k), "g", j, extend=0.1,
                   up=fr.dir((1, 0, 0)))
            p = q2
        d.spike(f"lobetip{nm}", 0.2, 0.34, fr.p(p), fr.dir((-0.9, 0, sg * 0.5)), "gd", j)
        d.beam(f"lobeedge{nm}", fr.p((0.3, 0, sg * 0.2)), fr.p((p[0] + 0.15, 0, p[2] * 0.95)), thick + 0.04, 0.08,
               "gd", j, up=fr.dir((1, 0, 0)))


PAL = palette(
    (0.20, 0.25, 0.38),            # g  Nachtblau-Schiefer (Rücken)
    light=(0.82, 0.88, 0.95),      # gl heller Orca-Sattel
    dark=(0.10, 0.12, 0.20),       # gd fast schwarz: Flossenkanten, Rückenfirst
    darker=(0.05, 0.06, 0.11),     # gdd Augenhöhle, Höcker
    belly=(0.97, 0.97, 0.98),      # b  Schneeweiss: Bauch, Flossen, Skleralring
    belly_dark=(0.70, 0.74, 0.82),
    mouth=(0.86, 0.50, 0.56),
    eye=(0.55, 0.92, 0.98),        # am Eis-Türkis
)

RECIPE = dict(
    id="Shonichthys",
    plan="MarineReptile",
    base_scale=1.15,                # Riese: Länge ca. 20 Studs
    palette=PAL,
    spine=dict(
        path=dict(
            pts=[(-5.0, 1.3), (-4.35, 1.4), (-3.65, 1.5), (-2.95, 1.58), (-2.25, 1.64), (-1.5, 1.7),
                 (-0.4, 1.76), (0.7, 1.78), (1.7, 1.72), (2.35, 1.66)],
            wh=[(0.24, 0.32), (0.4, 0.56), (0.66, 0.92), (0.98, 1.34), (1.32, 1.76),
                (1.7, 2.2), (1.84, 2.36), (1.62, 2.0), (1.32, 1.56)],
            n_tail=5, n_body=3, n_neck=1),
        tail_joints=3, belly_from=3, hip_u=0.15, shoulder_u=0.8, stripes_on=(), muscles_on=(),
    ),
    head=C(melon_head, scale=1.3, jaw_open=10, tilt=-2),
    limbs=[C(flippers, front=dict(length=2.9, width=0.85, sweep=30, droop=40),
             back=dict(length=2.3, width=0.72, sweep=38, droop=36),
             roles=dict(main="b", edge="gd", trail="bd", bone="gl"))],
    features=[],
    extras=[whale_belly, twin_dorsals, heavy_fluke],
)


def build():
    return assemble(RECIPE)

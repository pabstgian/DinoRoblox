"""Shonisaurus – riesiger Fischsaurier wie ein Wal: langer, massiger, tiefer Rumpf mit hängendem Bauch,
grosser keilförmiger Schädel mit kräftiger (nicht nadeldünner) Schnauze, kleines Auge, Kehlfurchen wie ein
Furchenwal, 4 sehr lange schmale Flossen (vorne und hinten gleich lang), keine Rückenflosse (nur niedriger
Rückenkamm), Halbmond-Schwanz mit grösserem unteren Lappen. Bauplan MarineReptile.

Unterscheidung zu Ichthyosaurus: viel grösser und massiger, keine hohe Rückenflosse, lange Flossenpaare,
kräftige Schnauze statt Nadel, kleines Auge."""
from lib import *


# ---------------------------------------------------------------- Kopf
def shoni_head(d, scale=1.0, jaw_open=8.0, tilt=-4.0):
    """Langer, sich verjüngender Keil-Schädel, kleines Auge, Kehlfurchen am Unterkiefer, kleine Kegelzähne."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=0.75, at_offset=(-0.15, 0.0, -0.22),
                 head_pivot=(0.1, 0.0, 0.2))
    hk.box("cran", (1.25, 1.22, 0.98), (0.3, 0, 0.3), "g")
    hk.box("crantop", (1.0, 0.8, 0.1), (0.3, 0, 0.82), "gd")
    hk.box("snout1", (1.05, 0.88, 0.62), (1.4, 0, 0.2), "g")
    hk.box("snout2", (0.95, 0.6, 0.42), (2.35, 0, 0.12), "g")
    hk.box("stip", (0.3, 0.44, 0.32), (2.92, 0, 0.1), "gd")
    hk.box("sntop1", (0.95, 0.42, 0.05), (1.4, 0, 0.53), "gd")
    hk.box("sntop2", (0.85, 0.3, 0.05), (2.35, 0, 0.35), "gd")
    hk.box("roof", (2.7, 0.5, 0.04), (1.6, 0, -0.1), "p")
    for side, s in SIDES:
        eye(hk, side, s, 0.62, 0.42, 0.612, 1.0)
        hk.box(f"brow{side}", (0.5, 0.12, 0.1), (0.62, 0.56 * s, 0.72), "gd", stretch=False)
        hk.box(f"nos{side}", (0.14, 0.05, 0.07), (1.05, 0.44 * s, 0.4), "k", lod=LOD_DETAIL)
        hk.box(f"lip{side}", (1.0, 0.03, 0.06), (2.35, 0.3 * s, -0.04), "bd")
        hk.box(f"lip1{side}", (1.0, 0.03, 0.06), (1.4, 0.44 * s, -0.04), "bd")
        teeth_row(hk, f"ut{side}", 1.3, 2.85, 6, 0.22 * s, -0.08, (0.1, 0.13, 0.11), 0.05, True, tilt_scale=0.4)
    # Unterkiefer mit Kehlfurchen
    hk.box("jaw1", (1.35, 1.02, 0.4), (0.55, 0, -0.25), "g", jaw=True)
    hk.box("jaw2", (1.75, 0.56, 0.28), (2.05, 0, -0.16), "g", jaw=True)
    hk.box("jawin", (2.7, 0.44, 0.03), (1.6, 0, 0.0), "pd", jaw=True)
    hk.box("tongue", (1.2, 0.36, 0.06), (1.0, 0, 0.03), "p", jaw=True)
    hk.box("chin", (1.6, 0.46, 0.05), (2.0, 0, -0.31), "b", jaw=True)
    hk.box("pleatbase", (1.3, 0.92, 0.05), (0.55, 0, -0.47), "b", jaw=True)
    for k, y in enumerate((-0.3, 0.0, 0.3)):
        hk.box(f"pleat{k}", (1.25, 0.05, 0.03), (0.55, y, -0.505), "bd", jaw=True)
        hk.box(f"cpleat{k}", (1.5, 0.05, 0.03), (2.0, y * 0.5, -0.345), "bd", jaw=True, lod=LOD_DETAIL)
    for side, s in SIDES:
        teeth_row(hk, f"lt{side}", 1.4, 2.75, 5, 0.2 * s, 0.0, (0.09, 0.12, 0.1), 0.05, False, jaw=True,
                  tilt_scale=0.4)
    # Kehle (am Hals) mit Furchen
    hk.box("throat", (0.9, 1.1, 0.42), (-0.35, 0, -0.32), "b", j=hk.parent, stretch=False)
    for k, y in enumerate((-0.3, 0.0, 0.3)):
        hk.box(f"tpleat{k}", (0.85, 0.05, 0.03), (-0.35, y, -0.545), "bd", j=hk.parent, stretch=False)
    hk.set_anchor("nose", (2.92, 0, 0.26))
    hk.set_anchor("skull_top", (0.3, 0, 0.82))
    hk.set_anchor("skull_back", (-0.3, 0, 0.5))
    hk.set_anchor("snout_top", (1.4, 0, 0.53))
    for side, s in SIDES:
        hk.set_anchor(f"brow_{side}", (0.62, 0.56 * s, 0.72))
        hk.set_anchor(f"cheek_{side}", (0.3, 0.61 * s, 0.1))
    hk.local["jaw_tip"] = (2.9, 0, -0.16)
    hk.anchors["jaw_tip"] = hk.p(hk.local["jaw_tip"], jaw=True)
    return hk


# ---------------------------------------------------------------- Körper-Extras
def whale_belly(d):
    """Hängender Walbauch unter dem Rumpf + helle untere Flanken + dunkler Rücken-Sattel."""
    for sg in d.spine.of("body"):
        sag = (0.18, 0.32, 0.3, 0.14)[sg.k]
        d.box(f"keel{sg.k}", (sg.L * 0.86, sg.w * 0.78, sag + 0.1), (0, 0, -sg.h / 2 - sag / 2 + 0.02), "b", sg.joint,
              frame=sg.frame)
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.94, 0.04, sg.h * 0.36), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.24),
                  "b", sg.joint, frame=sg.frame)
            d.box(f"cape{sg.idx}{side}", (sg.L * 0.9, 0.04, sg.h * 0.14), (0, s * (sg.w / 2 + 0.01), sg.h * 0.4),
                  "gd", sg.joint, frame=sg.frame)
    for sg in d.spine.of("tail"):
        if sg.k >= 3:
            for side, s in SIDES:
                d.box(f"tflk{sg.idx}{side}", (sg.L * 0.94, 0.04, sg.h * 0.3), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.26),
                      "b", sg.joint, frame=sg.frame)


def dorsal_ridge(d):
    """Keine Rückenflosse: nur ein niedriger, langer Rückenkamm aus flachen Höckern."""
    for k in range(5):
        u = 0.25 + 0.13 * k
        q = along(d, ("body",), u)
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2)))
        hgt = (0.12, 0.18, 0.2, 0.16, 0.1)[k]
        d.box(f"ridge{k}", (0.55, 0.22, hgt), vadd(top, (0, 0, hgt / 2 + 0.03)), "gd", q["joint"], rot=pitch(q["a"]))


def heavy_fluke(d, up_h=1.3, low_h=2.0, root_chord=0.9, thick=0.15):
    """Halbmond-Schwanz der Shastasaurier: Schwanz knickt nach unten, unterer Lappen deutlich grösser."""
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
    (0.36, 0.43, 0.56),            # g  Schiefer-Blaugrau (Walton)
    light=(0.55, 0.62, 0.74),
    dark=(0.22, 0.27, 0.38),
    darker=(0.12, 0.15, 0.23),
    belly=(0.80, 0.82, 0.90),      # b  helles Lavendel-Grau
    mouth=(0.80, 0.45, 0.55),
    eye=(0.90, 0.92, 0.98),
)

RECIPE = dict(
    id="Shonisaurus",
    plan="MarineReptile",
    base_scale=1.3,                # Grösse: der Riese unter den Wasser-Dinos (Maximum laut docs/modelle.md)
    palette=PAL,
    spine=dict(
        path=dict(
            # langer, tiefer Walrumpf; Schwanz senkt sich zur Flosse hin ab
            pts=[(-6.0, 1.15), (-5.3, 1.28), (-4.6, 1.4), (-3.85, 1.5), (-3.1, 1.57), (-2.4, 1.62),
                 (-1.15, 1.7), (0.1, 1.74), (1.35, 1.72), (2.5, 1.64), (3.1, 1.56)],
            wh=[(0.26, 0.34), (0.42, 0.56), (0.64, 0.86), (0.92, 1.2), (1.25, 1.58),
                (1.58, 1.95), (1.8, 2.15), (1.76, 2.1), (1.52, 1.8), (1.32, 1.48)],
            n_tail=5, n_body=4, n_neck=1),
        tail_joints=3, belly_from=3, hip_u=0.15, shoulder_u=0.84, stripes_on=(), muscles_on=("body",),
    ),
    head=C(shoni_head, scale=1.0, jaw_open=8),
    limbs=[C(flippers, front=dict(length=2.6, width=0.8, sweep=28, droop=42),
             back=dict(length=2.3, width=0.72, sweep=35, droop=38))],
    features=[
        C(spots, kinds=("body", "tail"), n=6, size=0.26, role="gl", seed=3, sides=True, top=True, lod=LOD_DETAIL),
    ],
    extras=[whale_belly, dorsal_ridge, heavy_fluke],
)


def build():
    return assemble(RECIPE)

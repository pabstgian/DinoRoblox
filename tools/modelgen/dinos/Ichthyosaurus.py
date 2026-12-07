"""Ichthyosaurus – delfinartig: spindelförmiger, hoher Körper mit schmalem Schwanzstiel, runder Kopf mit
langer, dünner Nadelschnauze, riesige Augen mit hellem Skleralring, dreieckige Rückenflosse, grosse senkrechte
Halbmond-Schwanzflosse, kleine Brustflossen. Bauplan MarineReptile.

Unterscheidung: Shonisaurus ist doppelt so massig (Walkörper, keine Rückenflosse, sehr lange Flossen),
Plesiosaurier haben Hals + 4 grosse Flügel-Paddel."""
from lib import *


# ---------------------------------------------------------------- Kopf
def ichthyo_head(d, scale=1.0, jaw_open=10.0, tilt=0.0):
    """Runder Schädel, abgesetzte lange Nadelschnauze mit feinen Zähnen, sehr grosses Auge mit Skleralring."""
    hk = HeadKit(d, None, scale, 1.0, 1.0, 1.0, tilt, jaw_open, x0=0.75, at_offset=(-0.08, 0.0, -0.05),
                 head_pivot=(0.05, 0.0, 0.05))
    # Schädel: hoch und rund (Melone)
    hk.box("cran", (0.95, 0.8, 0.72), (0.3, 0, 0.26), "g")
    hk.box("crantop", (0.7, 0.6, 0.12), (0.28, 0, 0.66), "g")
    hk.box("cranback", (0.3, 0.66, 0.6), (-0.2, 0, 0.24), "g")
    hk.box("capetop", (0.8, 0.36, 0.05), (0.25, 0, 0.73), "gd")
    hk.box("forehead", (0.34, 0.5, 0.36), (0.88, 0, 0.3), "g")
    # Nadelschnauze (Oberkiefer)
    hk.box("rostrum", (1.7, 0.26, 0.17), (1.85, 0, 0.13), "g")
    hk.box("rosttop", (1.6, 0.14, 0.04), (1.8, 0, 0.23), "gd")
    hk.box("rosttip", (0.2, 0.2, 0.14), (2.75, 0, 0.11), "gd")
    hk.box("roof", (2.1, 0.22, 0.04), (1.65, 0, 0.03), "p")
    for side, s in SIDES:
        hk.box(f"nos{side}", (0.1, 0.04, 0.05), (1.05, 0.13 * s, 0.2), "k", lod=LOD_DETAIL)
        hk.box(f"lip{side}", (1.7, 0.03, 0.05), (1.85, 0.135 * s, 0.06), "bd")
        hk.box(f"cheek{side}", (0.5, 0.04, 0.22), (0.35, 0.41 * s, 0.06), "b")
        # riesiges Auge: Höhle, heller Skleralring, Iris, Pupille, Glanz
        y = 0.41
        hk.box(f"sock{side}", (0.62, 0.04, 0.54), (0.42, s * y, 0.38), "gdd", stretch=False)
        hk.box(f"ring{side}", (0.5, 0.05, 0.44), (0.42, s * (y + 0.012), 0.38), "b", stretch=False)
        hk.box(f"eye{side}", (0.36, 0.06, 0.32), (0.42, s * (y + 0.022), 0.38), "am", stretch=False)
        hk.box(f"pup{side}", (0.15, 0.07, 0.2), (0.44, s * (y + 0.03), 0.38), "k", stretch=False)
        hk.box(f"shine{side}", (0.05, 0.075, 0.05), (0.37, s * (y + 0.034), 0.46), "w", stretch=False,
               lod=LOD_DETAIL)
        hk.set_anchor(f"eye_{side}", (0.42, s * y, 0.4), stretch=False)
        # feine Nadelzähne oben
        teeth_row(hk, f"ut{side}", 1.15, 2.6, 7, 0.1 * s, 0.03, (0.09, 0.12, 0.1), 0.035, True, tilt_scale=0.3)
    # Unterkiefer
    hk.box("jaw", (2.55, 0.24, 0.13), (1.45, 0, -0.06), "g", jaw=True)
    hk.box("jawbase", (0.8, 0.6, 0.2), (0.35, 0, -0.08), "g", jaw=True)
    hk.box("jawbot", (2.3, 0.18, 0.04), (1.35, 0, -0.14), "b", jaw=True)
    hk.box("jawin", (2.3, 0.18, 0.03), (1.45, 0, 0.01), "pd", jaw=True)
    for side, s in SIDES:
        hk.box(f"jlip{side}", (2.3, 0.03, 0.04), (1.45, 0.125 * s, 0.0), "bd", jaw=True)
        teeth_row(hk, f"lt{side}", 1.2, 2.55, 6, 0.09 * s, 0.0, (0.08, 0.11, 0.09), 0.035, False, jaw=True,
                  tilt_scale=0.3)
    hk.box("throat", (0.7, 0.56, 0.24), (-0.12, 0, -0.14), "b", j=hk.parent, stretch=False)
    hk.set_anchor("nose", (2.75, 0, 0.18))
    hk.set_anchor("skull_top", (0.3, 0, 0.72))
    hk.set_anchor("skull_back", (-0.3, 0, 0.4))
    hk.set_anchor("snout_top", (1.8, 0, 0.25))
    for side, s in SIDES:
        hk.set_anchor(f"brow_{side}", (0.42, 0.38 * s, 0.62))
        hk.set_anchor(f"cheek_{side}", (0.35, 0.41 * s, 0.06))
    hk.local["jaw_tip"] = (2.7, 0, -0.06)
    hk.anchors["jaw_tip"] = hk.p(hk.local["jaw_tip"], jaw=True)
    return hk


# ---------------------------------------------------------------- Flossen
def shark_dorsal(d):
    """Dreieckige, nach hinten geneigte Rückenflosse (Keil + Vorderkante + Spitze)."""
    q = along(d, "body", 0.5)
    top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 - 0.08)))
    fr = Frame(top, pitch(q["a"]))
    j = q["joint"]
    d.wedge("dfin", (1.1, 0.12, 0.95), (-0.15, 0, 0.475), "g", j, frame=fr)
    d.wedge("dfin2", (0.55, 0.13, 0.45), (-0.42, 0, 1.12), "g", j, frame=fr)
    d.beam("dfinedge", fr.p((0.42, 0, 0.0)), fr.p((-0.7, 0, 1.35)), 0.15, 0.09, "gd", j)
    d.box("dfinback", (0.08, 0.14, 0.9), (-0.68, 0, 0.6), "gd", j, frame=fr, rot=pitch(-8))


def crescent_fluke(d, height=1.45, root_chord=0.62, thick=0.12):
    """Grosse senkrechte Halbmond-Schwanzflosse: 2 Lappen aus je 3 Balken (nach hinten geschwungen)."""
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    a = d.spine.of("tail")[0].a
    fr = Frame(tip, pitch(a))
    d.box("fluke", (0.6, thick + 0.04, 0.55), (0.05, 0, 0), "g", j, frame=fr)
    d.box("flukeedge", (0.08, thick + 0.06, 0.5), (-0.25, 0, 0), "gd", j, frame=fr)
    for nm, sg in (("u", 1), ("d", -1)):
        p = (0.1, 0, sg * 0.15)
        dirs = ((-0.25, 1.0), (-0.65, 1.0), (-1.2, 1.0))
        for k, (dx, dz) in enumerate(dirs):
            n = (dx * dx + dz * dz) ** 0.5
            seg = height / 3
            q2 = (p[0] + dx / n * seg, 0, p[2] + sg * dz / n * seg)
            chord = root_chord * (1 - 0.28 * k)
            d.beam(f"lobe{nm}{k}", fr.p(p), fr.p(q2), thick, chord, "g", j, extend=0.08, up=fr.dir((1, 0, 0)))
            p = q2
        d.spike(f"lobetip{nm}", 0.16, 0.3, fr.p(p), fr.dir((-0.9, 0, sg * 0.5)), "gd", j)
        d.beam(f"lobeedge{nm}", fr.p((0.25, 0, sg * 0.2)), fr.p((p[0] + 0.12, 0, p[2] * 0.95)), thick + 0.03, 0.07,
               "gd", j, up=fr.dir((1, 0, 0)))


def countershade(d):
    """Gegenschattierung: weisse untere Flanken am Rumpf und vorderen Schwanz, dunkler Rücken-Sattel."""
    for kind in ("tail", "body", "neck"):
        for sg in d.spine.of(kind):
            if kind == "tail" and sg.k < 3:
                continue
            for side, s in SIDES:
                d.box(f"flk{sg.idx}{side}", (sg.L * 0.94, 0.04, sg.h * 0.36), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.24),
                      "b", sg.joint, frame=sg.frame)
                if kind == "body":
                    d.box(f"cape{sg.idx}{side}", (sg.L * 0.9, 0.04, sg.h * 0.16),
                          (0, s * (sg.w / 2 + 0.01), sg.h * 0.36), "gd", sg.joint, frame=sg.frame)


PAL = palette(
    (0.30, 0.48, 0.70),            # g  Delfin-Blau
    light=(0.45, 0.64, 0.82),
    dark=(0.16, 0.28, 0.46),
    darker=(0.09, 0.15, 0.30),
    belly=(0.95, 0.96, 0.98),      # b  fast weisser Bauch
    mouth=(0.88, 0.50, 0.52),
    eye=(0.98, 0.86, 0.30),
)

RECIPE = dict(
    id="Ichthyosaurus",
    plan="MarineReptile",
    base_scale=0.9,                # Grösse: mittelgross (Shonisaurus ist der Riese der Gruppe)
    palette=PAL,
    spine=dict(
        path=dict(
            # Spindel: hoher Brustkorb, schnell dünner Schwanzstiel, Schwanzspitze leicht abgesenkt
            pts=[(-4.0, 1.12), (-3.4, 1.18), (-2.8, 1.25), (-2.2, 1.32), (-1.6, 1.38), (-1.0, 1.42),
                 (-0.2, 1.46), (0.6, 1.5), (1.4, 1.5), (2.1, 1.46), (2.55, 1.43)],
            wh=[(0.16, 0.24), (0.26, 0.38), (0.4, 0.58), (0.58, 0.86), (0.8, 1.16),
                (1.0, 1.46), (1.14, 1.68), (1.1, 1.62), (0.96, 1.36), (0.82, 1.08)],
            n_tail=5, n_body=4, n_neck=1),
        tail_joints=3, belly_from=3, hip_u=0.15, shoulder_u=0.82, stripes_on=(), muscles_on=("body",),
    ),
    head=C(ichthyo_head, scale=1.2, jaw_open=10),
    limbs=[C(flippers, front=dict(length=1.15, width=0.48, sweep=40, droop=38),
             back=dict(length=0.55, width=0.3, sweep=55, droop=30))],
    features=[],
    extras=[countershade, shark_dorsal, crescent_fluke],
)


def build():
    return assemble(RECIPE)

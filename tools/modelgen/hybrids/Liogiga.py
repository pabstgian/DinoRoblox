"""Liogiga – Hybrid aus Liopleurodon und Giganotosaurus (Stärke: Meeresmonster mit Riesenbiss).
Bauplan MarineReptile.

Konzept: "Lava-Hai": schlanker Pliosaurier-Torpedo mit vier langen Flügel-Paddeln, der den riesigen,
dreieckigen Giganotosaurus-Schädel wie ein Raubsaurier HOCH auf einem steil aufgerichteten Hals trägt und
von oben herab zubeisst. Der lange Giga-Schwanz wird schräg nach oben gehalten und endet in einer Rautenflosse.

Eltern-Merkmale:
- Liopleurodon: Spindel-Rumpf mit hellem Flankenband, vier lange schmale Flügel-Flossen (vordere am längsten),
  kleine Rautenflosse an der Schwanzspitze.
- Giganotosaurus: carcharo_skull (langer Keil-Schädel, Augenwülste, Klingenzähne), Rückenfirst aus Keilen,
  grosse Nackenzacken als Krone, langer hoch getragener Schwanz mit dunklen Querbändern.
Hybrid-Eigenheit: Schwimmer mit Raubsaurier-Haltung (Hals steil nach oben, Kopf blickt nach unten, Maul weit
offen) und Krallen-Flossen: an der Vorderkante der Vorderflossen sitzen 3 Giga-Krallen.
Eigene Palette: Kohle-Grau mit Lava-Rot (First, Bänder), Pfirsich-Bauch, glühend orange Augen.
"""
from lib import *


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken (Liopleurodon)."""
    for sg in d.spine.of("body"):
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                  "b", sg.joint, frame=sg.frame)


def spindle(d):
    """Stromlinie: je Rumpfsegment ein schmalerer höherer Block (runder Rücken)."""
    for sg in d.spine.of("body"):
        d.box(f"spdh{sg.idx}", (sg.L * 0.9, sg.w * 0.6, sg.h + 0.1), (0, 0, 0.0), "g", sg.joint, frame=sg.frame)


def giga_crown(d):
    """Grosse Zacken auf Nacken und Schulter (Giganotosaurus) + dunkle Querbänder am Schwanz."""
    for k, (kind, u, ln) in enumerate((("neck", 0.2, 0.85), ("neck", 0.7, 0.75), ("body", 0.95, 0.8),
                                       ("body", 0.72, 0.62), ("body", 0.48, 0.45))):
        q = along(d, kind, u)
        top = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2 + 0.1)))
        d.spike(f"crown{k}", 0.26, ln, top, R(q["a"], (-0.7, 0, 1)), "gdd", q["joint"])
    for k, u in enumerate((0.25, 0.48, 0.7, 0.9)):
        q = along(d, "tail", u)
        d.box(f"tband{k}", (0.16, q["w"] + 0.03, q["h"] * 0.85), (0, 0, 0.04), "gd", q["joint"],
              frame=Frame(q["pos"], pitch(q["a"])))


def diamond_fin(d):
    """Rautenflosse an der Schwanzspitze (Liopleurodon), etwas grösser."""
    q = along(d, "tail", 0.0)
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    fr = Frame(tip, pitch(q["a"]))
    d.box("dfin", (0.62, 0.07, 0.62), (-0.16, 0, 0), "g", j, frame=fr, rot=pitch(45))
    d.box("dfin2", (0.36, 0.09, 0.36), (-0.16, 0, 0), "gd", j, frame=fr, rot=pitch(45))
    d.box("dfintip", (0.32, 0.08, 0.05), (-0.52, 0, 0), "gdd", j, frame=fr)


def flipper_claws(d, length=3.0, sweep=40.0, droop=20.0):
    """Hybrid: 3 gebogene Giga-Krallen an der Vorderkante der Vorderflossen (nahe der Spitze)."""
    for side, s in SIDES:
        jn = f"FlipperFront{side}"
        A = d.joints[jn].pivot
        fr = Frame(A, rot(yaw(sweep * s), roll(-droop * s)))
        for k, t in enumerate((0.55, 0.72, 0.88)):
            start = fr.p((0.1, s * length * t, 0.0))
            curved_horn(d, f"fclaw{side}{k}", start, fr.dir((1.0, s * 0.25, -0.35)), 0.34 - 0.06 * k, 0.08,
                        segs=1, curve=-40, role="w", tip_role="w", j=jn, collar=False)


PAL = palette(
    (0.26, 0.27, 0.31),            # g  Kohle-Grau
    light=(0.44, 0.46, 0.52),
    dark=(0.88, 0.32, 0.12),       # gd Lava-Rot: Rückenfirst, Schwanzbänder, Flossenkanten
    darker=(0.08, 0.08, 0.10),     # gdd Zacken, Augenwülste
    belly=(0.97, 0.84, 0.70),      # b  Pfirsich-Bauch
    mouth=(0.82, 0.30, 0.34),
    eye=(1.0, 0.62, 0.08),         # am glühend orange
)

RECIPE = dict(
    id="Liogiga",
    plan="MarineReptile",
    base_scale=1.1,
    palette=PAL,
    spine=dict(
        path=dict(
            pts=[(-5.3, 2.55), (-4.45, 2.28), (-3.6, 2.02), (-2.75, 1.8), (-1.9, 1.64),
                 (-1.1, 1.56), (-0.1, 1.7), (0.9, 1.78), (1.75, 1.84),
                 (2.35, 2.4), (2.8, 3.1)],
            wh=[(0.14, 0.18), (0.26, 0.34), (0.42, 0.54), (0.62, 0.78), (0.84, 1.04),
                (1.1, 1.4), (1.22, 1.62), (1.12, 1.46),
                (0.92, 1.06), (0.82, 0.92)],
            n_tail=5, n_body=3, n_neck=2),
        tail_joints=3, belly_from=3, hip_u=0.15, shoulder_u=0.85, stripes_on=(), scales_on=(),
        muscles_on=(), profile="keel", keel_h=0.3,
    ),
    head=C(carcharo_skull, scale=1.35, snout=1.1, tilt=-22, jaw_open=30, tooth_len=1.35),
    limbs=[C(flippers, front=dict(length=3.0, width=0.6, sweep=40, droop=20),
             back=dict(length=2.0, width=0.5, sweep=55, droop=12))],
    features=[],
    extras=[flank_band, spindle, giga_crown, diamond_fin, flipper_claws],
)


def build():
    return assemble(RECIPE)

"""Liopleurodon – der elegante Jäger unter den Pliosauriern: schlanker, stromlinienförmiger Spindel-Rumpf mit
sanft gewölbter Rückenlinie (Delfin-Bogen), hoher schmaler Kopf mit Scheitelkamm und lang zulaufender spitzer
Schnauze, kurzer Hals, vier lange schmale Flügel-Flossen (die vorderen am längsten, wie Flügel nach hinten
gefegt), mittellanger dünner Schwanz mit kleiner Rautenflosse an der Spitze. Bauplan MarineReptile.

Unterscheidung: Kronosaurus hat flachen breiten Riesenkopf TIEFER als der hohe Tonnen-Rumpf, breite Paddel
(hintere grösser) und Stummelschwanz; Mosasaurus hat langen Körper, Echsenkopf, Haischwanz und Rückenstacheln;
Plesio-/Elasmosaurus haben lange Hälse. Liopleurodon: schlanke Spindel, Kopf HÖHER als breit und auf
Rückenhöhe, Flügel länger als der Rumpf hoch ist, kleines Raute-Fähnchen statt Haiflosse."""
from lib import *


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken des Rumpfes."""
    for sg in d.spine.of("body"):
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                  "b", sg.joint, frame=sg.frame)


def spindle(d):
    """Stromlinie: je Rumpfsegment ein schmalerer höherer Block (runder Rücken) und ein heller Kiel am Bauch."""
    for sg in d.spine.of("body"):
        d.box(f"spdh{sg.idx}", (sg.L * 0.9, sg.w * 0.6, sg.h + 0.12), (0, 0, 0.0), "g", sg.joint, frame=sg.frame)


def pointed_head(d):
    """Hoher schmaler Schädel: Scheitelkamm über den Augen, Schnauze läuft in zwei Stufen zu einer schmalen
    Spitze aus (von oben ein langes spitzes Dreieck), dunkle Querbänder."""
    hk = d.head
    hk.box("ptip", (0.3, 0.34, 0.22), (2.2, 0, 0.14), "g")
    hk.box("ptip2", (0.22, 0.2, 0.17), (2.42, 0, 0.12), "gd")
    hk.box("ptipj", (0.32, 0.36, 0.16), (2.14, 0, -0.1), "g", jaw=True)
    hk.box("ptipj2", (0.2, 0.2, 0.12), (2.34, 0, -0.09), "g", jaw=True)
    # Scheitelkamm: hoher Schädel hinter den Augen
    hk.box("crest", (0.75, 0.28, 0.2), (0.2, 0, 0.63), "g", stretch=False)
    hk.box("crest2", (0.45, 0.14, 0.14), (0.12, 0, 0.79), "gd", stretch=False)
    for side, s in SIDES:
        hk.box(f"cheekw{side}", (0.6, 0.1, 0.4), (0.18, s * 0.38, 0.24), "g", stretch=False)
        hk.box(f"cheekwj{side}", (0.6, 0.1, 0.16), (0.25, s * 0.34, -0.1), "g", jaw=True, stretch=False)
        hk.box(f"eyestr{side}", (0.9, 0.03, 0.05), (0.85, s * 0.315, 0.3), "gl")
    for k in range(3):
        hk.box(f"hband{k}", (0.1, 0.42, 0.03), (0.75 + 0.42 * k, 0, 0.345), "gdd", stretch=False)


def diamond_fin(d):
    """Kleine senkrechte Rautenflosse an der Schwanzspitze (kein Haischwanz wie Mosasaurus)."""
    q = along(d, "tail", 0.0)
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    fr = Frame(tip, pitch(q["a"]))
    d.box("dfin", (0.5, 0.06, 0.5), (-0.12, 0, 0), "g", j, frame=fr, rot=pitch(45))
    d.box("dfin2", (0.3, 0.08, 0.3), (-0.12, 0, 0), "gd", j, frame=fr, rot=pitch(45))
    d.box("dfintip", (0.28, 0.07, 0.05), (-0.42, 0, 0), "gdd", j, frame=fr)


PAL = palette(
    (0.52, 0.30, 0.24),            # g  rostiges Braunrot
    light=(0.68, 0.45, 0.34),
    dark=(0.30, 0.16, 0.14),
    darker=(0.17, 0.08, 0.08),
    belly=(0.96, 0.86, 0.72),      # b  heller Pfirsich-Bauch
    mouth=(0.80, 0.30, 0.32),
    eye=(1.0, 0.72, 0.15),
)

RECIPE = dict(
    id="Liopleurodon",
    plan="MarineReptile",
    base_scale=1.0,                # Grösse: nur hier ändern (1.0 = Rex-Normgrösse)
    palette=PAL,
    spine=dict(
        # Eigene Punkte: schlanke Spindel mit gewölbtem Rücken, dünner Schwanz mit leicht gehobener Spitze,
        # kurzer Hals, der den Kopf auf Rückenhöhe hält.
        path=dict(
            pts=[(-3.75, 1.12), (-2.9, 1.14), (-2.0, 1.26),                  # Schwanz
                 (-1.15, 1.45), (-0.1, 1.76), (0.95, 1.86), (1.85, 1.76),       # Rumpf
                 (2.35, 1.68)],                                                # Hals
            wh=[(0.24, 0.3), (0.52, 0.64), (0.84, 1.0),
                (1.05, 1.28), (1.28, 1.8), (1.2, 1.85),
                (1.0, 1.3)],
            n_tail=3, n_body=3, n_neck=1),
        tail_joints=3, belly_from=1, hip_u=0.15, shoulder_u=0.85, stripes_on=("tail", "body"), scales_on=(),
    ),
    head=C(marine_head, scale=1.4, snout=1.3, width=0.7, height=1.3, tilt=3, jaw_open=16, eye_size=0.8,
           tooth_len=1.1),
    limbs=[C(flippers, front=dict(length=3.1, width=0.55, sweep=40, droop=20),
             back=dict(length=2.0, width=0.48, sweep=55, droop=10))],
    features=[
        C(spots, kinds=("body", "tail"), n=10, size=0.22, role="gd", seed=4, top=False, lod=LOD_DETAIL),
    ],
    extras=[flank_band, spindle, pointed_head, diamond_fin],
)


def build():
    return assemble(RECIPE)

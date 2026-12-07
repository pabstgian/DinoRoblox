"""Plesiosaurus – breiter, flacher Schildkröten-Rumpf (Draufsicht: Tropfen mit 4 grossen Flügel-Paddeln wie ein X),
mittellanger, nach vorne gestreckter Hals (etwa so lang wie der Rumpf), kleiner Kopf mit sichtbaren Fangzähnen,
kurzer Schwanz mit kleiner Rautenflosse. Bauplan MarineReptile.

Unterscheidung zu Elasmosaurus: Hals nur rumpflang und flach nach vorne (Elasmo: dreimal so lang, hoch
geschwungen), Kopf deutlich grösser, Rumpf breiter, Flossen breiter."""
from lib import *


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken des Rumpfes."""
    for sg in d.spine.of("body"):
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                  "b", sg.joint, frame=sg.frame)


PAL = palette(
    (0.42, 0.56, 0.28),            # g  Oliv-Grün
    light=(0.58, 0.70, 0.40),
    belly=(0.94, 0.90, 0.68),      # b  gelblicher Bauch
    mouth=(0.88, 0.45, 0.40),
    eye=(0.95, 0.55, 0.15),
    stripe=(0.80, 0.46, 0.14),     # orange Streifen/Platten
)

RECIPE = dict(
    id="Plesiosaurus",
    plan="MarineReptile",
    base_scale=0.9,                # Grösse: mittel (Elasmosaurus wirkt durch den Hals grösser)
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=3, n_neck=3, tail_len=1.8, body_len=3.0, neck_len=3.3, hip_x=-1.5,
                        back_z=1.3, body_rise=0.0, body_curve=1.0, body_arch=0.15, body_w=2.4, body_h=1.38,
                        tail_base=0.85, tail_end=0.18, tail_lift=-0.05, tail_bend=1.2, tail_flat=0.8, neck_angle=40,
                        neck_bend=-12, neck_w=0.72, neck_end=0.44),
        tail_joints=2, belly_from=1, hip_u=0.1, shoulder_u=0.85, stripes_on=("tail", "body", "neck"), scales_on=("tail",), scale_size=0.7,
    ),
    head=C(marine_head, scale=0.58, snout=1.05, width=1.0, height=1.0, tilt=6, jaw_open=18, eye_size=1.4, bumps=1,
           tooth_len=1.25),
    limbs=[C(flippers, front=dict(length=2.4, width=1.0, sweep=50, droop=16),
             back=dict(length=2.2, width=0.95, sweep=62, droop=14))],
    features=[
        C(tail_fin, style="paddle", height=0.7, length=0.7),
    ],
    extras=[flank_band],
)


def build():
    return assemble(RECIPE)

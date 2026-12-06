"""Plateosaurus – früher Langhals-Vorläufer: läuft meist auf zwei Beinen, mittellanger Hals, kleiner Kopf, lange
Greifhände mit grossem Daumenkrallen, kräftiger Schwanz als Gegengewicht. Bauplan Ornithopod."""
from lib import *

PAL = palette(
    (0.64, 0.58, 0.34),          # g  Oliv-Ocker
    dark=(0.42, 0.36, 0.20),
    darker=(0.26, 0.21, 0.12),
    belly=(0.95, 0.90, 0.72),
    mouth=(0.84, 0.42, 0.44),
    eye=(0.35, 0.60, 0.75),
)

RECIPE = dict(
    id="Plateosaurus",
    plan="Ornithopod",
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=4, tail_len=4.0, body_len=2.4, neck_len=2.6, hip_x=-0.9,
                        back_z=2.55, body_rise=0.55, body_curve=1.2, body_arch=0.05, body_w=1.2, body_h=1.25,
                        tail_base=0.75, tail_end=0.12, tail_lift=0.2, tail_bend=1.3, neck_angle=58, neck_bend=-6,
                        neck_w=0.6, neck_end=0.4),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.9,
        stripes_on=("tail", "body", "neck"), scales_on=("tail", "body"),
    ),
    head=C(sauropod_head, scale=0.62, arch=0.0, snout=1.0, tilt=-10),
    limbs=[
        C(arms, style="long", length=1.0, claws=3, claw_len=1.4, upper_a=-60, lower_a=20, hand_a=-30),
        C(biped_legs, stride=(18, -10), scale=1.05, thick=1.0, thigh=1.05, shin=1.1, meta=1.0, knee=-40, ankle=52,
          foot="claw", toes=3, dew=False),
    ],
    features=[],
)


def build():
    return assemble(RECIPE)

"""Liliensternus – grosser, schlanker Jaeger mit kleinem Doppelkamm auf der Schnauze: violettgrauer Koerper, orange
Kamm, langer Hals und Schwanz, kraeftige Beine, kurze Arme. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.50, 0.44, 0.66),
    light=(0.68, 0.62, 0.82),
    dark=(0.28, 0.24, 0.42),
    darker=(0.15, 0.12, 0.26),
    belly=(0.92, 0.88, 0.80),
    mouth=(0.84, 0.38, 0.46),
    eye=(0.96, 0.52, 0.10),
)

RECIPE = dict(
    id="Liliensternus", plan="Raptor", base_scale=1.1,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=4.0, body_len=2.0, neck_len=1.2, hip_x=-0.7,
                        back_z=2.1, body_rise=0.2, body_curve=1.0, body_w=0.72, body_h=0.82, tail_base=0.5,
                        tail_end=0.09, tail_lift=0.3, tail_bend=1.0, neck_angle=52, neck_bend=-28, neck_w=0.42,
                        neck_end=0.38),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.9, scale_size=0.7,
    ),
    head=C(theropod_head, scale=0.6, snout=1.45, height=0.85, width=0.8, jaw_open=16, brow_horns=False, bumps=0),
    limbs=[
        C(arms, style="short", length=1.0, thick=0.7, claws=3, upper_a=-45, lower_a=-30),
        C(biped_legs, stride=(20, -10), scale=0.88, thick=0.78, shin=1.1, meta=1.2, foot="claw", toes=3, dew=True),
    ],
    features=[
        C(head_crest, style="double", size=2.0, role="am", edge_role="gdd"),
    ],
)


def build():
    return assemble(RECIPE)

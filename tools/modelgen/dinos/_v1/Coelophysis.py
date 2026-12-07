"""Coelophysis – sehr schlanker, langhalsiger Laeufer: blaugrauer Koerper mit dunklen Streifen, schmaler langer Kopf,
duenner S-Hals, lange Schwanzpeitsche, zarte Arme. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.42, 0.62, 0.68),
    light=(0.60, 0.80, 0.84),
    dark=(0.26, 0.44, 0.52),
    darker=(0.14, 0.26, 0.34),
    belly=(0.94, 0.92, 0.82),
    mouth=(0.88, 0.45, 0.50),
    eye=(0.95, 0.82, 0.15),
)

RECIPE = dict(
    id="Coelophysis", plan="Raptor", base_scale=0.9,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=3, tail_len=4.4, body_len=1.7, neck_len=1.9, hip_x=-0.55,
                        back_z=1.95, body_rise=0.15, body_curve=0.8, body_w=0.6, body_h=0.7, tail_base=0.36,
                        tail_end=0.07, tail_lift=0.25, tail_bend=0.8, neck_angle=50, neck_bend=-35, neck_w=0.3,
                        neck_end=0.26),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.9, scales_on=("tail",), scale_size=0.7,
    ),
    head=C(theropod_head, scale=0.5, snout=1.6, height=0.72, width=0.75, jaw_open=12, brow_horns=False, bumps=0),
    limbs=[
        C(arms, style="long", length=0.9, thick=0.6, claws=3, claw_len=0.9, upper_a=-40, lower_a=-50, hand_a=-25),
        C(biped_legs, stride=(20, -10), scale=0.8, thick=0.55, thigh=1.0, shin=1.25, meta=1.45, foot="claw", toes=3,
          dew=False),
    ],
    features=[],
)


def build():
    return assemble(RECIPE)

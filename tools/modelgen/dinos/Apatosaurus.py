"""Apatosaurus – massiger Sauropode: sehr dicker, tief getragener Hals, schwerer Rumpf, kräftige Säulenbeine,
Peitschenschwanz. Bauplan Sauropod."""
from lib import *

PAL = palette(
    (0.62, 0.42, 0.30),          # g  Rostbraun
    dark=(0.40, 0.25, 0.17),
    darker=(0.24, 0.14, 0.10),
    belly=(0.93, 0.82, 0.62),
    mouth=(0.80, 0.36, 0.40),
    eye=(0.96, 0.70, 0.15),
)

RECIPE = dict(
    id="Apatosaurus",
    plan="Sauropod",
    base_scale=0.78,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=4, tail_len=4.6, body_len=2.7, neck_len=3.0, hip_x=-1.2,
                        back_z=2.7, body_rise=0.15, body_curve=1.0, body_arch=0.18, body_w=1.75, body_h=1.7,
                        tail_base=1.0, tail_end=0.1, tail_lift=-0.7, tail_bend=1.3, neck_angle=34, neck_bend=-3,
                        neck_w=1.15, neck_end=0.55),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("body", "neck"),
    ),
    head=C(sauropod_head, scale=0.7, arch=0.25, snout=1.0, width=1.1, tilt=-18),
    limbs=[
        C(quad_legs, stride=6,
          hind=dict(scale=1.0, thick=1.6, thigh=1.0, shin=0.9, meta=0.4, knee=-10, ankle=10, foot="pillar", toes=3),
          front=dict(scale=0.95, thick=1.4, thigh=1.05, shin=0.95, meta=0.45, knee=6, ankle=-6, foot="pillar", toes=3)),
    ],
    features=[],
)


def build():
    return assemble(RECIPE)

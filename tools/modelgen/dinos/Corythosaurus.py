"""Corythosaurus – goldener Entenschnabel-Hadrosaurier mit hohem, rotem Helmkamm. Bauplan Ornithopod."""
from lib import *

PAL = palette(
    (0.86, 0.62, 0.22),
    light=(0.96, 0.80, 0.42),
    dark=(0.80, 0.24, 0.14),
    darker=(0.42, 0.11, 0.09),
    belly=(0.98, 0.93, 0.78),
    eye=(0.25, 0.78, 0.88),
)

RECIPE = dict(
    id="Corythosaurus", plan="Ornithopod", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.3, body_len=2.2, neck_len=1.05, hip_x=-0.85,
                        back_z=2.45, body_rise=-0.2, body_curve=1.0, body_arch=0.1, body_w=1.1, body_h=1.2,
                        tail_base=0.72, tail_end=0.14, tail_lift=0.0, tail_bend=1.0, neck_angle=34, neck_bend=-18,
                        neck_w=0.6, neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.85,
    ),
    head=C(crest_head, crest="helmet", crest_size=1.9, scale=0.74, tilt=-4, jaw_open=7),
    limbs=[
        C(quad_legs, stride=12,
          hind=dict(scale=1.0, thick=1.05, shin=1.0, meta=0.85, knee=-35, ankle=45, foot="hoof", toes=3),
          front=dict(scale=0.78, thick=0.7, thigh=1.0, shin=1.0, meta=0.5, knee=20, ankle=-15, foot="hoof", toes=3)),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=8, size=0.2, role="gd", seed=3),
    ],
)


def build():
    return assemble(RECIPE)

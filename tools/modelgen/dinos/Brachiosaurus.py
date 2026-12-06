"""Brachiosaurus – Giraffen-Sauropode: steiler Hals, Vorderbeine länger als Hinterbeine, Nasenbogen-Kopf,
Rücken fällt nach hinten ab. Bauplan Sauropod."""
from lib import *

PAL = palette(
    (0.30, 0.58, 0.56),          # g  Teal
    dark=(0.17, 0.38, 0.40),
    darker=(0.09, 0.24, 0.28),
    belly=(0.92, 0.88, 0.70),
    mouth=(0.84, 0.40, 0.44),
    eye=(0.98, 0.78, 0.15),
)

RECIPE = dict(
    id="Brachiosaurus",
    plan="Sauropod",
    base_scale=0.8,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=4, tail_len=3.0, body_len=2.7, neck_len=3.3, hip_x=-1.2,
                        back_z=2.4, body_rise=0.95, body_curve=1.0, body_arch=0.1, body_w=1.5, body_h=1.5,
                        tail_base=0.8, tail_end=0.13, tail_lift=-1.0, tail_bend=0.9, neck_angle=72, neck_bend=-4,
                        neck_w=0.8, neck_end=0.4),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("tail", "body"),
    ),
    head=C(sauropod_head, scale=0.8, arch=1.0, tilt=-30),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.0, thick=1.35, thigh=0.95, shin=0.9, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=1.2, thick=1.2, thigh=1.25, shin=1.2, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[],
)


def build():
    return assemble(RECIPE)

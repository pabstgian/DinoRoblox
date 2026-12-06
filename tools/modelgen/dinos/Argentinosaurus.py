"""Argentinosaurus – Titan: gewaltiger Rumpf, dicke Säulenbeine, langer schräger Hals, kleiner Kopf, langer
Schwanz. Das grösste Landtier – grösseres base_scale. Bauplan Sauropod."""
from lib import *

PAL = palette(
    (0.30, 0.48, 0.30),          # g  Waldgrün
    dark=(0.17, 0.30, 0.18),
    darker=(0.09, 0.18, 0.11),
    belly=(0.88, 0.84, 0.62),
    mouth=(0.80, 0.38, 0.42),
    eye=(0.98, 0.82, 0.22),
)

RECIPE = dict(
    id="Argentinosaurus",
    plan="Sauropod",
    base_scale=1.15,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=4, tail_len=4.2, body_len=2.9, neck_len=3.0, hip_x=-1.3,
                        back_z=2.5, body_rise=0.25, body_curve=1.0, body_arch=0.2, body_w=1.9, body_h=1.85,
                        tail_base=1.1, tail_end=0.12, tail_lift=-0.6, tail_bend=1.2, neck_angle=40, neck_bend=-3,
                        neck_w=1.05, neck_end=0.5),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("tail", "body"),
    ),
    head=C(sauropod_head, scale=0.62, arch=0.3, snout=1.0, tilt=-20),
    limbs=[
        C(quad_legs, stride=5,
          hind=dict(scale=1.0, thick=1.75, thigh=0.95, shin=0.85, meta=0.4, knee=-8, ankle=8, foot="pillar", toes=3),
          front=dict(scale=0.95, thick=1.55, thigh=1.05, shin=0.9, meta=0.45, knee=5, ankle=-5, foot="pillar", toes=3)),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=8, size=0.3, role="gd", seed=4, top=False),
    ],
)


def build():
    return assemble(RECIPE)

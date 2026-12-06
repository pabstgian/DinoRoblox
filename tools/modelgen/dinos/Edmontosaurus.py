"""Edmontosaurus – massiger Entenschnabel-Hadrosaurier ohne Kamm: flacher, breiter Schnabel, Hautflecken. Plan Ornithopod."""
from lib import *

PAL = palette(
    (0.60, 0.60, 0.30),
    light=(0.76, 0.76, 0.46),
    dark=(0.36, 0.40, 0.18),
    darker=(0.20, 0.23, 0.10),
    belly=(0.94, 0.90, 0.72),
    belly_dark=(0.78, 0.72, 0.52),
    mouth=(0.78, 0.40, 0.40),
    eye=(0.90, 0.45, 0.12),
)

RECIPE = dict(
    id="Edmontosaurus", plan="Ornithopod", base_scale=1.05,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.5, body_len=2.4, neck_len=0.95, hip_x=-0.9,
                        back_z=2.4, body_rise=-0.3, body_curve=1.0, body_arch=0.2, body_w=1.3, body_h=1.35,
                        tail_base=0.85, tail_end=0.16, tail_lift=-0.25, tail_bend=0.9, tail_flat=1.25,
                        neck_angle=26, neck_bend=-14, neck_w=0.7, neck_end=0.58),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.85, scale_size=1.2,
    ),
    head=C(beak_head, duck=True, scale=0.78, snout=1.2, width=1.1, height=0.95, tilt=-12, jaw_open=7),
    limbs=[
        C(quad_legs, stride=12,
          hind=dict(scale=1.05, thick=1.15, shin=1.0, meta=0.85, knee=-35, ankle=45, foot="hoof", toes=3),
          front=dict(scale=0.8, thick=0.8, thigh=1.0, shin=1.0, meta=0.5, knee=20, ankle=-15, foot="hoof", toes=3)),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=10, size=0.22, role="gd", seed=5),
        C(spots, kinds=("neck",), n=3, size=0.14, role="gdd", seed=9),
    ],
)


def build():
    return assemble(RECIPE)

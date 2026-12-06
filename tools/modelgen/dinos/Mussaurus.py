"""Mussaurus – "Mäuseechse": winziger, rundlicher Vorläufer mit grossem Kopf im Verhältnis, kurzem Hals, langem
Schwanz, dünnen Beinen, Babyhaut mit Tupfen. Bauplan Sauropod."""
from lib import *

PAL = palette(
    (0.90, 0.62, 0.30),          # g  Orange
    dark=(0.66, 0.38, 0.16),
    darker=(0.42, 0.22, 0.10),
    belly=(0.99, 0.94, 0.78),
    mouth=(0.90, 0.48, 0.50),
    eye=(0.20, 0.55, 0.30),
)

RECIPE = dict(
    id="Mussaurus",
    plan="Sauropod",
    base_scale=0.6,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=3, tail_len=3.2, body_len=2.2, neck_len=1.8, hip_x=-0.9,
                        back_z=2.1, body_rise=0.2, body_curve=1.0, body_arch=0.15, body_w=1.3, body_h=1.25,
                        tail_base=0.65, tail_end=0.12, tail_lift=0.1, tail_bend=1.2, neck_angle=45, neck_bend=-4,
                        neck_w=0.6, neck_end=0.45),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("tail", "body"),
    ),
    head=C(sauropod_head, scale=0.8, arch=0.0, snout=0.75, height=1.2, tilt=-8, eye_size=1.3),
    limbs=[
        C(quad_legs, stride=9,
          hind=dict(scale=0.9, thick=0.9, thigh=1.0, shin=1.0, meta=0.8, knee=-25, ankle=25, foot="hoof", toes=3),
          front=dict(scale=0.75, thick=0.85, thigh=0.9, shin=0.9, meta=0.6, knee=15, ankle=-15, foot="hoof", toes=3)),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=10, size=0.2, role="gd", seed=3, top=True, lod=LOD_CORE),
    ],
)


def build():
    return assemble(RECIPE)

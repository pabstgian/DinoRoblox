"""Megalosaurus – der erste benannte Dinosaurier: massiger, steingrauer Jaeger mit breitem Kopf, dicken Kiefern,
stummeligen kraeftigen Armen mit drei Krallen und mächtigen Beinen. Klassische Theropoden-Silhouette. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.58, 0.54, 0.44),
    light=(0.74, 0.70, 0.58),
    dark=(0.36, 0.33, 0.28),
    darker=(0.20, 0.18, 0.15),
    belly=(0.92, 0.88, 0.76),
    mouth=(0.80, 0.38, 0.40),
    eye=(0.92, 0.70, 0.16),
)

RECIPE = dict(
    id="Megalosaurus", plan="Raptor", base_scale=1.1,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.4, body_len=2.1, neck_len=0.75, hip_x=-0.9,
                        back_z=1.85, body_rise=0.25, body_curve=1.5, body_w=1.1, body_h=1.1, tail_base=0.72,
                        tail_end=0.13, tail_lift=0.2, tail_bend=1.1, neck_angle=40, neck_bend=-6, neck_w=0.72,
                        neck_end=0.66),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.88, scale_shape="box",
    ),
    head=C(theropod_head, scale=0.88, snout=1.0, height=1.05, width=1.15, jaw_open=18, brow_horns=False, bumps=3,
           tooth_len=1.1),
    limbs=[
        C(arms, style="short", length=0.78, thick=1.25, claws=3, claw_len=1.0),
        C(biped_legs, stride=(20, -12), scale=0.9, thick=1.05, meta=1.0, foot="claw", toes=3, dew=True),
    ],
    features=[
        C(spots, kinds=("body", "tail", "neck"), n=9, size=0.18, role="gd", seed=11, lod=LOD_CORE),
    ],
)


def build():
    return assemble(RECIPE)

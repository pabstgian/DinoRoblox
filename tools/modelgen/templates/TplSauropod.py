"""Vorlage Sauropode (Brachiosaurus-Typ: hoher Rücken vorne, Nasenbogen). Für Diplodocus: neck_angle ~25,
längerer Schwanz, arch=0. Bauplan Sauropod."""
from lib import *

RECIPE = dict(
    id="TplSauropod", plan="Sauropod", base_scale=0.75,
    palette=palette((0.52, 0.58, 0.66), dark=(0.33, 0.38, 0.46), darker=(0.22, 0.25, 0.32), belly=(0.86, 0.84, 0.78)),
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=4, tail_len=3.8, body_len=2.8, neck_len=3.5, hip_x=-1.2,
                        back_z=2.9, body_rise=0.35, body_curve=1.0, body_arch=0.2, body_w=1.5, body_h=1.5,
                        tail_base=0.85, tail_end=0.13, tail_lift=-0.9, tail_bend=0.8, neck_angle=64, neck_bend=-6,
                        neck_w=0.82, neck_end=0.42),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85, stripes_on=("tail", "body", "neck"),
        scales_on=("tail", "body"),
    ),
    head=C(sauropod_head, scale=0.75, arch=1.0, tilt=-28),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.05, thick=1.35, thigh=1.05, shin=1.0, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=1.05, thick=1.2, thigh=1.2, shin=1.1, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[],
)


def build():
    return assemble(RECIPE)

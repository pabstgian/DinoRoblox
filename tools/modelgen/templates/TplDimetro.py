"""Vorlage Trias/Sonstige (Dimetrodon): gespreizte Beine, grosser Kopf mit Zähnen, Rückensegel (peak).
Postosuchus: gleiche Beine + theropod_head + scutes(). Bauplan Sprawler."""
from lib import *

RECIPE = dict(
    id="TplDimetro", plan="Sprawler", base_scale=1.0,
    palette=palette((0.6, 0.42, 0.3), dark=(0.42, 0.24, 0.16), darker=(0.26, 0.14, 0.1), light=(0.86, 0.5, 0.26),
                    belly=(0.92, 0.84, 0.7)),
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=1, tail_len=3.0, body_len=2.4, neck_len=0.4, hip_x=-1.0,
                        back_z=1.25, body_rise=0.05, body_curve=1.0, body_w=1.0, body_h=0.85, tail_base=0.6,
                        tail_end=0.1, tail_lift=-0.2, tail_bend=1.2, neck_angle=10, neck_w=0.68, neck_end=0.66),
        tail_joints=3, belly_from=3, hip_u=0.15, shoulder_u=0.86, scales_on=("tail",),
    ),
    head=C(theropod_head, scale=0.62, snout=0.9, height=1.15, jaw_open=12, brow_horns=False, bumps=2),
    limbs=[
        C(quad_legs, stride=10,
          hind=dict(scale=0.55, thick=0.9, hip_a=-10, knee=-70, ankle=80, foot="claw", toes=3),
          front=dict(scale=0.52, thick=0.9, hip_a=-10, knee=50, ankle=-30, foot="claw", toes=3)),
    ],
    features=[C(sail, kinds=("body", "neck"), u_from=0.0, u_to=0.95, height=1.6, n=8, profile="peak")],
)


def build():
    return assemble(RECIPE)

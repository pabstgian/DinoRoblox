"""Vorlage Dickkopf (Pachycephalosaurus, Stygimoloch mit spikes=True). Zweibeiner mit kurzen Armen.
Bauplan Ornithopod."""
from lib import *

RECIPE = dict(
    id="TplPachy", plan="Ornithopod", base_scale=1.0,
    palette=palette((0.66, 0.55, 0.4), dark=(0.45, 0.32, 0.22), darker=(0.3, 0.2, 0.13), light=(0.82, 0.72, 0.55),
                    belly=(0.95, 0.9, 0.78)),
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=2.9, body_len=1.8, neck_len=0.75, hip_x=-0.6,
                        back_z=2.2, body_rise=0.3, body_curve=1.2, body_w=1.0, body_h=1.05, tail_base=0.64,
                        tail_end=0.12, tail_lift=0.1, tail_bend=1.0, neck_angle=50, neck_bend=-25, neck_w=0.55,
                        neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.3, shoulder_u=0.9,
    ),
    head=C(dome_head, scale=0.8, dome=1.0, spikes=False, tilt=-15),
    limbs=[
        C(arms, style="long", length=0.7, thick=0.8, claws=3, upper_a=-60, lower_a=-20),
        C(biped_legs, stride=(18, -12), scale=0.85, thick=0.9, foot="claw", toes=3, claws=True, dew=False),
    ],
    features=[],
)


def build():
    return assemble(RECIPE)

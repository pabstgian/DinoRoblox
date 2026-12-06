"""Vorlage Raptor (Velociraptor/Deinonychus/Utahraptor/Troodon): schlank, gefiedert, lange Arme,
Sichelkralle, langer steifer Schwanz. Bauplan Raptor."""
from lib import *

RECIPE = dict(
    id="TplRaptor", plan="Raptor", base_scale=1.0,
    palette=palette((0.62, 0.48, 0.34), dark=(0.36, 0.24, 0.16), darker=(0.24, 0.15, 0.1), light=(0.78, 0.64, 0.46),
                    eye=(0.98, 0.62, 0.12)),
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.4, body_len=1.7, neck_len=0.85, hip_x=-0.6,
                        back_z=2.0, body_rise=0.2, body_curve=1.0, body_w=0.72, body_h=0.78, tail_base=0.5,
                        tail_end=0.1, tail_lift=0.3, tail_bend=1.0, neck_angle=58, neck_bend=-30, neck_w=0.44,
                        neck_end=0.38),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.9, scale_shape="pyramid",
    ),
    head=C(theropod_head, scale=0.56, snout=1.3, height=0.85, jaw_open=16, brow_horns=False, bumps=0),
    limbs=[
        C(arms, style="long", length=1.15, thick=0.8, claws=3, claw_len=1.1, upper_a=-35, lower_a=-55, hand_a=-30,
          feathers=3),
        C(biped_legs, stride=(18, -10), scale=0.74, thick=0.72, meta=1.35, foot="claw", toes=3, sickle=True,
          dew=False),
    ],
    features=[
        C(feathers, region="tail", u_from=0.0, u_to=0.45, n=3, length=0.55, width=0.16, spread=30),
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=2, length=0.3, width=0.12, sides=False, top=True),
        C(feather_crest, n=4, length=0.55, width=0.12),
    ],
)


def build():
    return assemble(RECIPE)

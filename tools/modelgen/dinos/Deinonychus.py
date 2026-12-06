"""Deinonychus – kraeftiger, gefiederter Raptor: rostrot mit schwarzblauen Streifen, tiefer Kopf mit Brauen,
grosse Federfluegel, auffaellige Sichelkralle, Federfaecher an der Schwanzspitze. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.84, 0.38, 0.14),
    light=(0.95, 0.60, 0.28),
    dark=(0.20, 0.17, 0.26),
    darker=(0.09, 0.08, 0.13),
    belly=(0.97, 0.88, 0.70),
    mouth=(0.84, 0.36, 0.40),
    eye=(1.0, 0.82, 0.10),
)

RECIPE = dict(
    id="Deinonychus", plan="Raptor", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.3, body_len=1.8, neck_len=0.8, hip_x=-0.6,
                        back_z=2.0, body_rise=0.25, body_curve=1.0, body_w=0.82, body_h=0.88, tail_base=0.56,
                        tail_end=0.1, tail_lift=0.25, tail_bend=0.6, neck_angle=55, neck_bend=-28, neck_w=0.5,
                        neck_end=0.42),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.9, scale_shape="pyramid",
    ),
    head=C(theropod_head, scale=0.64, snout=1.2, height=1.0, width=0.95, jaw_open=18, brow_horns=True, bumps=2,
           tooth_len=1.1),
    limbs=[
        C(arms, style="long", length=1.25, thick=0.9, claws=3, claw_len=1.3, upper_a=-35, lower_a=-55, hand_a=-30),
        C(biped_legs, stride=(20, -12), scale=0.78, thick=0.85, meta=1.3, foot="claw", toes=3, sickle=True,
          dew=False),
    ],
    features=[
        C(feathers, region="arms", n=4, length=0.6, width=0.22, role="gl", role2="gd"),
        C(feathers, region="tail", u_from=0.0, u_to=0.4, n=3, length=0.75, width=0.2, spread=40, lift=8),
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=2, length=0.32, width=0.13, sides=False, top=True),
        C(feather_crest, n=3, length=0.35, width=0.1),
    ],
)


def build():
    return assemble(RECIPE)

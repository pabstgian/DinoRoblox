"""Compsognathus – winzig, huehnergross: gelbgruen mit braunen Flecken, flinke lange Beine, langer duenner Schwanz,
grosser Kopf im Verhaeltnis, zwei kleine Greifarme. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.72, 0.78, 0.36),
    light=(0.86, 0.90, 0.54),
    dark=(0.42, 0.50, 0.20),
    darker=(0.30, 0.22, 0.12),
    belly=(0.98, 0.94, 0.78),
    mouth=(0.88, 0.44, 0.46),
    eye=(0.96, 0.52, 0.12),
)

RECIPE = dict(
    id="Compsognathus", plan="Raptor", base_scale=0.6,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.6, body_len=1.5, neck_len=0.7, hip_x=-0.55,
                        back_z=1.9, body_rise=0.15, body_curve=1.0, body_w=0.62, body_h=0.66, tail_base=0.4,
                        tail_end=0.07, tail_lift=0.1, tail_bend=0.8, neck_angle=55, neck_bend=-30, neck_w=0.34,
                        neck_end=0.3),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.9, scale_shape="pyramid",
    ),
    head=C(theropod_head, scale=0.55, snout=1.2, height=0.8, width=0.8, jaw_open=14, brow_horns=False, bumps=0,
           eye_size=1.4, tooth_len=0.8),
    limbs=[
        C(arms, style="long", length=0.75, thick=0.7, claws=2, claw_len=0.9, upper_a=-40, lower_a=-50, hand_a=-30),
        C(biped_legs, stride=(18, -10), scale=0.82, thick=0.6, meta=1.5, foot="claw", toes=3, dew=False),
    ],
    features=[
        C(spots, kinds=("body", "tail", "neck"), n=9, size=0.13, role="gdd", seed=5, lod=LOD_CORE),
    ],
)


def build():
    return assemble(RECIPE)

"""Allosaurus – schlanker Jura-Jäger: längerer Schwanz, lange Arme mit 3 Krallen, Hörnchen vor den Augen,
Brauenkämme, mittellange Schnauze. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.90, 0.58, 0.26),            # g  orange-ocker
    light=(0.98, 0.76, 0.44),
    dark=(0.52, 0.27, 0.12),       # gd dunkle Streifen
    darker=(0.27, 0.14, 0.08),
    belly=(0.96, 0.89, 0.70),
    mouth=(0.80, 0.36, 0.40),
    eye=(0.98, 0.80, 0.15),
)

RECIPE = dict(
    id="Allosaurus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=4.6, body_len=2.3, neck_len=1.05, hip_x=-1.05,
                        back_z=2.07, body_rise=0.3, body_w=0.98, body_h=1.08, tail_base=0.66, tail_end=0.13,
                        tail_lift=0.35, neck_angle=62, neck_bend=-34, neck_w=0.66, neck_end=0.56),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.85,
    ),
    head=C(theropod_head, scale=0.96, snout=1.15, width=0.72, height=0.9, jaw_open=18, teeth=True,
           brow_horns=False, bumps=2),
    limbs=[
        C(arms, style="long", length=1.1, thick=0.9, claws=3, claw_len=1.5, upper_a=-62, lower_a=35, hand_a=-40),
        C(biped_legs, stride=(22, -12), foot="claw", toes=3, dew=True, thick=0.9, scale=1.0),
    ],
    features=[
        C(horns, where="brow", length=0.55, base=0.14, segs=2, up=62, out=10, curve=-8, role="gd", tip_role="gdd"),
    ],
)


def build():
    return assemble(RECIPE)

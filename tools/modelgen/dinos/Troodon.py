"""Troodon – schlanker Nachtjaeger: schiefergrauer Koerper, kleiner Kopf mit riesigen Augen, lange duenne Beine,
langer Hals, gefiederte Arme, kleiner Federschopf. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.40, 0.46, 0.60),
    light=(0.62, 0.70, 0.82),
    dark=(0.22, 0.26, 0.38),
    darker=(0.12, 0.14, 0.22),
    belly=(0.92, 0.93, 0.95),
    mouth=(0.80, 0.42, 0.50),
    eye=(1.0, 0.92, 0.20),
)

RECIPE = dict(
    id="Troodon", plan="Raptor", base_scale=0.9,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=3.0, body_len=1.5, neck_len=1.1, hip_x=-0.55,
                        back_z=2.15, body_rise=0.2, body_curve=1.0, body_w=0.6, body_h=0.66, tail_base=0.4,
                        tail_end=0.08, tail_lift=0.2, tail_bend=0.7, neck_angle=62, neck_bend=-30, neck_w=0.36,
                        neck_end=0.3),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.9, scale_shape="pyramid",
    ),
    head=C(theropod_head, scale=0.5, snout=0.95, height=0.95, width=0.95, jaw_open=12, brow_horns=False, bumps=0,
           eye_size=2.0, tooth_len=0.8),
    limbs=[
        C(arms, style="long", length=1.1, thick=0.7, claws=3, claw_len=1.0, upper_a=-35, lower_a=-55, hand_a=-30),
        C(biped_legs, stride=(18, -10), scale=0.8, thick=0.6, meta=1.6, shin=1.15, foot="claw", toes=3,
          dew=False),
    ],
    features=[
        C(feathers, region="arms", n=3, length=0.45, width=0.16, role="gl", role2="gd"),
        C(feathers, region="tail", u_from=0.0, u_to=0.4, n=3, length=0.4, width=0.13, spread=30),
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=3, length=0.25, width=0.1, sides=False, top=True),
        C(feather_crest, n=3, length=0.3, width=0.09),
    ],
)


def build():
    return assemble(RECIPE)

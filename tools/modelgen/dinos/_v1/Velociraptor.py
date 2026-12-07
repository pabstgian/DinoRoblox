"""Velociraptor – truthahngrosser, gefiederter Jaeger: sandbrauner Koerper mit dunklen Streifen, schmale lange Schnauze,
lange Federarme, Sichelkralle, steifer Schwanz mit Federfahne. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.80, 0.68, 0.48),
    light=(0.92, 0.82, 0.62),
    dark=(0.45, 0.30, 0.18),
    darker=(0.25, 0.16, 0.10),
    belly=(0.96, 0.90, 0.76),
    mouth=(0.86, 0.40, 0.42),
    eye=(0.98, 0.78, 0.12),
)

RECIPE = dict(
    id="Velociraptor", plan="Raptor", base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.5, body_len=1.7, neck_len=0.85, hip_x=-0.6,
                        back_z=2.0, body_rise=0.2, body_curve=1.0, body_w=0.68, body_h=0.74, tail_base=0.46,
                        tail_end=0.09, tail_lift=0.2, tail_bend=0.5, neck_angle=58, neck_bend=-30, neck_w=0.42,
                        neck_end=0.36),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.9, scale_shape="pyramid",
    ),
    head=C(theropod_head, scale=0.55, snout=1.45, height=0.75, width=0.85, jaw_open=14, brow_horns=False, bumps=0),
    limbs=[
        C(arms, style="long", length=1.15, thick=0.8, claws=3, claw_len=1.1, upper_a=-35, lower_a=-55, hand_a=-30,
          feathers=0),
        C(biped_legs, stride=(18, -10), scale=0.74, thick=0.72, meta=1.35, foot="claw", toes=3, sickle=True,
          dew=False),
    ],
    features=[
        C(feathers, region="tail", u_from=0.0, u_to=0.5, n=4, length=0.6, width=0.16, spread=25, lift=5),
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=2, length=0.3, width=0.12, sides=False, top=True),
        C(feathers, region="arms", n=4, length=0.55, width=0.2),
        C(feather_crest, n=3, length=0.4, width=0.1),
    ],
)


def build():
    return assemble(RECIPE)

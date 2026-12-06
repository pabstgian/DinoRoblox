"""Utahraptor – der Riese unter den Raptoren: massiger dunkelbrauner Koerper mit orangen Streifen, kraeftige Beine,
riesige Sichelkralle, breiter Schaedel mit Brauenhoernchen, nur wenig Federn (Arme und Schwanzfransen). Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.40, 0.28, 0.20),
    light=(0.58, 0.42, 0.30),
    dark=(0.86, 0.46, 0.10),
    darker=(0.16, 0.10, 0.08),
    belly=(0.90, 0.80, 0.62),
    mouth=(0.78, 0.34, 0.36),
    eye=(0.98, 0.40, 0.10),
)

RECIPE = dict(
    id="Utahraptor", plan="Raptor", base_scale=1.25,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.0, body_len=1.9, neck_len=0.75, hip_x=-0.6,
                        back_z=1.95, body_rise=0.2, body_curve=1.0, body_w=1.0, body_h=1.02, tail_base=0.66,
                        tail_end=0.13, tail_lift=0.15, tail_bend=0.7, neck_angle=50, neck_bend=-25, neck_w=0.62,
                        neck_end=0.52),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.9, scale_shape="pyramid",
    ),
    head=C(theropod_head, scale=0.72, snout=1.05, height=1.05, width=1.1, jaw_open=20, brow_horns=True, bumps=3,
           tooth_len=1.15),
    limbs=[
        C(arms, style="long", length=1.15, thick=1.05, claws=3, claw_len=1.6, upper_a=-38, lower_a=-52, hand_a=-30),
        C(biped_legs, stride=(18, -12), scale=0.8, thick=1.05, meta=1.15, foot="claw", toes=3, sickle=True,
          dew=False),
    ],
    features=[
        C(feathers, region="arms", n=3, length=0.5, width=0.2, role="gd", role2="gl"),
        C(feathers, region="tail", u_from=0.0, u_to=0.35, n=2, length=0.5, width=0.16, spread=30),
        C(spots, kinds=("body", "tail"), n=6, size=0.14, role="gdd", seed=3, lod=LOD_DETAIL),
    ],
)


def build():
    return assemble(RECIPE)

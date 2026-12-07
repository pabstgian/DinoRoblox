"""Dimetrodon – niedriger Spreizbeiner mit riesigem Rueckensegel: rotorange Haut, gelbe/rote Segelbahnen mit
Dornfortsaetzen, grosser tiefer Kopf mit Fangzaehnen, kurze breite Beine, kraeftiger Schwanz. Bauplan Sprawler."""
from lib import *

PAL = palette(
    (0.78, 0.36, 0.22),
    light=(0.96, 0.66, 0.30),
    dark=(0.50, 0.18, 0.12),
    darker=(0.28, 0.09, 0.07),
    belly=(0.96, 0.86, 0.66),
    mouth=(0.86, 0.36, 0.40),
    eye=(0.98, 0.84, 0.14),
)

RECIPE = dict(
    id="Dimetrodon", plan="Sprawler", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=3.2, body_len=2.5, neck_len=0.4, hip_x=-1.0,
                        back_z=1.25, body_rise=0.05, body_curve=1.0, body_w=1.0, body_h=0.88, tail_base=0.6,
                        tail_end=0.1, tail_lift=-0.2, tail_bend=1.2, neck_angle=10, neck_w=0.7, neck_end=0.66),
        tail_joints=3, belly_from=3, hip_u=0.15, shoulder_u=0.86, scales_on=(),
    ),
    head=C(theropod_head, scale=0.64, snout=0.95, height=1.2, width=0.9, jaw_open=14, brow_horns=False, bumps=2),
    limbs=[
        C(quad_legs, stride=10,
          hind=dict(scale=0.56, thick=0.95, hip_a=-10, knee=-70, ankle=80, foot="claw", toes=3),
          front=dict(scale=0.52, thick=0.9, hip_a=-10, knee=50, ankle=-30, foot="claw", toes=3)),
    ],
    features=[
        C(sail, kinds=("body", "neck"), u_from=0.0, u_to=0.98, height=2.0, n=9, profile="peak", role="gl",
          role2="b", spine_role="gdd", edge_role="gd"),
    ],
)


def build():
    return assemble(RECIPE)

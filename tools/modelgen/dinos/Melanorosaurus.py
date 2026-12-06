"""Melanorosaurus – "Schwarzberg-Echse": schwerer früher Vierbeiner mit dicken Säulenbeinen, kurzem Hals, kleinem
Kopf, langem kräftigem Schwanz. Bauplan Sauropod."""
from lib import *

PAL = palette(
    (0.47, 0.36, 0.34),          # g  Dunkelbraun-Mauve
    dark=(0.30, 0.22, 0.22),
    darker=(0.17, 0.12, 0.13),
    belly=(0.88, 0.80, 0.68),
    mouth=(0.76, 0.36, 0.40),
    eye=(0.96, 0.64, 0.12),
)

RECIPE = dict(
    id="Melanorosaurus",
    plan="Sauropod",
    base_scale=0.9,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=3, tail_len=3.8, body_len=2.7, neck_len=2.0, hip_x=-1.2,
                        back_z=2.4, body_rise=0.2, body_curve=1.0, body_arch=0.1, body_w=1.55, body_h=1.5,
                        tail_base=0.95, tail_end=0.12, tail_lift=-0.2, tail_bend=1.2, neck_angle=38, neck_bend=-3,
                        neck_w=0.8, neck_end=0.5),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("tail", "body"),
    ),
    head=C(sauropod_head, scale=0.68, arch=0.0, snout=0.9, tilt=-15),
    limbs=[
        C(quad_legs, stride=6,
          hind=dict(scale=1.0, thick=1.4, thigh=1.0, shin=0.95, meta=0.5, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=0.9, thick=1.25, thigh=1.0, shin=0.95, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[],
)


def build():
    return assemble(RECIPE)

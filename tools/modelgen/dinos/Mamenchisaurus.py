"""Mamenchisaurus – extrem langer, schräg aufragender Hals aus 6 Segmenten, schlanker Rumpf, kleiner Kopf,
kurzer Keulenschwanz-Stummel. Bauplan Sauropod."""
from lib import *

PAL = palette(
    (0.74, 0.30, 0.26),          # g  Karminrot
    dark=(0.48, 0.17, 0.16),
    darker=(0.28, 0.10, 0.11),
    belly=(0.96, 0.86, 0.68),
    mouth=(0.88, 0.45, 0.48),
    eye=(0.98, 0.85, 0.20),
)

RECIPE = dict(
    id="Mamenchisaurus",
    plan="Sauropod",
    base_scale=0.62,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=6, tail_len=2.8, body_len=2.4, neck_len=6.2, hip_x=-1.1,
                        back_z=2.55, body_rise=0.3, body_curve=1.0, body_arch=0.1, body_w=1.2, body_h=1.3,
                        tail_base=0.7, tail_end=0.16, tail_lift=-0.4, tail_bend=1.0, neck_angle=40, neck_bend=-1.5,
                        neck_w=0.6, neck_end=0.3),
        tail_joints=2, neck_joints=4, belly_from=1, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("body", "neck"), scales_on=("body",),
    ),
    head=C(sauropod_head, scale=0.62, arch=0.3, snout=1.0, tilt=-18),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=0.95, thick=1.1, thigh=0.95, shin=0.95, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=0.95, thick=1.0, thigh=1.1, shin=1.0, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[],
)


def build():
    return assemble(RECIPE)

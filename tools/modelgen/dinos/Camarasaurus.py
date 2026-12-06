"""Camarasaurus – "Kammerechse": gedrungener Sauropode, kurzer dicker Hals, hoher kastiger Kopf mit stumpfer Schnauze,
kurzer Schwanz, massiger Rumpf. Bauplan Sauropod."""
from lib import *

PAL = palette(
    (0.80, 0.66, 0.30),          # g  Senfgelb
    dark=(0.55, 0.40, 0.16),
    darker=(0.34, 0.24, 0.10),
    belly=(0.96, 0.92, 0.76),
    mouth=(0.84, 0.40, 0.42),
    eye=(0.35, 0.65, 0.30),
)

RECIPE = dict(
    id="Camarasaurus",
    plan="Sauropod",
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=3.0, body_len=2.7, neck_len=2.2, hip_x=-1.2,
                        back_z=2.6, body_rise=0.35, body_curve=1.0, body_arch=0.2, body_w=1.7, body_h=1.65,
                        tail_base=1.0, tail_end=0.14, tail_lift=-0.7, tail_bend=1.0, neck_angle=42, neck_bend=-3,
                        neck_w=1.1, neck_end=0.7),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("tail", "body"),
    ),
    head=C(sauropod_head, scale=0.95, arch=0.55, snout=0.6, width=1.25, height=1.35, tilt=-22),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.0, thick=1.5, thigh=1.0, shin=0.92, meta=0.42, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=1.0, thick=1.35, thigh=1.1, shin=1.0, meta=0.48, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[],
)


def build():
    return assemble(RECIPE)

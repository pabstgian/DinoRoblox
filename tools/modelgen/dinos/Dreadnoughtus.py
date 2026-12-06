"""Dreadnoughtus – "Fürchtenichts": extrem breiter, schwerer Panzer-Rumpf, kurzer dicker Hals, mächtiger Schwanz,
Säulenbeine wie Schlachtschiff-Pfeiler. Grösseres base_scale. Bauplan Sauropod."""
from lib import *

PAL = palette(
    (0.30, 0.38, 0.55),          # g  Marineblau
    dark=(0.17, 0.22, 0.36),
    darker=(0.09, 0.12, 0.22),
    belly=(0.84, 0.82, 0.74),
    mouth=(0.80, 0.38, 0.44),
    eye=(0.95, 0.35, 0.20),
    stripe=(0.55, 0.20, 0.20),
)

RECIPE = dict(
    id="Dreadnoughtus",
    plan="Sauropod",
    base_scale=1.1,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=3.4, body_len=3.0, neck_len=2.3, hip_x=-1.3,
                        back_z=2.5, body_rise=0.2, body_curve=1.0, body_arch=0.15, body_w=2.2, body_h=1.8,
                        tail_base=1.3, tail_end=0.14, tail_lift=-0.5, tail_bend=1.0, neck_angle=36, neck_bend=-2,
                        neck_w=1.25, neck_end=0.65),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("tail", "body"),
    ),
    head=C(sauropod_head, scale=0.68, arch=0.1, snout=0.9, width=1.1, tilt=-20),
    limbs=[
        C(quad_legs, stride=5,
          hind=dict(scale=1.0, thick=1.85, thigh=0.95, shin=0.85, meta=0.4, knee=-8, ankle=8, foot="pillar", toes=3),
          front=dict(scale=0.95, thick=1.7, thigh=1.0, shin=0.9, meta=0.42, knee=5, ankle=-5, foot="pillar", toes=3)),
    ],
    features=[
        C(armor_plates, kinds=("body",), n=3, rows=(0.0, 50.0), size=0.5, knobs=False, side_spikes=False,
          role="gd", u_from=0.15, u_to=0.85),
    ],
)


def build():
    return assemble(RECIPE)

"""Saltasaurus – kleiner gepanzerter Sauropode: Knubbel-Panzerplatten über Rücken und Schwanz, kurzer Hals,
gedrungener Körper. Bauplan Sauropod."""
from lib import *

PAL = palette(
    (0.74, 0.62, 0.46),          # g  Sandbraun
    dark=(0.50, 0.38, 0.26),
    darker=(0.30, 0.20, 0.14),
    belly=(0.95, 0.90, 0.78),
    mouth=(0.84, 0.42, 0.44),
    eye=(0.55, 0.80, 0.30),
    stripe=(0.62, 0.34, 0.22),
)

RECIPE = dict(
    id="Saltasaurus",
    plan="Sauropod",
    base_scale=0.9,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=3.0, body_len=2.5, neck_len=2.0, hip_x=-1.1,
                        back_z=2.3, body_rise=0.3, body_curve=1.0, body_arch=0.15, body_w=1.6, body_h=1.5,
                        tail_base=0.9, tail_end=0.14, tail_lift=-0.5, tail_bend=1.0, neck_angle=40, neck_bend=-3,
                        neck_w=0.95, neck_end=0.55),
        tail_joints=3, neck_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("body", "neck"), scales_on=(),
    ),
    head=C(sauropod_head, scale=0.7, arch=0.0, snout=0.9, tilt=-18),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=0.95, thick=1.4, thigh=0.95, shin=0.9, meta=0.42, knee=-10, ankle=10, foot="pillar", toes=3),
          front=dict(scale=0.9, thick=1.25, thigh=1.0, shin=0.95, meta=0.46, knee=6, ankle=-6, foot="pillar", toes=3)),
    ],
    features=[
        C(armor_plates, kinds=("body", "tail"), n=6, rows=(0.0, 50.0), size=0.34, knobs=True, side_spikes=False,
          role="gd", knob_role="gdd", u_from=0.15, u_to=0.95),
    ],
)


def build():
    return assemble(RECIPE)

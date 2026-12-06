"""Barosaurus – schwerer Diplodocide mit hoch aufgerichtetem langem Hals (steiler als Diplodocus), schlankem
Peitschenschwanz und flachem Kopf. Bauplan Sauropod."""
from lib import *


def whip_tail(d):
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    f = Frame(tip, pitch(d.spine.of("tail")[0].a))
    for i in range(3):
        w = 0.07 - 0.015 * i
        d.box(f"whip{i}", (0.34, w, w), (-0.14 - 0.3 * i, 0, 0), "gdd" if i % 2 else "gd", j, frame=f)


PAL = palette(
    (0.68, 0.54, 0.76),          # g  Flieder
    dark=(0.44, 0.32, 0.54),
    darker=(0.27, 0.18, 0.34),
    belly=(0.95, 0.90, 0.82),
    mouth=(0.78, 0.30, 0.36),
    eye=(0.30, 0.55, 0.85),
)

RECIPE = dict(
    id="Barosaurus",
    plan="Sauropod",
    base_scale=0.7,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=5, tail_len=4.6, body_len=2.6, neck_len=4.2, hip_x=-1.1,
                        back_z=2.5, body_rise=0.5, body_curve=1.0, body_arch=0.15, body_w=1.4, body_h=1.45,
                        tail_base=0.8, tail_end=0.09, tail_lift=-0.7, tail_bend=1.4, neck_angle=58, neck_bend=-3,
                        neck_w=0.72, neck_end=0.3),
        tail_joints=3, neck_joints=4, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("body",),
    ),
    head=C(sauropod_head, scale=0.65, arch=0.0, snout=1.2, tilt=-25),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.0, thick=1.3, thigh=1.0, shin=0.95, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=1.05, thick=1.15, thigh=1.15, shin=1.05, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[],
    extras=[whip_tail],
)


def build():
    return assemble(RECIPE)

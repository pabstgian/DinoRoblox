"""Supersaurus – gewaltiger Diplodocide: sehr langer waagrechter Hals und Peitschenschwanz, hoher breiter Rumpf
mit Stachelkamm, flacher Kopf. Bauplan Sauropod."""
from lib import *


def whip_tail(d):
    tip = d.anchors["tail_tip"]
    j = d.spine.last_tail_joint
    f = Frame(tip, pitch(d.spine.of("tail")[0].a))
    for i in range(3):
        w = 0.07 - 0.015 * i
        d.box(f"whip{i}", (0.34, w, w), (-0.14 - 0.3 * i, 0, 0), "gdd" if i % 2 else "gd", j, frame=f)


PAL = palette(
    (0.62, 0.66, 0.46),          # g  Salbeigrün-Khaki
    dark=(0.40, 0.44, 0.26),
    darker=(0.22, 0.26, 0.14),
    belly=(0.94, 0.90, 0.74),
    mouth=(0.84, 0.42, 0.44),
    eye=(0.98, 0.72, 0.18),
)

RECIPE = dict(
    id="Supersaurus",
    plan="Sauropod",
    base_scale=0.68,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=5, tail_len=5.0, body_len=2.7, neck_len=4.4, hip_x=-1.2,
                        back_z=2.8, body_rise=0.15, body_curve=1.0, body_arch=0.2, body_w=1.5, body_h=1.6,
                        tail_base=0.85, tail_end=0.1, tail_lift=-0.6, tail_bend=1.4, neck_angle=28, neck_bend=-1.5,
                        neck_w=0.75, neck_end=0.3),
        tail_joints=3, neck_joints=4, belly_from=2, hip_u=0.2, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=("body",), scale_shape="pyramid",
    ),
    head=C(sauropod_head, scale=0.66, arch=0.0, snout=1.2, tilt=-12),
    limbs=[
        C(quad_legs, stride=7,
          hind=dict(scale=1.05, thick=1.35, thigh=1.05, shin=1.0, meta=0.45, knee=-12, ankle=12, foot="pillar", toes=3),
          front=dict(scale=1.0, thick=1.2, thigh=1.1, shin=1.0, meta=0.5, knee=8, ankle=-8, foot="pillar", toes=3)),
    ],
    features=[
        C(back_plates, n=6, kinds=("body",), u_from=0.1, u_to=0.95, height=0.45, shape="spike", alternate=False,
          role="gd", tip_role="gdd", peak=0.5),
    ],
    extras=[whip_tail],
)


def build():
    return assemble(RECIPE)

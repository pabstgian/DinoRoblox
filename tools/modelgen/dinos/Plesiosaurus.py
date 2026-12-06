"""Plesiosaurus – breiter Rumpf, langer geschwungener Hals mit kleinem Kopf, kurzer Schwanz, 4 grosse Paddel.
Bauplan MarineReptile."""
from lib import *


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken des Rumpfes."""
    for sg in d.spine.of("body"):
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                  "b", sg.joint, frame=sg.frame)


PAL = palette(
    (0.42, 0.56, 0.28),            # g  Oliv-Grün
    light=(0.58, 0.70, 0.40),
    belly=(0.94, 0.90, 0.68),      # b  gelblicher Bauch
    mouth=(0.88, 0.45, 0.40),
    eye=(0.95, 0.55, 0.15),
    stripe=(0.80, 0.46, 0.14),     # orange Streifen/Platten
)

RECIPE = dict(
    id="Plesiosaurus",
    plan="MarineReptile",
    base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=3, n_neck=4, tail_len=2.0, body_len=3.0, neck_len=4.2, hip_x=-1.5,
                        back_z=1.3, body_rise=0.0, body_curve=1.0, body_arch=0.15, body_w=2.0, body_h=1.3,
                        tail_base=0.8, tail_end=0.2, tail_lift=0.3, tail_bend=1.2, tail_flat=0.8, neck_angle=50,
                        neck_bend=-13, neck_w=0.85, neck_end=0.45),
        tail_joints=2, belly_from=1, hip_u=0.1, shoulder_u=0.85, stripes_on=("tail", "body", "neck"), scale_size=0.7,
    ),
    head=C(marine_head, scale=0.6, snout=1.15, width=0.95, height=0.95, jaw_open=14, eye_size=1.4, bumps=1),
    limbs=[C(flippers, front=dict(length=2.0, width=0.85, sweep=55, droop=22),
             back=dict(length=1.9, width=0.8, sweep=60, droop=20))],
    features=[
        C(tail_fin, style="paddle", height=0.6, length=0.8),
    ],
    extras=[flank_band],
)


def build():
    return assemble(RECIPE)

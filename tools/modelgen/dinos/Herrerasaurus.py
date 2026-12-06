"""Herrerasaurus – kraeftiger Urjaeger: rotbrauner Koerper, grosser tiefer Kopf mit Brauenwulst, kurze Greifarme,
kraeftige Hinterbeine, mittellanger Hals. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.64, 0.27, 0.20),
    light=(0.80, 0.45, 0.32),
    dark=(0.38, 0.14, 0.12),
    darker=(0.22, 0.08, 0.08),
    belly=(0.95, 0.85, 0.68),
    mouth=(0.85, 0.36, 0.40),
    eye=(0.98, 0.70, 0.12),
)

RECIPE = dict(
    id="Herrerasaurus", plan="Raptor", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.5, body_len=2.0, neck_len=0.8, hip_x=-0.7,
                        back_z=2.0, body_rise=0.25, body_curve=1.2, body_w=0.95, body_h=0.95, tail_base=0.62,
                        tail_end=0.1, tail_lift=0.3, tail_bend=1.0, neck_angle=50, neck_bend=-25, neck_w=0.58,
                        neck_end=0.52),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.9, scale_size=0.85,
    ),
    head=C(theropod_head, scale=0.72, snout=1.3, height=1.0, width=0.9, jaw_open=18, brow_horns=False, bumps=2),
    limbs=[
        C(arms, style="short", length=0.95, thick=0.85, claws=3),
        C(biped_legs, stride=(22, -12), scale=0.8, thick=0.95, meta=1.1, foot="claw", toes=3, dew=True),
    ],
    features=[],
)


def build():
    return assemble(RECIPE)

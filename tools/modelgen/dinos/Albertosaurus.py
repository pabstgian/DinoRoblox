"""Albertosaurus – schlanker Tyrannosauride: kleinerer Kopf mit Hörnchen-Kämmen über den Augen, lange Beine,
kleine 2-Finger-Ärmchen, schmaler Rumpf. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.68, 0.54, 0.76),            # g  Flieder
    light=(0.84, 0.74, 0.90),
    dark=(0.38, 0.26, 0.48),
    darker=(0.19, 0.12, 0.26),
    belly=(0.94, 0.90, 0.82),
    mouth=(0.82, 0.38, 0.46),
    eye=(0.98, 0.78, 0.15),
)

RECIPE = dict(
    id="Albertosaurus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=4.2, body_len=2.1, neck_len=0.9, hip_x=-1.0,
                        back_z=2.12, body_rise=0.38, body_w=0.98, body_h=1.02, tail_base=0.64, tail_end=0.13,
                        tail_lift=0.5, neck_angle=62, neck_bend=-32, neck_w=0.68, neck_end=0.6),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.85,
    ),
    head=C(theropod_head, scale=0.92, snout=1.12, width=0.76, height=0.8, jaw_open=20, teeth=True,
           brow_horns=False, bumps=2),
    limbs=[
        C(arms, style="short", length=0.78, thick=0.9, claws=2),
        C(biped_legs, stride=(22, -12), foot="claw", toes=3, dew=True, thick=0.88, scale=1.05, shin=1.08),
    ],
    features=[
        C(horns, where="brow", length=0.3, base=0.1, segs=2, up=62, out=6, curve=-6, role="gd", tip_role="gdd"),
    ],
)


def build():
    return assemble(RECIPE)

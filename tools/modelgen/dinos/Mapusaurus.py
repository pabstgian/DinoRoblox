"""Mapusaurus – Riesenjäger Südamerikas: langer schmaler Kopf mit gezacktem Nasenkamm und Brauenhörnern,
lange Beine, schlanker Hals, kleine 3-Finger-Arme. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.84, 0.54, 0.44),            # g  Lachsrosa-Terrakotta
    light=(0.95, 0.72, 0.60),
    dark=(0.45, 0.24, 0.20),
    darker=(0.26, 0.13, 0.12),
    belly=(0.98, 0.91, 0.78),
    mouth=(0.78, 0.34, 0.40),
    eye=(0.55, 0.85, 0.30),
)

RECIPE = dict(
    id="Mapusaurus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=4.5, body_len=2.35, neck_len=1.05, hip_x=-1.05,
                        back_z=2.2, body_rise=0.4, body_w=1.0, body_h=1.1, tail_base=0.7, tail_end=0.13,
                        tail_lift=0.5, neck_angle=62, neck_bend=-34, neck_w=0.68, neck_end=0.58),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.86,
    ),
    head=C(theropod_head, scale=1.02, snout=1.3, width=0.7, height=0.9, jaw_open=16, teeth=True,
           brow_horns=False, bumps=0),
    limbs=[
        C(arms, style="short", length=0.72, thick=0.82, claws=3),
        C(biped_legs, stride=(22, -12), foot="claw", toes=3, dew=True, thick=0.9, scale=1.06, shin=1.05),
    ],
    features=[
        C(head_crest, style="ridge", size=0.9, role="gd", edge_role="gdd"),
        C(horns, where="brow", length=0.36, base=0.12, segs=2, up=40, out=30, curve=-6, role="gd", tip_role="gdd"),
    ],
)


def build():
    return assemble(RECIPE)

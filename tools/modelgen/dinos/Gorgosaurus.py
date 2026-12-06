"""Gorgosaurus – schlanker, flinker Tyrannosauride: langbeinig, schmaler Kopf mit kleinem Hornkamm über dem Auge,
lange Rückenlinie, kleine Ärmchen. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.60, 0.72, 0.28),            # g  Limettengrün
    light=(0.78, 0.86, 0.46),
    dark=(0.30, 0.38, 0.12),
    darker=(0.15, 0.20, 0.06),
    belly=(0.98, 0.94, 0.76),
    mouth=(0.84, 0.40, 0.44),
    eye=(0.95, 0.50, 0.10),
)

RECIPE = dict(
    id="Gorgosaurus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=4.4, body_len=2.1, neck_len=0.85, hip_x=-1.0,
                        back_z=2.2, body_rise=0.3, body_w=0.9, body_h=0.98, tail_base=0.6, tail_end=0.12,
                        tail_lift=0.5, neck_angle=64, neck_bend=-34, neck_w=0.62, neck_end=0.56),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.85,
    ),
    head=C(theropod_head, scale=0.9, snout=0.95, width=0.82, height=0.95, jaw_open=20, teeth=True,
           brow_horns=False, bumps=3),
    limbs=[
        C(arms, style="short", length=0.55, thick=0.75, claws=2, claw_len=0.8),
        C(biped_legs, stride=(24, -14), foot="claw", toes=3, dew=True, thick=0.82, scale=1.08, shin=1.1, meta=1.1),
    ],
    features=[
        C(horns, where="brow", length=0.2, base=0.12, segs=2, up=48, out=12, curve=-6, role="gdd", tip_role="gdd"),
    ],
)


def build():
    return assemble(RECIPE)

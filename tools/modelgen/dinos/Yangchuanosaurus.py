"""Yangchuanosaurus – chinesischer Allosaurus-Verwandter: goldgelber "Tiger" mit schwarzen Streifen, hoher Schaedel
mit Brauenhoernern und Nasenrauhigkeit, kraeftiger Hals, langer kraeftiger Schwanz, dreikrallige Arme. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.90, 0.64, 0.16),
    light=(1.0, 0.82, 0.38),
    dark=(0.14, 0.11, 0.09),
    darker=(0.08, 0.06, 0.05),
    belly=(0.98, 0.93, 0.78),
    mouth=(0.84, 0.36, 0.38),
    eye=(0.45, 0.85, 0.30),
)

RECIPE = dict(
    id="Yangchuanosaurus", plan="Raptor", base_scale=1.1,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.9, body_len=2.1, neck_len=0.8, hip_x=-0.95,
                        back_z=1.9, body_rise=0.3, body_curve=1.5, body_w=1.0, body_h=1.05, tail_base=0.7,
                        tail_end=0.12, tail_lift=0.3, tail_bend=1.1, neck_angle=42, neck_bend=-8, neck_w=0.68,
                        neck_end=0.6),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.88, scale_shape="pyramid",
    ),
    head=C(theropod_head, scale=0.86, snout=0.95, height=1.1, width=0.95, jaw_open=18, brow_horns=True, bumps=3,
           tooth_len=1.1),
    limbs=[
        C(arms, style="short", length=0.9, thick=0.95, claws=3, claw_len=1.2),
        C(biped_legs, stride=(20, -12), scale=0.92, thick=0.95, meta=1.1, foot="claw", toes=3, dew=True),
    ],
    features=[
        C(horns, where="brow", length=0.35, base=0.16, segs=2, up=40, out=30, curve=-4, role="gd", tip_role="gdd"),
    ],
)


def build():
    return assemble(RECIPE)

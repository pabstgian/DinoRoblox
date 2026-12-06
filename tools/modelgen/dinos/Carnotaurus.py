"""Carnotaurus – "Fleischfressender Stier": kurzer, hoher Stierschaedel mit zwei seitlich abstehenden Hoernern ueber den
Augen, winzige Stummelarme, dicker kurzer Hals, langer muskuloeser Lauf-Koerper. Karminrot mit dunklen Streifen. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.70, 0.20, 0.18),
    light=(0.90, 0.40, 0.32),
    dark=(0.36, 0.08, 0.10),
    darker=(0.16, 0.05, 0.06),
    belly=(0.96, 0.84, 0.66),
    mouth=(0.86, 0.40, 0.42),
    eye=(1.0, 0.82, 0.12),
)

RECIPE = dict(
    id="Carnotaurus", plan="Raptor", base_scale=1.1,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.6, body_len=2.1, neck_len=0.7, hip_x=-0.9,
                        back_z=1.95, body_rise=0.25, body_curve=1.5, body_w=1.05, body_h=1.08, tail_base=0.7,
                        tail_end=0.12, tail_lift=0.25, tail_bend=1.1, neck_angle=38, neck_bend=-5, neck_w=0.8,
                        neck_end=0.72),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.88, scale_shape="box",
    ),
    head=C(theropod_head, scale=0.9, snout=0.62, height=1.3, width=1.0, jaw_open=18, brow_horns=False, bumps=0,
           tooth_len=1.0),
    limbs=[
        C(arms, style="short", length=0.42, thick=0.8, claws=2, claw_len=0.8),
        C(biped_legs, stride=(22, -12), scale=0.96, thick=0.92, meta=1.1, foot="claw", toes=3, dew=False),
    ],
    features=[
        C(horns, where="brow", length=1.0, base=0.26, segs=3, up=12, out=80, curve=-10, role="b", tip_role="w"),
        C(spots, kinds=("body", "tail", "neck"), n=10, size=0.17, role="gdd", seed=21, lod=LOD_CORE),
    ],
)


def build():
    return assemble(RECIPE)

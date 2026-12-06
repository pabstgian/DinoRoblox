"""Acrocanthosaurus – hoher Kamm (Dornfortsätze) von Nacken bis Schwanz, kräftig gebaut, 3-Finger-Arme,
Brauenhörnchen. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.78, 0.36, 0.22),            # g  Ziegelrot
    light=(0.92, 0.55, 0.36),
    dark=(0.50, 0.19, 0.13),
    darker=(0.23, 0.09, 0.07),
    belly=(0.96, 0.86, 0.66),
    mouth=(0.80, 0.34, 0.38),
    eye=(0.98, 0.82, 0.12),
)

RECIPE = dict(
    id="Acrocanthosaurus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=4.0, body_len=2.35, neck_len=0.95, hip_x=-1.05,
                        back_z=2.05, body_rise=0.3, body_w=1.15, body_h=1.2, tail_base=0.78, tail_end=0.14,
                        tail_lift=0.4, neck_angle=58, neck_bend=-30, neck_w=0.82, neck_end=0.7),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.85, scales_on=(),
    ),
    head=C(theropod_head, scale=1.0, snout=1.12, width=0.82, height=0.9, jaw_open=18, teeth=True,
           brow_horns=False, bumps=2),
    limbs=[
        C(arms, style="long", length=0.8, thick=1.0, claws=3, claw_len=1.1, upper_a=-60, lower_a=30, hand_a=-40),
        C(biped_legs, stride=(22, -12), foot="claw", toes=3, dew=True, thick=1.05, scale=1.0),
    ],
    features=[
        C(sail, kinds=("tail", "body", "neck"), u_from=0.3, u_to=1.0, height=0.95, n=11, profile="hump",
          role="gl", role2="gd", spine_role="gdd", edge_role="gdd"),
        C(horns, where="brow", length=0.24, base=0.1, segs=2, up=55, out=10, curve=-6, role="gd", tip_role="gdd"),
    ],
)


def build():
    return assemble(RECIPE)

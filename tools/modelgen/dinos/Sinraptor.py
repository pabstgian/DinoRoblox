"""Sinraptor – "chinesischer Raeuber": violetter, schlanker Jaeger mit langer niedriger Schnauze, Hoeckerreihe auf
der Nase, kantigen Brauen, langen kraeftigen Armen und flachem Ruecken. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.52, 0.36, 0.64),
    light=(0.74, 0.60, 0.86),
    dark=(0.30, 0.18, 0.42),
    darker=(0.16, 0.09, 0.24),
    belly=(0.96, 0.90, 0.92),
    mouth=(0.88, 0.40, 0.46),
    eye=(0.98, 0.72, 0.14),
)

RECIPE = dict(
    id="Sinraptor", plan="Raptor", base_scale=1.05,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.8, body_len=2.1, neck_len=0.85, hip_x=-0.95,
                        back_z=1.85, body_rise=0.15, body_curve=1.3, body_w=0.88, body_h=0.88, tail_base=0.58,
                        tail_end=0.1, tail_lift=0.25, tail_bend=1.0, neck_angle=40, neck_bend=-10, neck_w=0.56,
                        neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.88, scale_shape="pyramid",
    ),
    head=C(theropod_head, scale=0.85, snout=1.35, height=0.85, width=0.85, jaw_open=16, brow_horns=False, bumps=6,
           tooth_len=1.0),
    limbs=[
        C(arms, style="long", length=1.0, thick=1.0, claws=3, claw_len=1.2, upper_a=-45, lower_a=-35, hand_a=-30),
        C(biped_legs, stride=(20, -12), scale=0.92, thick=0.85, meta=1.2, foot="claw", toes=3, dew=False),
    ],
    features=[
        C(horns, where="brow", length=0.22, base=0.14, segs=2, up=25, out=35, curve=0, role="gd", tip_role="gdd"),
        C(back_plates, n=7, kinds=("tail", "body", "neck"), u_from=0.08, u_to=0.95, height=0.3, alternate=False,
          shape="spike", role="gd", tip_role="gdd", peak=0.7, min_h=0.5),
    ],
)


def build():
    return assemble(RECIPE)

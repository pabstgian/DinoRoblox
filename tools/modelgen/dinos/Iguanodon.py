"""Iguanodon – kräftiger Zweibeiner (oft auf allen Vieren) mit langen Armen und spitzen Daumenstacheln. Plan Ornithopod."""
from lib import *

PAL = palette(
    (0.50, 0.60, 0.74),
    light=(0.68, 0.77, 0.88),
    dark=(0.30, 0.38, 0.55),
    darker=(0.15, 0.20, 0.34),
    belly=(0.92, 0.88, 0.76),
    mouth=(0.80, 0.42, 0.45),
    teeth=(0.96, 0.93, 0.82),
    eye=(0.96, 0.66, 0.16),
)


def thumb_spikes(d):
    """Der berühmte Daumenstachel an jeder Hand, dazu ein Knochensockel."""
    for side, s in SIDES:
        h = d.anchors[f"hand_{side}"]
        j = f"ArmLower{side}"
        d.box(f"thumbbase{side}", (0.14, 0.12, 0.14), vadd(h, (0.02, s * 0.1, 0.0)), "gdd", j)
        d.spike(f"thumb{side}", 0.15, 0.62, vadd(h, (0.04, s * 0.14, 0.04)), (0.35, s * 0.75, 0.55), "w", j)


RECIPE = dict(
    id="Iguanodon", plan="Ornithopod", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.5, body_len=2.4, neck_len=1.0, hip_x=-0.85,
                        back_z=2.55, body_rise=0.3, body_curve=1.3, body_arch=0.1, body_w=1.25, body_h=1.3,
                        tail_base=0.85, tail_end=0.15, tail_lift=0.1, tail_bend=1.0, tail_flat=1.1,
                        neck_angle=46, neck_bend=-30, neck_w=0.66, neck_end=0.52),
        tail_joints=3, belly_from=3, hip_u=0.28, shoulder_u=0.88,
    ),
    head=C(beak_head, duck=False, scale=0.74, snout=1.1, height=1.05, tilt=-14, jaw_open=7, hook=False),
    limbs=[
        C(arms, style="long", length=1.15, thick=1.15, claws=3, upper_a=-62, lower_a=-12, hand_a=-30),
        C(biped_legs, stride=(20, -12), scale=1.05, thick=1.2, shin=1.0, meta=0.85, knee=-38, ankle=48,
          foot="hoof", toes=3, claws=True, dew=False),
    ],
    features=[
        C(back_plates, n=7, kinds=("body", "neck"), u_from=0.2, u_to=0.95, height=0.28, parts=3, role="gd",
          shape="spike"),
    ],
    extras=[thumb_spikes],
)


def build():
    return assemble(RECIPE)

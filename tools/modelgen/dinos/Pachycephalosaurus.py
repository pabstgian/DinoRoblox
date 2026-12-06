"""Pachycephalosaurus – Dickkopf-Zweibeiner mit hoher heller Knochenkuppel und Knubbelkranz. Plan Ornithopod."""
from lib import *

PAL = palette(
    (0.60, 0.44, 0.34),
    light=(0.93, 0.84, 0.66),
    dark=(0.40, 0.26, 0.20),
    darker=(0.24, 0.15, 0.12),
    belly=(0.96, 0.89, 0.74),
    mouth=(0.82, 0.40, 0.42),
    eye=(0.90, 0.30, 0.15),
)


def dome_knobs(d):
    """Knubbelkranz um den Rand der Kuppel (hinten, an den Seiten, vorne)."""
    hk = d.head
    ring = [(-0.17, y) for y in (-0.3, -0.15, 0.0, 0.15, 0.3)]
    ring += [(x, y) for x in (0.0, 0.3, 0.6) for y in (-0.43, 0.43)]
    ring += [(0.78, -0.2), (0.78, 0.2)]
    for k, (x, y) in enumerate(ring):
        hk.box(f"dknob{k}", (0.11, 0.11, 0.1), (x, y, 0.6), "gdd", stretch=False, uniform=True,
               rot_=yaw(45))


RECIPE = dict(
    id="Pachycephalosaurus", plan="Ornithopod", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.1, body_len=1.9, neck_len=0.8, hip_x=-0.6,
                        back_z=2.25, body_rise=0.3, body_curve=1.2, body_w=1.15, body_h=1.15, tail_base=0.7,
                        tail_end=0.12, tail_lift=0.15, tail_bend=0.7, neck_angle=50, neck_bend=-25, neck_w=0.58,
                        neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.3, shoulder_u=0.9,
    ),
    head=C(dome_head, scale=0.95, dome=1.5, spikes=False, tilt=-14, dome_role="gl", knob_role="gdd"),
    limbs=[
        C(arms, style="long", length=0.75, thick=0.85, claws=3, upper_a=-60, lower_a=-20),
        C(biped_legs, stride=(18, -12), scale=0.9, thick=1.0, foot="claw", toes=3, claws=True, dew=False),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=8, size=0.2, role="gd", seed=4),
    ],
    extras=[dome_knobs],
)


def build():
    return assemble(RECIPE)

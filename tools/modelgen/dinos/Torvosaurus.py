"""Torvosaurus – massiger Jura-Gigant: langer, schwerer Schädel mit Nasenhöckern, breiter Rumpf, kurzer dicker
Hals, kräftige Arme mit 3 grossen Krallen. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.40, 0.48, 0.30),            # g  Moosgrün
    light=(0.56, 0.62, 0.42),
    dark=(0.22, 0.29, 0.18),
    darker=(0.09, 0.13, 0.09),
    belly=(0.82, 0.76, 0.56),
    mouth=(0.76, 0.33, 0.34),
    eye=(0.98, 0.45, 0.10),
)


def head_ridges(d):
    """Schwere Brauenwülste, Wangenwulst und Nasenkante: der lange, wuchtige Torvosaurus-Schädel."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"bridge{side}", (0.62, 0.22, 0.12), (0.62, 0.36 * s, 0.70), "gdd", stretch=False)
        hk.box(f"cridge{side}", (0.9, 0.05, 0.07), (0.35, 0.47 * s, 0.30), "gl", stretch=False, lod=LOD_DETAIL)
    hk.box("nridge", (0.9, 0.14, 0.07), (1.25, 0, 0.50), "gdd", lod=LOD_DETAIL)


RECIPE = dict(
    id="Torvosaurus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=1, tail_len=3.9, body_len=2.4, neck_len=0.6, hip_x=-1.0,
                        back_z=2.0, body_rise=0.3, body_w=1.4, body_h=1.28, tail_base=0.92, tail_end=0.16,
                        tail_lift=0.3, neck_angle=36, neck_w=1.02, neck_end=0.86),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.85,
    ),
    head=C(theropod_head, scale=1.2, snout=1.3, width=0.95, height=0.95, jaw_open=16, teeth=True,
           brow_horns=False, bumps=4),
    limbs=[
        C(arms, style="long", length=0.82, thick=1.35, claws=3, claw_len=1.4, upper_a=-60, lower_a=30, hand_a=-40),
        C(biped_legs, stride=(22, -12), foot="claw", toes=3, dew=True, thick=1.18, scale=1.0),
    ],
    features=[],
    extras=[head_ridges],
)


def build():
    return assemble(RECIPE)

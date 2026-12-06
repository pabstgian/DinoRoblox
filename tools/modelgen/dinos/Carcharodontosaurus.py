"""Carcharodontosaurus – "Hai-Zahn-Echse": grosser rauer Schädel mit Wulstkämmen über den Augen, riesige
Messerzähne, breiter Rumpf, kleine Arme. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.76, 0.30, 0.38),            # g  Weinrot
    light=(0.90, 0.52, 0.54),
    dark=(0.42, 0.14, 0.20),
    darker=(0.19, 0.06, 0.09),
    belly=(0.95, 0.86, 0.72),
    mouth=(0.82, 0.40, 0.46),
    eye=(0.98, 0.84, 0.20),
)


def rugose_skull(d):
    """Breite Wulstkämme über den Augen + Schnauzenrunzeln."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"wulst{side}", (0.72, 0.2, 0.2), (0.56, 0.31 * s, 0.76), "gdd", stretch=False)
        hk.box(f"wulstt{side}", (0.5, 0.14, 0.08), (0.5, 0.31 * s, 0.9), "gd", stretch=False, lod=LOD_DETAIL)
    for k in range(4):
        hk.box(f"runz{k}", (0.1, 0.34 - 0.04 * k, 0.07), (0.95 + 0.22 * k, 0, 0.5), "gd", lod=LOD_DETAIL)


RECIPE = dict(
    id="Carcharodontosaurus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=1, tail_len=4.0, body_len=2.4, neck_len=0.62, hip_x=-1.05,
                        back_z=2.05, body_rise=0.32, body_w=1.3, body_h=1.25, tail_base=0.85, tail_end=0.15,
                        tail_lift=0.4, neck_angle=40, neck_w=0.9, neck_end=0.8),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.85,
    ),
    head=C(theropod_head, scale=1.12, snout=1.15, width=0.92, height=1.0, jaw_open=24, teeth=True,
           brow_horns=None, bumps=0, tooth_len=1.3),
    limbs=[
        C(arms, style="short", length=0.72, thick=0.9, claws=3),
        C(biped_legs, stride=(22, -12), foot="claw", toes=3, dew=True, thick=1.1, scale=1.0),
    ],
    features=[],
    extras=[rugose_skull],
)


def build():
    return assemble(RECIPE)

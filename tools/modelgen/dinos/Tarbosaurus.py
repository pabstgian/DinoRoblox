"""Tarbosaurus – wuchtiger Tyrannosauride aus der Mongolei: tiefer, kantiger Schädel, Winzig-Ärmchen,
gedrungener kräftiger Rumpf, kurzer dicker Schwanz. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.62, 0.55, 0.40),            # g  Khaki
    light=(0.78, 0.72, 0.56),
    dark=(0.36, 0.28, 0.18),
    darker=(0.21, 0.16, 0.10),
    belly=(0.93, 0.89, 0.76),
    mouth=(0.78, 0.36, 0.38),
    eye=(0.90, 0.55, 0.12),
)


def cheek_knobs(d):
    """Kantiger, rauer Schädel: Wangenhöcker und Kinnleiste."""
    hk = d.head
    for side, s in SIDES:
        for k in range(3):
            hk.box(f"cknob{side}{k}", (0.1, 0.07, 0.1), (0.3 + 0.28 * k, 0.5 * s, 0.38), "gdd", stretch=False,
                   lod=LOD_DETAIL)


RECIPE = dict(
    id="Tarbosaurus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=1, tail_len=3.8, body_len=2.35, neck_len=0.6, hip_x=-0.95,
                        back_z=2.0, body_rise=0.35, body_w=1.35, body_h=1.25, tail_base=0.88, tail_end=0.15,
                        tail_lift=0.35, neck_angle=40, neck_w=0.95, neck_end=0.84),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.85,
    ),
    head=C(theropod_head, scale=1.08, snout=1.05, width=0.98, height=0.98, jaw_open=18, teeth=True,
           brow_horns=True, bumps=3),
    limbs=[
        C(arms, style="short", length=0.5, thick=0.8, claws=2, claw_len=0.8),
        C(biped_legs, stride=(22, -12), foot="claw", toes=3, dew=True, thick=1.15, scale=0.98),
    ],
    features=[],
    extras=[cheek_knobs],
)


def build():
    return assemble(RECIPE)

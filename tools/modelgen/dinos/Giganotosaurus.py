"""Giganotosaurus – riesiger Jäger mit langem, schmalem Kopf, rauen Brauenwülsten und winzigen 3-Finger-Armen,
hoch aufragender Rumpf, langer kräftiger Schwanz. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.50, 0.60, 0.78),            # g  Stahlblau
    light=(0.68, 0.78, 0.92),
    dark=(0.27, 0.34, 0.50),
    darker=(0.12, 0.15, 0.24),
    belly=(0.90, 0.88, 0.80),
    mouth=(0.80, 0.38, 0.44),
    eye=(0.98, 0.82, 0.20),
)


def rough_brow(d):
    """Raue Kanten: gezackte Brauenleiste, Tränenbein-Höcker und Nasenhöcker."""
    hk = d.head
    for side, s in SIDES:
        for k in range(3):
            hk.pyramid(f"browz{side}{k}", (0.12, 0.12, 0.16 - 0.03 * k), (0.78 - 0.14 * k, 0.33 * s, 0.82),
                       "gdd", stretch=False, lod=LOD_DETAIL)


RECIPE = dict(
    id="Giganotosaurus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=4.6, body_len=2.4, neck_len=0.95, hip_x=-1.1,
                        back_z=2.15, body_rise=0.4, body_w=1.1, body_h=1.2, tail_base=0.8, tail_end=0.14,
                        tail_lift=0.5, neck_angle=60, neck_bend=-32, neck_w=0.76, neck_end=0.66),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.86,
    ),
    head=C(theropod_head, scale=1.08, snout=1.28, width=0.74, height=0.9, jaw_open=18, teeth=True,
           brow_horns=True, bumps=2),
    limbs=[
        C(arms, style="short", length=0.8, thick=0.9, claws=3, claw_len=1.0),
        C(biped_legs, stride=(22, -12), foot="claw", toes=3, dew=True, thick=1.0, scale=1.05),
    ],
    features=[],
    extras=[rough_brow],
)


def build():
    return assemble(RECIPE)

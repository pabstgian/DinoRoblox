"""Baryonyx – schmale Krokodilschnauze mit Höckerkamm, kräftige Arme mit riesiger Daumenkralle, gedrungen.
Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.56, 0.62, 0.30),            # g  Olivgrün
    light=(0.74, 0.78, 0.44),
    dark=(0.34, 0.27, 0.14),       # gd braune Streifen
    darker=(0.14, 0.12, 0.07),
    belly=(0.92, 0.88, 0.66),
    mouth=(0.78, 0.38, 0.40),
    eye=(0.98, 0.60, 0.10),
)


def thumb_claws(d):
    """Die berühmte riesige Daumenkralle."""
    for side, s in SIDES:
        d.spike(f"thumb{side}", 0.14, 0.62, d.anchors[f"hand_{side}"], (0.35, s * 0.15, -0.95), "w", f"ArmLower{side}")


def snout_bumps(d):
    hk = d.head
    for k, h in enumerate((0.1, 0.16, 0.22, 0.16, 0.1)):
        hk.box(f"sbump{k}", (0.15, 0.1, h), (0.62 + 0.17 * k, 0, 0.46 + h / 2 - 0.02), "gdd", stretch=False)


RECIPE = dict(
    id="Baryonyx",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=3.8, body_len=2.2, neck_len=0.8, hip_x=-0.95,
                        back_z=1.85, body_rise=0.2, body_w=1.0, body_h=1.05, tail_base=0.7, tail_end=0.14,
                        tail_lift=0.25, neck_angle=34, neck_w=0.68, neck_end=0.58),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.86,
    ),
    head=C(theropod_head, scale=0.86, snout=1.5, width=0.6, height=0.82, jaw_open=14, teeth=True,
           brow_horns=False, bumps=0, nose_ridge=False),
    limbs=[
        C(arms, style="long", length=1.0, thick=1.3, claws=2, claw_len=1.2, upper_a=-58, lower_a=28, hand_a=-45),
        C(biped_legs, stride=(22, -12), foot="claw", toes=3, dew=True, thick=0.95, scale=0.9),
    ],
    features=[],
    extras=[thumb_claws, snout_bumps],
)


def build():
    return assemble(RECIPE)

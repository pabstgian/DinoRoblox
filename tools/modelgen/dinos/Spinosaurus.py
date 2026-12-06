"""Spinosaurus – langes Krokodil-Maul, riesiges Rückensegel, niedriger langer Rumpf, hoher Ruderschwanz,
kräftige Arme mit grossen Krallen. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.24, 0.58, 0.62),            # g  Türkis
    light=(0.93, 0.62, 0.25),      # gl Segel/Muskelflächen: warmes Orange
    dark=(0.78, 0.28, 0.16),       # gd Streifen/Segel: Rot-Orange
    darker=(0.10, 0.21, 0.27),
    belly=(0.95, 0.90, 0.72),
    mouth=(0.80, 0.38, 0.42),
    eye=(0.98, 0.78, 0.12),
)


def snout_crest(d):
    """Niedriger Nasenkamm + Nasenlöcher weit hinten, wie beim echten Spinosaurus."""
    hk = d.head
    for k, (x, h) in enumerate(((0.72, 0.16), (0.9, 0.24), (1.08, 0.18))):
        hk.box(f"screst{k}", (0.14, 0.06, h), (x, 0, 0.34 + h / 2 - 0.02), "gd", stretch=False)


RECIPE = dict(
    id="Spinosaurus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=4.2, body_len=2.7, neck_len=0.7, hip_x=-1.2,
                        back_z=1.8, body_rise=0.12, body_w=1.1, body_h=1.15, tail_base=0.75, tail_end=0.2,
                        tail_lift=0.1, tail_flat=1.55, neck_angle=30, neck_w=0.74, neck_end=0.62),
        tail_joints=3, belly_from=2, hip_u=0.22, shoulder_u=0.85, scales_on=(),
    ),
    head=C(marine_head, scale=0.98, snout=1.3, width=0.72, height=0.88, jaw_open=14, tilt=-2, eyes_top=False,
           teeth=True, tooth_len=0.9, bumps=0),
    limbs=[
        C(arms, style="long", length=1.0, thick=1.15, claws=3, claw_len=1.8, upper_a=-55, lower_a=25, hand_a=-45),
        C(biped_legs, stride=(20, -10), foot="claw", toes=3, dew=True, thick=1.0, scale=0.82),
    ],
    features=[
        C(sail, kinds=("tail", "body"), u_from=0.42, u_to=1.0, height=2.5, n=9, profile="arc", role="gd",
          role2="gl", spine_role="gdd", edge_role="gdd"),
    ],
    extras=[snout_crest],
)


def build():
    return assemble(RECIPE)

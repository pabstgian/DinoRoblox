"""Ouranosaurus – afrikanischer Iguanodontide mit hohem Rückensegel, breitem Schnabel und Nasenbuckel. Plan Ornithopod."""
from lib import *

PAL = palette(
    (0.74, 0.56, 0.36),
    light=(0.90, 0.74, 0.52),
    dark=(0.80, 0.30, 0.20),
    darker=(0.40, 0.14, 0.10),
    belly=(0.97, 0.90, 0.72),
    mouth=(0.84, 0.40, 0.40),
    eye=(0.95, 0.85, 0.20),
)


def nose_hump(d):
    """Knochenbuckel auf der Nase und kleine Daumenstacheln."""
    hk = d.head
    hk.box("humpa", (0.5, 0.36, 0.14), (1.0, 0, 0.5), "gl", stretch=False)
    hk.box("humpb", (0.3, 0.26, 0.1), (0.95, 0, 0.6), "gd", stretch=False)
    for side, s in SIDES:
        h = d.anchors[f"hand_{side}"]
        d.spike(f"thumb{side}", 0.11, 0.4, vadd(h, (0.04, s * 0.12, 0.04)), (0.4, s * 0.7, 0.5), "w",
                f"ArmLower{side}")


RECIPE = dict(
    id="Ouranosaurus", plan="Ornithopod", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.4, body_len=2.3, neck_len=0.95, hip_x=-0.85,
                        back_z=2.4, body_rise=0.1, body_curve=1.0, body_arch=0.05, body_w=1.15, body_h=1.2,
                        tail_base=0.8, tail_end=0.14, tail_lift=-0.1, tail_bend=1.0, tail_flat=1.1,
                        neck_angle=36, neck_bend=-22, neck_w=0.62, neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.27, shoulder_u=0.88, scales_on=(), stripes_on=("tail", "body"),
    ),
    head=C(beak_head, duck=True, scale=0.74, snout=1.25, width=1.05, tilt=-10, jaw_open=7),
    limbs=[
        C(arms, style="long", length=1.0, thick=1.0, claws=3, upper_a=-60, lower_a=-12, hand_a=-30),
        C(biped_legs, stride=(18, -12), scale=1.0, thick=1.1, meta=0.85, knee=-36, ankle=46,
          foot="hoof", toes=3, claws=True, dew=False),
    ],
    features=[
        C(sail, kinds=("tail", "body"), u_from=0.42, u_to=0.98, height=1.25, n=11, profile="hump",
          role="gd", role2="gl", spine_role="gdd", edge_role="gdd", stripes=True),
    ],
    extras=[nose_hump],
)


def build():
    return assemble(RECIPE)

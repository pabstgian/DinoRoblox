"""Oviraptor – kompakter Federläufer: hoher Kopfkamm (Kasuar-Helm), kurzer kräftiger Papageienschnabel ohne
Zähne, Federarme, Federfächer am kurzen Schwanz. Türkis mit orangeroten Kamm- und Federtönen. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.24, 0.58, 0.60),            # g  Türkis
    light=(0.45, 0.78, 0.74),
    dark=(0.90, 0.38, 0.18),       # gd Orangerot: Kamm, Federspitzen, Streifen
    darker=(0.14, 0.26, 0.30),
    belly=(0.96, 0.93, 0.82),
    belly_dark=(0.96, 0.78, 0.25),  # bd Schnabel: gelb
    mouth=(0.84, 0.40, 0.44),
    eye=(0.98, 0.66, 0.12),
)

RECIPE = dict(
    id="Oviraptor", plan="Raptor", base_scale=0.9,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=2.3, body_len=1.9, neck_len=1.0, hip_x=-0.7,
                        back_z=2.2, body_rise=0.18, body_curve=1.0, body_w=1.1, body_h=1.05, tail_base=0.55,
                        tail_end=0.1, tail_lift=0.25, tail_bend=1.0, neck_angle=58, neck_bend=-34, neck_w=0.46,
                        neck_end=0.4),
        tail_joints=3, belly_from=2, hip_u=0.3, shoulder_u=0.85,
        stripes_on=("tail", "body"), scales_on=(),
    ),
    head=C(beak_head, scale=0.72, snout=0.8, width=0.95, height=1.05, tilt=-6, jaw_open=8, teeth=False,
           hook=True, beak_role="bd"),
    limbs=[
        C(arms, style="long", length=1.15, thick=0.85, claws=3, claw_len=1.4, upper_a=-40, lower_a=-50, hand_a=-30,
          feathers=3),
        C(biped_legs, stride=(18, -12), scale=0.85, thick=0.85, meta=1.3, foot="claw", toes=3, dew=False),
    ],
    features=[
        C(head_crest, style="helmet", size=1.7, role="gd", edge_role="gdd", light_role="gl"),
        C(feathers, region="tail", u_from=0.0, u_to=0.5, n=3, length=0.65, width=0.2, spread=28, lift=12,
          role="gd", role2="gl"),
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=2, length=0.25, width=0.12, sides=False, top=True),
        C(feathers, region="body", u_from=0.2, u_to=0.9, n=2, length=0.4, width=0.18, spread=55, lift=-12,
          role="gl", role2="gd"),
    ],
)


def build():
    return assemble(RECIPE)

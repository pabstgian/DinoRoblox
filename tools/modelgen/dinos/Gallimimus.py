"""Gallimimus – straussenartiger Läufer: sehr langer S-Hals, kleiner Kopf mit zahnlosem Flachschnabel, schlanker
Rumpf, extrem lange Beine, steifer waagrechter Schwanz. Bauplan Raptor (Zweibeiner mit Armen)."""
from lib import *

PAL = palette(
    (0.78, 0.62, 0.52),            # g  rosiges Taupe
    light=(0.84, 0.70, 0.62),
    dark=(0.40, 0.26, 0.22),       # gd dunkelbraune Streifen
    darker=(0.24, 0.15, 0.13),
    belly=(0.97, 0.94, 0.88),
    belly_dark=(0.93, 0.62, 0.20),  # bd Schnabel: kräftig orange
    mouth=(0.88, 0.45, 0.48),
    eye=(0.98, 0.84, 0.15),
)

RECIPE = dict(
    id="Gallimimus", plan="Raptor", base_scale=0.9,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=2, n_neck=3, tail_len=3.3, body_len=1.7, neck_len=2.3, hip_x=-0.8,
                        back_z=2.7, body_rise=0.12, body_curve=1.0, body_w=0.95, body_h=1.0, tail_base=0.46,
                        tail_end=0.1, tail_lift=0.05, tail_bend=1.0, neck_angle=62, neck_bend=-24,
                        neck_w=0.36, neck_end=0.26),
        tail_joints=3, belly_from=2, hip_u=0.3, shoulder_u=0.85,
        stripes_on=("tail", "body", "neck"), scales_on=(),
    ),
    head=C(beak_head, scale=0.5, snout=1.35, width=0.85, height=0.85, tilt=-8, jaw_open=7, teeth=False,
           beak_role="bd"),
    limbs=[
        C(arms, style="long", length=1.0, thick=0.8, claws=3, claw_len=0.9, upper_a=-45, lower_a=-35, hand_a=-30,
          feathers=2),
        C(biped_legs, stride=(26, -16), scale=1.05, thick=0.7, thigh=1.05, shin=1.25, meta=1.9, foot="claw",
          toes=3, dew=False, claws=True),
    ],
    features=[
        C(feathers, region="tail", u_from=0.0, u_to=0.3, n=2, length=0.45, width=0.16, spread=18, lift=4),
        C(feathers, region="neck", u_from=0.0, u_to=0.8, n=2, length=0.2, width=0.1, sides=False, top=True),
        C(feathers, region="body", u_from=0.2, u_to=0.9, n=2, length=0.35, width=0.16, spread=55, lift=-12,
          role="gl", role2="gd"),
        C(feather_crest, n=2, length=0.35, width=0.1),
    ],
)


def build():
    return assemble(RECIPE)

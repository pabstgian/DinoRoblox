"""Guanlong – "Kronen-Drache": kleiner gefiederter Tyrannosaurier-Vorfahre. Korallenroter Koerper, langer duenner Kopf
mit hohem, hauchduennem Kamm wie eine Krone, lange dreifingrige Arme mit Federn, Federkragen am Hals. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.92, 0.48, 0.44),
    light=(1.0, 0.72, 0.62),
    dark=(0.80, 0.14, 0.24),
    darker=(0.30, 0.09, 0.14),
    belly=(1.0, 0.94, 0.84),
    mouth=(0.84, 0.36, 0.42),
    eye=(0.98, 0.90, 0.20),
)


def crown_crest(d):
    """Hohe, duenne Krone: waechst von der Nase bis hinter den Schaedel, in der Mitte am hoechsten, mit Zacken."""
    hk = d.head
    cols = ((0.30, 0.34), (0.50, 0.56), (0.70, 0.76), (0.90, 0.88), (1.10, 0.84), (1.30, 0.64), (1.50, 0.40))
    for k, (x, h) in enumerate(cols):
        hk.box(f"gcr{k}", (0.19, 0.07, h), (x, 0, 0.44 + h / 2), "gd", stretch=False)
        hk.box(f"gcrt{k}", (0.12, 0.085, 0.1), (x - 0.03, 0, 0.44 + h + 0.04), "gl", stretch=False)
    hk.box("gcrbase", (1.4, 0.12, 0.06), (0.9, 0, 0.44), "gdd", stretch=False, lod=LOD_DETAIL)


RECIPE = dict(
    id="Guanlong", plan="Raptor", base_scale=0.8,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.4, body_len=1.7, neck_len=0.8, hip_x=-0.7,
                        back_z=1.9, body_rise=0.25, body_curve=1.2, body_w=0.72, body_h=0.78, tail_base=0.5,
                        tail_end=0.1, tail_lift=0.2, tail_bend=0.8, neck_angle=50, neck_bend=-22, neck_w=0.44,
                        neck_end=0.38),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.9, scale_shape="pyramid",
    ),
    head=C(theropod_head, scale=0.68, snout=1.35, height=0.8, width=0.7, jaw_open=14, brow_horns=False, bumps=0,
           tooth_len=0.85),
    limbs=[
        C(arms, style="long", length=1.15, thick=0.75, claws=3, claw_len=1.0, upper_a=-35, lower_a=-50, hand_a=-30),
        C(biped_legs, stride=(18, -10), scale=0.8, thick=0.7, meta=1.3, foot="claw", toes=3, dew=False),
    ],
    features=[
        C(feathers, region="arms", n=3, length=0.5, width=0.18, role="gl", role2="gd"),
        C(feathers, region="tail", u_from=0.0, u_to=0.45, n=3, length=0.45, width=0.15, spread=28),
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=2, length=0.3, width=0.12, sides=False, top=True),
    ],
    extras=[crown_crest],
)


def build():
    return assemble(RECIPE)

"""Monolophosaurus – "Ein-Kamm-Echse": tuerkis-goldener Jaeger mit einem einzelnen hohen Laengskamm, der von der Nase
bis hinter die Augen reicht. Kraeftiger mittelgrosser Koerper, kurze Arme. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.16, 0.58, 0.60),
    light=(0.36, 0.78, 0.76),
    dark=(0.96, 0.78, 0.18),          # gd: Kamm + Streifen goldgelb
    darker=(0.07, 0.26, 0.30),
    belly=(0.98, 0.94, 0.78),
    mouth=(0.86, 0.40, 0.44),
    eye=(1.0, 0.45, 0.10),
)


def center_crest(d):
    """Einzelner Laengskamm: steigt von der Nase an, Hoehepunkt ueber dem Auge, faellt hinten ab."""
    hk = d.head
    cols = ((0.52, 0.42), (0.70, 0.70), (0.88, 0.88), (1.06, 0.94), (1.24, 0.82), (1.42, 0.62), (1.60, 0.40),
            (1.76, 0.20))
    for k, (x, h) in enumerate(cols):
        hk.box(f"mcr{k}", (0.19, 0.13, h), (x, 0, 0.42 + h / 2), "gd", stretch=False)
    for k, (x, h) in enumerate(cols):
        hk.box(f"mcrl{k}", (0.19, 0.145, 0.07), (x, 0, 0.42 + h * 0.5), "gl", stretch=False, lod=LOD_DETAIL)


RECIPE = dict(
    id="Monolophosaurus", plan="Raptor", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.6, body_len=2.0, neck_len=0.85, hip_x=-0.9,
                        back_z=1.85, body_rise=0.3, body_curve=1.5, body_w=0.95, body_h=0.98, tail_base=0.62,
                        tail_end=0.11, tail_lift=0.3, tail_bend=1.1, neck_angle=46, neck_bend=-10, neck_w=0.6,
                        neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.88, scale_shape="pyramid",
    ),
    head=C(theropod_head, scale=0.78, snout=1.2, height=0.9, width=0.85, jaw_open=18, brow_horns=False, bumps=0),
    limbs=[
        C(arms, style="short", length=0.8, thick=0.9, claws=3, claw_len=1.0),
        C(biped_legs, stride=(20, -12), scale=0.9, thick=0.9, meta=1.15, foot="claw", toes=3, dew=False),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=5, size=0.15, role="gd", seed=4, lod=LOD_DETAIL),
    ],
    extras=[center_crest],
)


def build():
    return assemble(RECIPE)

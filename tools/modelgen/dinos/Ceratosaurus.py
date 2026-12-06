"""Ceratosaurus – "Horn-Echse": tiefer Kopf mit grossem Nasenhorn und Brauenkaemmen, Reihe von Knochenplatten
entlang des Rueckens, hoher Ruderschwanz, kurze Arme. Olivgrau mit roten Streifen. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.48, 0.52, 0.34),
    light=(0.66, 0.70, 0.48),
    dark=(0.76, 0.20, 0.16),          # gd: rote Streifen
    darker=(0.20, 0.22, 0.14),
    belly=(0.94, 0.90, 0.74),
    mouth=(0.84, 0.38, 0.40),
    eye=(1.0, 0.78, 0.10),
    teeth=(1.0, 0.98, 0.9),
)

RECIPE = dict(
    id="Ceratosaurus", plan="Raptor", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.5, body_len=2.0, neck_len=0.8, hip_x=-0.9,
                        back_z=1.9, body_rise=0.3, body_curve=1.5, body_w=0.95, body_h=1.0, tail_base=0.64,
                        tail_end=0.12, tail_lift=0.25, tail_bend=1.1, tail_flat=1.35, neck_angle=44, neck_bend=-8,
                        neck_w=0.64, neck_end=0.58),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.88, scale_shape="pyramid",
    ),
    head=C(theropod_head, scale=0.82, snout=0.98, height=1.2, width=0.9, jaw_open=20, brow_horns=True, bumps=0,
           tooth_len=1.3),
    limbs=[
        C(arms, style="short", length=0.7, thick=0.9, claws=3, claw_len=0.9),
        C(biped_legs, stride=(20, -12), scale=0.9, thick=0.88, meta=1.1, foot="claw", toes=3, dew=False),
    ],
    features=[
        C(horns, where="nose", length=0.95, base=0.22, segs=3, up=58, out=0, curve=-6, role="b", tip_role="w"),
        C(horns, where="brow", length=0.3, base=0.15, segs=2, up=55, out=25, curve=-4, role="b", tip_role="w"),
        C(back_plates, n=12, kinds=("tail", "body"), u_from=0.15, u_to=0.95, height=0.42, alternate=False,
          shape="spike", role="b", tip_role="gd", peak=0.75, min_h=0.5),
    ],
)


def build():
    return assemble(RECIPE)

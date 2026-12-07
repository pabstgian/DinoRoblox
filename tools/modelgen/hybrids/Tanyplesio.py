"""Tanyplesio = Tanystropheus + Plesiosaurus. Breiter, flacher Plesiosaurus-Rumpf mit vier grossen Flügelpaddeln und
Paddel-Schwanzflosse, aber dem extrem langen, dünnen, hell gebänderten Hals und dem kleinen Nadelzahn-Kopf des
Tanystropheus (statt Plesiosaurus' Kurzhals). Meergrün mit orangen Streifen. Plan MarineReptile (Körperbau Plesiosaurus)."""
from lib import *

A = load_recipe("Tanystropheus")
B = load_recipe("Plesiosaurus")

PAL = palette(
    (0.38, 0.64, 0.46),                 # g  Meergrün (Tanystropheus) / Oliv (Plesiosaurus)
    light=(0.70, 0.90, 0.72),           # gl helle Halsbänder
    belly=(0.95, 0.92, 0.72),
    mouth=(0.90, 0.46, 0.44),
    eye=(0.98, 0.84, 0.18),
    stripe=(0.80, 0.46, 0.14),          # gd/gdd orange Streifen/Platten (Plesiosaurus)
)

RECIPE = hybrid(
    A, B, id="Tanyplesio", plan="MarineReptile",
    head="a", spine="b", limbs="b",
    features=["b:*"],
    extras=[e for e in A["extras"]] + [e for e in B["extras"]],
    palette=PAL,
    base_scale=0.85,
    spine_kw=dict(path=spine_path(n_tail=4, n_body=3, n_neck=6, tail_len=3.0, body_len=2.9, neck_len=4.3, hip_x=-1.5,
                                  back_z=1.3, body_rise=0.0, body_curve=1.0, body_arch=0.15, body_w=2.3, body_h=1.3,
                                  tail_base=0.7, tail_end=0.12, tail_lift=-0.1, tail_bend=1.2, tail_flat=0.8,
                                  neck_angle=26, neck_bend=-4, neck_w=0.4, neck_end=0.2),
                  tail_joints=3, scales_on=(), stripes_on=("tail", "body"), belly_on=("tail", "body")),
    head_kw=dict(scale=0.5),
)


def build():
    return assemble(RECIPE)

"""Plateobrachio = Plateosaurus + Brachiosaurus. Zweibeiniger Plateosaurus-Körper (lange Beine, langer waagrechter
Schwanz, Arme mit Daumenkrallen) mit steil aufgerichtetem Giraffenhals, hohem Nasenbogen-Helm und Nackenkamm des
Brachiosaurus und dessen hellen Flecken. Oliv-Ocker mit Teal. Plan Ornithopod (Körperbau Plateosaurus)."""
from lib import *

A = load_recipe("Plateosaurus")
B = load_recipe("Brachiosaurus")

PAL = palette(
    (0.30, 0.58, 0.52),                 # g  Brachiosaurus-Teal
    light=(0.80, 0.74, 0.44),           # gl Plateosaurus-Ocker (Giraffen-Flecken, Muskelflächen)
    dark=(0.42, 0.38, 0.20),            # gd Oliv-Braun (Plateosaurus-Streifen, Nackenkamm)
    darker=(0.14, 0.26, 0.24),
    belly=(0.95, 0.90, 0.72),
    mouth=(0.84, 0.42, 0.44),
    eye=(0.98, 0.78, 0.15),
)

thumbs = [e for e in A["extras"] if e.__name__ == "thumb_claws"]
brachio = [e for e in B["extras"] if e.__name__ in ("nasal_helmet", "neck_crest")]

RECIPE = hybrid(
    A, B, id="Plateobrachio", plan="Ornithopod",
    head="b", spine="a", limbs="a",
    features=[C(spots, kinds=("body", "neck"), n=10, size=0.3, role="gl", seed=7, top=False)],
    extras=thumbs + brachio,
    palette=PAL,
    base_scale=0.9,
    head_kw=dict(scale=0.8, tilt=-26),
    spine_kw=dict(path=spine_path(n_tail=6, n_body=3, n_neck=4, tail_len=4.4, body_len=2.3, neck_len=3.0, hip_x=-0.9,
                                  back_z=2.75, body_rise=0.9, body_curve=1.2, body_arch=0.08, body_w=1.2, body_h=1.3,
                                  tail_base=0.8, tail_end=0.1, tail_lift=0.3, tail_bend=1.0, neck_angle=62,
                                  neck_bend=-4, neck_w=0.7, neck_end=0.4)),
)


def build():
    return assemble(RECIPE)

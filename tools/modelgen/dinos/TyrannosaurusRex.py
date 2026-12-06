"""Tyrannosaurus rex – die Referenz (Nachbau von docs/rex_generator.py mit der Bibliothek).

Bauplan: BigTheropod. Gleiche Teile, Masse und Farben wie das Original (212 Teile).
"""
from lib import *

# Wirbelsäule exakt wie im Original (Schwanzspitze -> Hals), (x, z) und (Breite, Höhe) je Segment
REX_SPINE = dict(
    pts=[(-5.3, 2.62), (-4.6, 2.5), (-3.9, 2.38), (-3.2, 2.27), (-2.5, 2.17), (-1.8, 2.1), (-1.05, 2.07),
         (-0.2, 2.12), (0.6, 2.22), (1.2, 2.48), (1.62, 2.95)],
    wh=[(0.14, 0.14), (0.22, 0.22), (0.32, 0.32), (0.44, 0.44), (0.58, 0.6), (0.76, 0.8), (1.0, 1.05),
        (1.16, 1.18), (1.02, 1.08), (0.78, 0.8)],
    n_tail=6, n_body=3, n_neck=1,
)
# (Fast gleich, aber generiert: spine_path() mit Standardwerten.)

RECIPE = dict(
    id="TyrannosaurusRex",
    plan="BigTheropod",
    base_scale=1.0,
    palette=dict(REX_PALETTE),
    spine=dict(path=REX_SPINE, tail_joints=3, belly_from=3, hip_x=-0.3, shoulder_u=0.85),
    head=C(theropod_head, scale=1.0, jaw_open=20, teeth=True),
    limbs=[
        C(arms, shoulder=(0.971, 0.56, 2.013), style="short", claws=2),
        C(biped_legs, hip=(-0.3, 0.63, 1.78), stride=(22, -12), foot="claw", toes=3, dew=True),
    ],
    features=[],
)


def build():
    return assemble(RECIPE)

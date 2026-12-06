"""Vorlage Meeresreptil (Mosasaurus): langer Körper, Krokodil-artiger Schädel mit Kegelzähnen,
4 Paddelflossen, Haischwanz. Kein Bein-Gelenk. Bauplan MarineReptile."""
from lib import *

RECIPE = dict(
    id="TplMarine", plan="MarineReptile", base_scale=1.0,
    palette=palette((0.28, 0.42, 0.55), dark=(0.16, 0.27, 0.38), darker=(0.1, 0.18, 0.27), light=(0.42, 0.58, 0.7),
                    belly=(0.88, 0.9, 0.88), eye=(0.95, 0.8, 0.25)),
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=1, tail_len=4.0, body_len=2.6, neck_len=0.5, hip_x=-1.0,
                        back_z=1.3, body_rise=0.0, body_curve=1.0, body_arch=0.1, body_w=1.05, body_h=1.05,
                        tail_base=0.8, tail_end=0.2, tail_lift=-0.2, tail_bend=1.5, tail_flat=1.25, neck_angle=4,
                        neck_w=0.85, neck_end=0.8),
        tail_joints=4, belly_from=2, hip_u=0.1, shoulder_u=0.85,
    ),
    head=C(marine_head, scale=0.95, snout=1.15, jaw_open=24),
    limbs=[C(flippers, front=dict(length=1.25, width=0.5, sweep=45, droop=20),
             back=dict(length=0.9, width=0.42, sweep=55, droop=18))],
    features=[C(tail_fin, style="shark", height=0.9, length=0.8)],
)


def build():
    return assemble(RECIPE)

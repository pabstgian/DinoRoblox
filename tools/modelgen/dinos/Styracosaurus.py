"""Styracosaurus – Ceratopsier mit langem, steil aufragendem Nasenhorn und Kragen mit 6 langen Stacheln.

Bauplan Ceratopsian: schlanker als der Triceratops, terracotta-orange mit dunklen Streifen, cremefarbene Hörner.
"""
from lib import *

PAL = palette(
    (0.80, 0.42, 0.22),            # Hauptfarbe: Terrakotta-Orange
    light=(0.93, 0.60, 0.34),      # Muskelflächen, Kragen-Innenfeld
    dark=(0.52, 0.22, 0.14),       # Streifen
    darker=(0.31, 0.13, 0.10),     # Schuppen, Hornbasis, Schnabel
    belly=(0.97, 0.88, 0.68),
    eye=(0.45, 0.85, 0.35),
)

RECIPE = dict(
    id="Styracosaurus",
    plan="Ceratopsian",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=2.8, body_len=3.0, neck_len=0.45,
                        hip_x=-1.25, back_z=2.2, body_rise=-0.25, body_curve=1.0, body_arch=0.1,
                        body_w=1.4, body_h=1.35, tail_base=0.85, tail_end=0.15, tail_lift=-0.7, tail_bend=1.15,
                        neck_angle=-12, neck_w=0.95, neck_end=0.95),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.88,
    ),
    head=C(ceratopsian_head, scale=1.1, tilt=-6, jaw_open=10),
    limbs=[
        C(quad_legs, stride=9,
          hind=dict(scale=1.0, thick=1.1, thigh=1.0, shin=0.85, meta=0.6, knee=-30, ankle=38, foot="hoof", toes=3),
          front=dict(scale=0.86, thick=1.0, thigh=0.95, shin=0.85, meta=0.55, knee=28, ankle=-22, foot="hoof",
                     toes=3)),
    ],
    features=[
        C(horns, where="nose", length=1.55, base=0.17, segs=4, up=62, out=0, curve=-6),
        C(frill, width=1.9, height=1.2, tilt=60, curve=9, rows=4, rim=5, long_spikes=6, spike_len=1.05),
    ],
)


def build():
    return assemble(RECIPE)

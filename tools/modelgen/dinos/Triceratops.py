"""Triceratops – Muster für Vierbeiner (Bauplan Ceratopsian).

Aufbau: kräftiger waagrechter Rumpf, hängender Schwanz, kurzer Hals, grosser Schädel mit Papageienschnabel,
2 lange Stirnhörner + kurzes Nasenhorn, Nackenschild mit Randzacken, 4 Beine mit Hufen.
"""
from lib import *

PAL = palette(
    (0.70, 0.50, 0.32),            # Hauptfarbe: warmes Ocker-Braun
    dark=(0.44, 0.29, 0.18),       # Streifen
    darker=(0.29, 0.19, 0.12),     # Schuppen, Hornbasis, Schnabel
    light=(0.84, 0.66, 0.44),      # Muskelflächen, Innenfeld des Schilds
    belly=(0.95, 0.88, 0.72),
    eye=(0.98, 0.74, 0.18),
)

RECIPE = dict(
    id="Triceratops",
    plan="Ceratopsian",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=2.7, body_len=3.1, neck_len=0.45,
                        hip_x=-1.3, back_z=2.25, body_rise=-0.3, body_curve=1.0, body_arch=0.12,
                        body_w=1.65, body_h=1.45, tail_base=0.95, tail_end=0.16, tail_lift=-0.75, tail_bend=1.15,
                        neck_angle=-12, neck_w=1.05, neck_end=1.0),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.88,
    ),
    head=C(ceratopsian_head, scale=1.2, tilt=-8, jaw_open=10),
    limbs=[
        C(quad_legs, stride=9,
          hind=dict(scale=1.0, thick=1.2, thigh=1.0, shin=0.85, meta=0.6, knee=-30, ankle=38, foot="hoof", toes=3),
          front=dict(scale=0.86, thick=1.12, thigh=0.95, shin=0.85, meta=0.55, knee=28, ankle=-22, foot="hoof",
                     toes=3)),
    ],
    features=[
        C(horns, where="brow", length=1.2, base=0.17, segs=3, up=26, out=10, curve=-7),
        C(horns, where="nose", length=0.36, base=0.15, segs=2, up=72, out=0, curve=-10),
        C(frill, width=1.95, height=1.3, tilt=58, curve=9, rows=5, rim=11),
    ],
)


def build():
    return assemble(RECIPE)

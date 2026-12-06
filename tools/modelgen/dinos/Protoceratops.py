"""Protoceratops – schafsgrosser Ceratopsier: kein Horn, nur ein Nasenhöcker, kurzer Kragen mit Randzacken,
grosser Kopf mit Papageienschnabel, kurzer Schwanz. Bauplan Ceratopsian, kleiner Massstab.
"""
from lib import *

PAL = palette(
    (0.62, 0.68, 0.34),            # Hauptfarbe: Wüsten-Olivgrün
    light=(0.80, 0.84, 0.50),
    dark=(0.40, 0.42, 0.20),       # Streifen
    darker=(0.24, 0.24, 0.12),     # Schuppen, Schnabel
    belly=(0.96, 0.92, 0.74),
    eye=(0.95, 0.35, 0.15),
)

RECIPE = dict(
    id="Protoceratops",
    plan="Ceratopsian",
    base_scale=0.75,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=2.0, body_len=2.3, neck_len=0.35,
                        hip_x=-0.95, back_z=1.75, body_rise=-0.1, body_curve=1.0, body_arch=0.1,
                        body_w=1.3, body_h=1.25, tail_base=0.75, tail_end=0.14, tail_lift=-0.5, tail_bend=1.1,
                        neck_angle=-8, neck_w=0.9, neck_end=0.9),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.88,
    ),
    head=C(ceratopsian_head, scale=1.3, tilt=-5, jaw_open=12),
    limbs=[
        C(quad_legs, stride=9,
          hind=dict(scale=0.85, thick=1.1, thigh=1.0, shin=0.85, meta=0.6, knee=-30, ankle=38, foot="hoof", toes=3),
          front=dict(scale=0.72, thick=1.0, thigh=0.95, shin=0.85, meta=0.55, knee=28, ankle=-22, foot="hoof",
                     toes=3)),
    ],
    features=[
        C(horns, where="nose", length=0.2, base=0.16, segs=2, up=70, out=0, curve=-6),
        C(frill, width=1.75, height=1.0, tilt=50, curve=8, rows=3, rim=9),
        C(back_plates, n=5, kinds=("body",), u_from=0.2, u_to=0.8, height=0.3, alternate=False, parts=3,
          shape="spike", role="gd", tip_role="gdd"),
    ],
)


def build():
    return assemble(RECIPE)

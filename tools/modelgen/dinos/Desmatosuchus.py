"""Desmatosuchus – gepanzerter Pflanzenfresser: breiter, niedriger Koerper in Steingrau mit Knochenschilden auf dem
Ruecken, zwei Paar langen Schulterstacheln, kleinem Schaufelschnauzen-Kopf, kurzen Spreizbeinen. Bauplan Sprawler."""
from lib import *

PAL = palette(
    (0.58, 0.52, 0.46),
    light=(0.74, 0.68, 0.60),
    dark=(0.38, 0.30, 0.26),
    darker=(0.22, 0.16, 0.13),
    belly=(0.92, 0.86, 0.72),
    mouth=(0.86, 0.46, 0.46),
    eye=(0.92, 0.66, 0.16),
)

RECIPE = dict(
    id="Desmatosuchus", plan="Sprawler", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=2.9, body_len=2.7, neck_len=0.5, hip_x=-1.2,
                        back_z=1.45, body_rise=0.0, body_curve=1.0, body_arch=0.1, body_w=1.3, body_h=1.0,
                        tail_base=0.8, tail_end=0.15, tail_lift=-0.15, tail_bend=1.1, neck_angle=8, neck_w=0.85,
                        neck_end=0.62),
        tail_joints=3, belly_from=3, hip_u=0.2, shoulder_u=0.86, scales_on=("tail",),
    ),
    head=C(beak_head, scale=0.58, snout=0.85, width=1.05, height=0.85, jaw_open=10, duck=True, teeth="blunt",
           beak_role="bd"),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.6, thick=1.05, hip_a=-10, knee=-65, ankle=70, foot="hoof", toes=3),
          front=dict(scale=0.55, thick=1.0, hip_a=-10, knee=45, ankle=-30, foot="hoof", toes=3)),
    ],
    features=[
        C(scutes, kinds=("body", "tail"), u_from=0.08, u_to=0.95, n=7, rows=2, size=0.5, role="gd", keel_role="w",
          side_spikes=0),
        C(shoulder_spikes, n=2, u=0.9, spacing=0.55, length=1.25, base=0.26, out=80, back=45, up=12, role="w",
          body_role="b"),
    ],
)


def build():
    return assemble(RECIPE)

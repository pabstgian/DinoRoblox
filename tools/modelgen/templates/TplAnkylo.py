"""Vorlage Panzer-Dino (Ankylosaurus/Euoplocephalus/Nodosaurus): flach, breit, Osteoderm-Raster,
Seitenstacheln, Keulenschwanz, kleiner breiter Schnabelkopf mit Hörnchen. Bauplan Armored."""
from lib import *

RECIPE = dict(
    id="TplAnkylo", plan="Armored", base_scale=1.0,
    palette=palette((0.56, 0.5, 0.36), dark=(0.38, 0.32, 0.22), darker=(0.26, 0.21, 0.14), belly=(0.9, 0.84, 0.68)),
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=2.6, body_len=2.8, neck_len=0.35, hip_x=-1.2,
                        back_z=1.6, body_rise=-0.15, body_curve=1.0, body_arch=0.18, body_w=1.9, body_h=1.1,
                        tail_base=0.7, tail_end=0.22, tail_lift=-0.15, tail_bend=1.0, neck_angle=-12, neck_w=0.9,
                        neck_end=0.85),
        tail_joints=3, belly_from=2, hip_u=0.2, shoulder_u=0.85, stripes_on=("tail",), scales_on=(),
        muscles_on=("body",),
    ),
    head=C(beak_head, scale=0.72, width=1.45, height=0.9, tilt=-8, jaw_open=6),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.72, thick=1.25, shin=0.8, meta=0.55, knee=-25, ankle=30, foot="hoof", toes=3),
          front=dict(scale=0.62, thick=1.2, shin=0.85, meta=0.5, knee=22, ankle=-15, foot="hoof", toes=3)),
    ],
    features=[
        C(armor_plates, n=5, rows=(0.0, 38.0, 72.0), size=0.3, side_spikes=True, spike_len=0.4),
        C(club_tail, size=0.6),
        C(horns, where="skull", length=0.32, base=0.14, segs=1, up=-15, out=60, curve=0, role="gdd", tip_role="bd"),
    ],
)


def build():
    return assemble(RECIPE)

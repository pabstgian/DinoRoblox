"""Huayangosaurus – kleiner, früher Stegosaurier: kurze tiefe Schnauze, kleine spitze Plattenreihe,
Stachelpaare an Schulter und Schwanz. Bauplan Armored."""
import re
from lib import *

PAL = palette(
    (0.60, 0.42, 0.55),
    dark=(0.95, 0.78, 0.30),
    darker=(0.30, 0.17, 0.30),
    belly=(0.96, 0.88, 0.80),
    eye=(0.35, 0.88, 0.92),
    teeth=(0.96, 0.95, 0.90),
)


def trim_low(d):
    """Kleinteile nur bei detail=full zeigen (spart Teile bei detail=low)."""
    for p in d.parts:
        m = re.fullmatch(r"s(\d+)(?:st[01]|bel)", p.name)
        if m and int(m.group(1)) % 2 == 1:
            p.lod = LOD_DETAIL
        elif re.fullmatch(r"(?:tspike|shspike)\w*c", p.name):
            p.lod = LOD_DETAIL


RECIPE = dict(
    id="Huayangosaurus",
    plan="Armored",
    base_scale=0.85,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=2.9, body_len=2.3, neck_len=0.85, hip_x=-0.75,
                        back_z=2.2, body_rise=-0.5, body_curve=1.0, body_arch=0.3, body_w=1.05, body_h=1.2,
                        tail_base=0.72, tail_end=0.14, tail_lift=-0.3, tail_bend=0.8, neck_angle=-8, neck_bend=3,
                        neck_w=0.55, neck_end=0.5),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.88, scales_on=(),
    ),
    # kurze, tiefe Schnauze, etwas grösserer Kopf als beim Stegosaurus
    head=C(beak_head, scale=0.6, snout=0.85, height=1.1, tilt=-6, jaw_open=7, beak_role="gdd"),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.9, thick=1.0, shin=0.95, meta=0.5, knee=-18, ankle=18, foot="pillar", toes=3),
          front=dict(scale=0.78, thick=0.95, shin=0.9, meta=0.45, knee=18, ankle=-10, foot="pillar", toes=3)),
    ],
    features=[
        C(back_plates, n=9, kinds=("tail", "body", "neck"), u_from=0.25, u_to=0.92, height=1.0, peak=0.5,
          parts=3, lean=4, min_h=0.4, tip_role="gd", vein_role="gdd"),
        C(shoulder_spikes, n=2, u=0.74, length=0.9, base=0.14, out=70, back=40, up=18, spacing=0.4,
          body_role="gd", role="w"),
        C(tail_spikes, pairs=2, length=0.85, base=0.11, u_from=0.03, u_to=0.13, out=35, back=28),
    ],
    extras=[trim_low],
)


def build():
    return assemble(RECIPE)

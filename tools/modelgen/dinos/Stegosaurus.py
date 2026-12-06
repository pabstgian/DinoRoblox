"""Stegosaurus – hoher gewölbter Rücken, kleiner Kopf, grosse versetzte Platten, 4 Schwanzstacheln. Bauplan Armored."""
import re
from lib import *

PAL = palette(
    (0.50, 0.60, 0.38),
    dark=(0.86, 0.45, 0.17),
    darker=(0.42, 0.20, 0.12),
    belly=(0.92, 0.88, 0.70),
    eye=(0.98, 0.74, 0.18),
)


def trim_low(d):
    """Seitenstreifen jedes zweiten Segments nur bei detail=full zeigen (spart Teile bei detail=low)."""
    for p in d.parts:
        m = re.fullmatch(r"s(\d+)(?:st[01]|bel)", p.name)
        if m and int(m.group(1)) % 2 == 1:
            p.lod = LOD_DETAIL


RECIPE = dict(
    id="Stegosaurus",
    plan="Armored",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.2, body_len=2.6, neck_len=0.9, hip_x=-0.9,
                        back_z=2.75, body_rise=-1.0, body_curve=1.0, body_arch=0.45, body_w=1.25, body_h=1.4,
                        tail_base=0.8, tail_end=0.16, tail_lift=-0.6, tail_bend=0.9, neck_angle=-22, neck_bend=4,
                        neck_w=0.62, neck_end=0.5),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.88, scales_on=(),
    ),
    head=C(beak_head, scale=0.5, snout=1.2, tilt=-12, jaw_open=6, beak_role="gdd"),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=1.0, thick=1.15, shin=0.95, meta=0.5, knee=-15, ankle=15, foot="pillar", toes=3),
          front=dict(scale=0.7, thick=1.05, shin=0.9, meta=0.45, knee=18, ankle=-10, foot="pillar", toes=3)),
    ],
    features=[
        C(back_plates, n=11, kinds=("tail", "body", "neck"), u_from=0.22, u_to=0.9, height=1.7, peak=0.55,
          parts=3, lean=5, min_h=0.3, tip_role="gd", vein_role="gdd"),
        C(tail_spikes, pairs=2, length=1.0, base=0.12, u_from=0.03, u_to=0.14, out=28, back=30),
    ],
    extras=[trim_low],
)


def build():
    return assemble(RECIPE)

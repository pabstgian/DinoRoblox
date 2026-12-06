"""Kentrosaurus – kleinere Platten vorne, lange Stacheln auf Hüfte und Schwanz, Schulterstacheln,
Thagomizer mit 3 Paaren. Bauplan Armored."""
import re
from lib import *

PAL = palette(
    (0.72, 0.58, 0.36),
    dark=(0.60, 0.26, 0.20),
    darker=(0.30, 0.15, 0.13),
    belly=(0.95, 0.89, 0.72),
    eye=(0.90, 0.30, 0.12),
    teeth=(0.95, 0.93, 0.85),
)


def trim_low(d):
    """Seitenstreifen jedes zweiten Segments nur bei detail=full zeigen."""
    for p in d.parts:
        m = re.fullmatch(r"s(\d+)(?:st[01]|bel)", p.name)
        if m and int(m.group(1)) % 2 == 1:
            p.lod = LOD_DETAIL
        elif re.fullmatch(r"(?:tspike|shspike)\w*c", p.name):
            p.lod = LOD_DETAIL


RECIPE = dict(
    id="Kentrosaurus",
    plan="Armored",
    base_scale=0.9,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.4, body_len=2.4, neck_len=0.9, hip_x=-0.8,
                        back_z=2.3, body_rise=-0.7, body_curve=1.0, body_arch=0.3, body_w=1.05, body_h=1.2,
                        tail_base=0.7, tail_end=0.14, tail_lift=-0.3, tail_bend=0.9, neck_angle=-15, neck_bend=4,
                        neck_w=0.55, neck_end=0.45),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.88, scales_on=(),
    ),
    head=C(beak_head, scale=0.48, snout=1.3, tilt=-10, jaw_open=6, beak_role="gdd"),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.95, thick=1.05, shin=0.95, meta=0.5, knee=-15, ankle=15, foot="pillar", toes=3),
          front=dict(scale=0.72, thick=0.95, shin=0.9, meta=0.45, knee=18, ankle=-10, foot="pillar", toes=3)),
    ],
    features=[
        # kleine Platten vorne (Hals/Schulter)
        C(back_plates, n=6, kinds=("body", "neck"), u_from=0.4, u_to=0.92, height=0.9, peak=0.35, parts=3,
          lean=4, min_h=0.45, tip_role="gd", vein_role="gdd"),
        # lange Stacheln hinten (Hüfte und Schwanz)
        C(back_plates, n=7, kinds=("tail", "body"), u_from=0.12, u_to=0.58, height=1.15, shape="spike",
          alternate=True, offset=0.2, role="w", tip_role="gd", peak=0.6, min_h=0.5),
        C(shoulder_spikes, n=1, u=0.74, length=1.5, base=0.2, out=80, back=35, up=12, body_role="gd", role="w"),
        C(tail_spikes, pairs=3, length=1.0, base=0.11, u_from=0.03, u_to=0.2, out=40, back=25),
    ],
    extras=[trim_low],
)


def build():
    return assemble(RECIPE)

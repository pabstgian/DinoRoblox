"""Gigantspinosaurus – kleiner Stegosaurier mit riesigen Schulterstacheln, niedrige Platten, kurzer Hals.
Bauplan Armored."""
import re
from lib import *

PAL = palette(
    (0.42, 0.52, 0.64),
    dark=(0.86, 0.66, 0.22),
    darker=(0.20, 0.24, 0.36),
    belly=(0.88, 0.90, 0.84),
    eye=(0.35, 0.92, 0.62),
    teeth=(0.93, 0.94, 0.88),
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
    id="Gigantspinosaurus",
    plan="Armored",
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=2.8, body_len=2.5, neck_len=0.8, hip_x=-0.8,
                        back_z=2.25, body_rise=-0.5, body_curve=1.0, body_arch=0.25, body_w=1.3, body_h=1.2,
                        tail_base=0.8, tail_end=0.16, tail_lift=-0.3, tail_bend=0.8, neck_angle=-12, neck_bend=4,
                        neck_w=0.62, neck_end=0.5),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.88, scales_on=(),
    ),
    head=C(beak_head, scale=0.5, snout=1.15, tilt=-8, jaw_open=6, beak_role="gdd"),
    limbs=[
        C(quad_legs, stride=8,
          hind=dict(scale=0.92, thick=1.1, shin=0.95, meta=0.5, knee=-15, ankle=15, foot="pillar", toes=3),
          front=dict(scale=0.75, thick=1.05, shin=0.9, meta=0.45, knee=18, ankle=-10, foot="pillar", toes=3)),
    ],
    features=[
        # niedrige Rückenplatten
        C(back_plates, n=9, kinds=("tail", "body", "neck"), u_from=0.3, u_to=0.92, height=0.8, peak=0.5, parts=3,
          lean=4, min_h=0.45, tip_role="gd", vein_role="gdd"),
        # die riesigen Schulterstacheln
        C(shoulder_spikes, n=1, u=0.72, length=2.5, base=0.34, out=88, back=30, up=14, segs=3,
          body_role="gd", role="w"),
        C(tail_spikes, pairs=2, length=0.8, base=0.1, u_from=0.03, u_to=0.14, out=35, back=28),
    ],
    extras=[trim_low],
)


def build():
    return assemble(RECIPE)

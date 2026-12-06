"""Maiasaura – freundliche 'gute Mutter-Echse': Entenschnabel mit kleinem Stirnhöcker, malvenfarben. Plan Ornithopod."""
from lib import *

PAL = palette(
    (0.64, 0.44, 0.62),
    light=(0.82, 0.62, 0.78),
    dark=(0.40, 0.24, 0.44),
    darker=(0.24, 0.13, 0.28),
    belly=(0.98, 0.90, 0.84),
    mouth=(0.88, 0.45, 0.52),
    eye=(0.55, 0.90, 0.45),
)


def brow_bump(d):
    """Kleiner Knochenhöcker zwischen den Augen (arttypisch für Maiasaura)."""
    hk = d.head
    hk.box("bump_a", (0.38, 0.42, 0.14), (0.62, 0, 0.73), "gl", stretch=False)
    hk.box("bump_b", (0.26, 0.3, 0.12), (0.62, 0, 0.85), "gd", stretch=False)
    hk.box("bump_c", (0.12, 0.14, 0.07), (0.62, 0, 0.95), "gdd", stretch=False, lod=LOD_DETAIL)


RECIPE = dict(
    id="Maiasaura", plan="Ornithopod", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=2, tail_len=3.1, body_len=2.2, neck_len=0.95, hip_x=-0.85,
                        back_z=2.3, body_rise=-0.2, body_curve=1.0, body_arch=0.1, body_w=1.2, body_h=1.25,
                        tail_base=0.78, tail_end=0.14, tail_lift=0.0, tail_bend=1.0,
                        neck_angle=30, neck_bend=-16, neck_w=0.62, neck_end=0.5),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.85,
    ),
    head=C(beak_head, duck=True, scale=0.74, snout=0.95, tilt=-10, jaw_open=7),
    limbs=[
        C(quad_legs, stride=12,
          hind=dict(scale=0.95, thick=1.05, shin=1.0, meta=0.85, knee=-35, ankle=45, foot="hoof", toes=3),
          front=dict(scale=0.75, thick=0.7, thigh=1.0, shin=1.0, meta=0.5, knee=20, ankle=-15, foot="hoof", toes=3)),
    ],
    features=[
        C(spots, kinds=("body", "tail"), n=9, size=0.2, role="gl", seed=2),
    ],
    extras=[brow_bump],
)


def build():
    return assemble(RECIPE)

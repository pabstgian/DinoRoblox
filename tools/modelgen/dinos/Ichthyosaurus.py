"""Ichthyosaurus – delfinartig: spindelförmiger Körper, lange schmale Schnauze, riesige Augen, hohe Rückenflosse,
Halbmond-Schwanz. Bauplan MarineReptile."""
from lib import *


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken."""
    for kind in ("tail", "body"):
        for sg in d.spine.of(kind):
            if kind == "tail" and sg.k < 2:
                continue
            for side, s in SIDES:
                d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.36), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.2),
                      "b", sg.joint, frame=sg.frame)


PAL = palette(
    (0.30, 0.48, 0.70),            # g  Delfin-Blau
    light=(0.45, 0.64, 0.82),
    dark=(0.16, 0.28, 0.46),
    darker=(0.09, 0.15, 0.30),
    belly=(0.95, 0.96, 0.98),      # b  fast weisser Bauch
    mouth=(0.88, 0.50, 0.52),
    eye=(0.98, 0.86, 0.30),
)

RECIPE = dict(
    id="Ichthyosaurus",
    plan="MarineReptile",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=3.0, body_len=3.0, neck_len=0.5, hip_x=-1.2,
                        back_z=1.3, body_rise=0.0, body_curve=1.0, body_arch=0.1, body_w=1.1, body_h=1.5,
                        tail_base=0.9, tail_end=0.22, tail_lift=-0.35, tail_bend=1.5, tail_flat=1.4, neck_angle=0,
                        neck_w=0.9, neck_end=0.8),
        tail_joints=3, belly_from=2, hip_u=0.1, shoulder_u=0.8, stripes_on=("tail", "body", "neck"),
    ),
    head=C(marine_head, scale=1.0, snout=1.9, width=0.8, height=0.85, jaw_open=14, eye_size=1.7, bumps=2),
    limbs=[C(flippers, front=dict(length=1.2, width=0.5, sweep=38, droop=35),
             back=dict(length=0.6, width=0.3, sweep=55, droop=25))],
    features=[
        C(dorsal_fin, u=0.55, height=1.0, length=1.0),
        C(tail_fin, style="crescent", height=1.3, length=1.2, thickness=0.1),
    ],
    extras=[flank_band],
)


def build():
    return assemble(RECIPE)

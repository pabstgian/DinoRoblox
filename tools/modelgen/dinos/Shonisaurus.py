"""Shonisaurus – riesiger Fischsaurier: lang gestreckter Walkörper, schmale Schnauze, 4 sehr lange Paddel,
kleine Rückenflosse, Halbmond-Schwanz, helle Flecken. Bauplan MarineReptile."""
from lib import *


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken."""
    for kind in ("tail", "body"):
        for sg in d.spine.of(kind):
            if kind == "tail":
                continue
            for side, s in SIDES:
                d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                      "b", sg.joint, frame=sg.frame)


PAL = palette(
    (0.27, 0.35, 0.58),            # g  Marine-Blau
    light=(0.42, 0.52, 0.76),
    dark=(0.15, 0.20, 0.40),
    darker=(0.08, 0.10, 0.24),
    belly=(0.80, 0.82, 0.90),      # b  helles Lavendel-Grau
    mouth=(0.80, 0.45, 0.55),
    eye=(0.90, 0.92, 0.98),
)

RECIPE = dict(
    id="Shonisaurus",
    plan="MarineReptile",
    base_scale=1.25,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=4, n_neck=1, tail_len=3.0, body_len=4.6, neck_len=0.5, hip_x=-2.3,
                        back_z=1.2, body_rise=0.0, body_curve=1.0, body_arch=0.1, body_w=1.15, body_h=1.5,
                        tail_base=0.85, tail_end=0.2, tail_lift=0.2, tail_bend=1.5, tail_flat=1.3, neck_angle=0,
                        neck_w=0.85, neck_end=0.75),
        tail_joints=3, belly_from=2, hip_u=0.12, shoulder_u=0.8, stripes_on=("tail", "body"), scale_size=0.8,
    ),
    head=C(marine_head, scale=0.95, snout=1.7, width=0.85, height=0.85, jaw_open=12, eye_size=1.1, bumps=1),
    limbs=[C(flippers, front=dict(length=2.0, width=0.55, sweep=40, droop=25),
             back=dict(length=1.8, width=0.5, sweep=45, droop=22))],
    features=[
        C(dorsal_fin, u=0.5, height=0.7, length=0.9),
        C(tail_fin, style="crescent", height=1.5, length=1.3, thickness=0.12),
        C(spots, kinds=("body", "tail"), n=4, size=0.22, role="b", seed=3, top=False, lod=LOD_DETAIL),
    ],
    extras=[flank_band],
)


def build():
    return assemble(RECIPE)

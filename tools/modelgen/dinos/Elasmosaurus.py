"""Elasmosaurus – extrem langer, dünner Schwanenhals (rund dreimal so lang wie der Rumpf), hoch im S-Bogen
getragen, winziger Kopf, kleiner kompakter Rumpf, 4 schmale spitze Paddel, kurzer spitzer Schwanz, dunkle Halsringe.
Bauplan MarineReptile.

Unterscheidung zu Plesiosaurus: Hals viel länger und dünner, steil aufgerichtet; Kopf winzig; Rumpf schmaler."""
from lib import *


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken des Rumpfes."""
    for sg in d.spine.of("body"):
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                  "b", sg.joint, frame=sg.frame)


def neck_bands(d):
    """Dunkle Ringe um den langen Hals (ein Ring je Segment)."""
    for sg in d.spine.of("neck"):
        d.box(f"nband{sg.idx}", (0.12, sg.w + 0.03, sg.h + 0.03), (sg.L * 0.15, 0, 0), "gd", sg.joint, frame=sg.frame)


PAL = palette(
    (0.16, 0.58, 0.60),            # g  Türkis
    light=(0.34, 0.74, 0.72),
    dark=(0.07, 0.34, 0.42),
    darker=(0.03, 0.18, 0.26),
    belly=(0.98, 0.93, 0.76),      # b  warmes Creme
    mouth=(0.90, 0.48, 0.45),
    eye=(0.92, 0.30, 0.22),
)

RECIPE = dict(
    id="Elasmosaurus",
    plan="MarineReptile",
    base_scale=0.8,                # Grösse: Rumpf klein, der Hals macht das Tier lang und hoch
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=3, n_neck=6, tail_len=2.0, body_len=2.5, neck_len=8.4, hip_x=-1.3,
                        back_z=1.2, body_rise=0.0, body_curve=1.0, body_arch=0.12, body_w=1.75, body_h=1.2,
                        tail_base=0.7, tail_end=0.1, tail_lift=0.1, tail_bend=1.3, tail_flat=0.9, neck_angle=62,
                        neck_bend=-15, neck_w=0.72, neck_end=0.3),
        tail_joints=2, belly_from=1, hip_u=0.1, shoulder_u=0.85, stripes_on=("tail", "body"), scale_size=0.7,
    ),
    head=C(marine_head, scale=0.36, snout=1.1, width=0.95, height=0.95, tilt=-14, jaw_open=14, eye_size=1.5, bumps=1),
    limbs=[C(flippers, front=dict(length=1.9, width=0.55, sweep=60, droop=24),
             back=dict(length=1.7, width=0.5, sweep=66, droop=22))],
    features=[
        C(spots, kinds=("neck", "body", "tail"), n=8, size=0.18, role="gdd", seed=5, top=True, lod=LOD_DETAIL),
    ],
    extras=[flank_band, neck_bands],
)


def build():
    return assemble(RECIPE)

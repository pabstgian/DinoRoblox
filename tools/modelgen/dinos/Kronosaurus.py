"""Kronosaurus – Pliosaurier mit dem grössten Kopf von allen: gewaltiger Schädel mit riesigen Zähnen,
sehr kurzer Hals, kompakter Rumpf, 4 breite Paddel, helle Narben. Bauplan MarineReptile."""
from lib import *


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken des Rumpfes."""
    for sg in d.spine.of("body"):
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                  "b", sg.joint, frame=sg.frame)


def head_scars(d):
    """Helle Narben an den Schädelseiten und kleine Knochenzacken auf der Schnauze."""
    hk = d.head
    for side, sd in SIDES:
        for k, (x, z) in enumerate(((0.55, 0.2), (0.95, 0.13), (1.4, 0.2))):
            hk.box(f"scar{side}{k}", (0.3, 0.03, 0.035), (x, sd * 0.30, z), "b", stretch=False, rot_=pitch(-25 + 20 * k))
    for k in range(4):
        hk.pyramid(f"ridge{k}", (0.12, 0.12, 0.2), (0.85 + 0.3 * k, 0, 0.36), "gdd", stretch=False)


PAL = palette(
    (0.36, 0.34, 0.46),            # g  Schiefer-Violettgrau
    light=(0.54, 0.52, 0.66),
    dark=(0.20, 0.18, 0.28),
    darker=(0.10, 0.09, 0.16),
    belly=(0.90, 0.88, 0.84),      # b  knochenweisser Bauch
    mouth=(0.78, 0.28, 0.34),
    eye=(0.95, 0.25, 0.20),
)

RECIPE = dict(
    id="Kronosaurus",
    plan="MarineReptile",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=1, tail_len=2.2, body_len=2.9, neck_len=0.4, hip_x=-1.2,
                        back_z=1.4, body_rise=0.0, body_curve=1.0, body_arch=0.12, body_w=1.8, body_h=1.7,
                        tail_base=1.0, tail_end=0.22, tail_lift=0.15, tail_bend=1.4, tail_flat=1.1, neck_angle=0,
                        neck_w=1.6, neck_end=1.5),
        tail_joints=3, belly_from=1, hip_u=0.1, shoulder_u=0.85, stripes_on=("tail", "body"),
    ),
    head=C(marine_head, scale=2.3, snout=0.9, width=1.1, height=1.2, jaw_open=26, eye_size=0.7, tooth_len=1.25),
    limbs=[C(flippers, front=dict(length=1.8, width=0.8, sweep=50, droop=24),
             back=dict(length=1.6, width=0.75, sweep=55, droop=22))],
    features=[
        C(tail_fin, style="paddle", height=0.7, length=0.9),
        C(back_plates, n=6, kinds=("tail", "body"), u_from=0.2, u_to=0.95, height=0.5, shape="spike", parts=3),
        C(spots, kinds=("body", "tail"), n=8, size=0.2, role="b", seed=11, top=False, lod=LOD_DETAIL),
    ],
    extras=[flank_band, head_scars],
)


def build():
    return assemble(RECIPE)

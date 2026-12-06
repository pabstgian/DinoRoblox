"""Liopleurodon – Pliosaurier: riesiger Kopf mit kräftigen Kiefern, kurzer Hals, massiger Tonnenrumpf,
4 breite Paddel, kurzer Schwanz. Bauplan MarineReptile."""
from lib import *


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken des Rumpfes."""
    for sg in d.spine.of("body"):
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                  "b", sg.joint, frame=sg.frame)


def head_stripes(d):
    """Dunkle Querstreifen auf Kopf und Wangen, Kinnwarzen."""
    hk = d.head
    for side, sd in SIDES:
        for k, x in enumerate((0.6, 1.0, 1.4)):
            hk.box(f"hstripe{side}{k}", (0.12, 0.03, 0.2), (x, sd * 0.30, 0.2), "gdd", stretch=False)
    for k in range(3):
        hk.box(f"hband{k}", (0.1, 0.5, 0.03), (0.7 + 0.45 * k, 0, 0.345), "gdd", stretch=False)


PAL = palette(
    (0.52, 0.30, 0.24),            # g  rostiges Braunrot
    light=(0.68, 0.45, 0.34),
    dark=(0.30, 0.16, 0.14),
    darker=(0.17, 0.08, 0.08),
    belly=(0.96, 0.86, 0.72),      # b  heller Pfirsich-Bauch
    mouth=(0.80, 0.30, 0.32),
    eye=(1.0, 0.72, 0.15),
)

RECIPE = dict(
    id="Liopleurodon",
    plan="MarineReptile",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=4, n_body=3, n_neck=1, tail_len=2.4, body_len=3.2, neck_len=0.5, hip_x=-1.3,
                        back_z=1.4, body_rise=0.0, body_curve=1.0, body_arch=0.15, body_w=1.9, body_h=1.7,
                        tail_base=1.0, tail_end=0.22, tail_lift=0.15, tail_bend=1.4, tail_flat=1.1, neck_angle=0,
                        neck_w=1.5, neck_end=1.35),
        tail_joints=3, belly_from=1, hip_u=0.1, shoulder_u=0.85, stripes_on=("tail", "body"),
    ),
    head=C(marine_head, scale=1.85, snout=0.95, width=1.15, height=1.15, jaw_open=24, eye_size=0.8, tooth_len=1.1),
    limbs=[C(flippers, front=dict(length=1.9, width=0.85, sweep=50, droop=24),
             back=dict(length=1.7, width=0.8, sweep=55, droop=22))],
    features=[
        C(tail_fin, style="paddle", height=0.7, length=0.9),
        C(spots, kinds=("body", "tail"), n=9, size=0.2, role="gd", seed=4, top=True, lod=LOD_DETAIL),
    ],
    extras=[flank_band, head_stripes],
)


def build():
    return assemble(RECIPE)

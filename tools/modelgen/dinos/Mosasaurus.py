"""Mosasaurus – riesiger Meeresräuber: massiger Echsenkopf mit Kegelzähnen, kräftiger Rumpf, kurze Paddel,
langer Schwanz mit Haischwanz-Flosse und Rückenkamm. Bauplan MarineReptile."""
from lib import *

PAL = palette(
    (0.17, 0.40, 0.38),            # g  dunkles Petrol-Grün (Rücken)
    light=(0.30, 0.55, 0.50),
    dark=(0.09, 0.24, 0.26),
    darker=(0.05, 0.13, 0.16),
    belly=(0.90, 0.88, 0.76),      # b  heller Bauch (Gegenschattierung)
    mouth=(0.86, 0.40, 0.42),
    eye=(0.95, 0.80, 0.20),
)

def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken von Schwanz und Rumpf."""
    for kind in ("tail", "body"):
        for sg in d.spine.of(kind):
            if kind == "tail" and sg.k < 1:
                continue
            for side, s in SIDES:
                d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                      "b", sg.joint, frame=sg.frame)


RECIPE = dict(
    id="Mosasaurus",
    plan="MarineReptile",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=1, tail_len=3.6, body_len=2.9, neck_len=0.45, hip_x=-1.0,
                        back_z=1.6, body_rise=0.0, body_curve=1.0, body_arch=0.12, body_w=1.55, body_h=1.6,
                        tail_base=1.0, tail_end=0.3, tail_lift=0.45, tail_bend=1.4, tail_flat=1.3, neck_angle=3,
                        neck_w=1.1, neck_end=1.0),
        tail_joints=4, belly_from=2, hip_u=0.1, shoulder_u=0.85,
    ),
    head=C(marine_head, scale=1.5, snout=1.0, width=1.25, height=1.2, jaw_open=22),
    limbs=[C(flippers, front=dict(length=1.1, width=0.55, sweep=50, droop=25),
             back=dict(length=0.95, width=0.5, sweep=55, droop=22))],
    features=[
        C(tail_fin, style="shark", height=1.9, length=1.5, thickness=0.12),
        C(back_plates, n=9, kinds=("tail", "body"), u_from=0.1, u_to=0.95, height=0.65, shape="spike", parts=3),
    ],
    extras=[flank_band],
)


def build():
    return assemble(RECIPE)

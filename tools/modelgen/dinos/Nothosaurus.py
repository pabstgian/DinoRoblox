"""Nothosaurus – schlanker Küsten-Räuber der Trias: langgestreckter Körper, mittellanger Hals, flacher Kopf mit
nach aussen ragenden Fangzähnen, 4 kurze Paddelfüsse, langer Schwanz mit Querbändern. Bauplan MarineReptile."""
from lib import *


def flank_band(d):
    """Gegenschattierung: heller Streifen an den unteren Flanken des Rumpfes."""
    for sg in d.spine.of("body"):
        for side, s in SIDES:
            d.box(f"flk{sg.idx}{side}", (sg.L * 0.92, 0.04, sg.h * 0.34), (0, s * (sg.w / 2 + 0.005), -sg.h * 0.22),
                  "b", sg.joint, frame=sg.frame)


def fangs(d):
    """Lange Fangzähne vorne, nach aussen und leicht nach vorne gespreizt (Nothosaurus-Zahnkranz)."""
    hk = d.head
    for side, sd in SIDES:
        for k, x in enumerate((1.75, 1.95)):
            d.spike(f"fang{side}{k}", 0.07 * hk.scale, 0.55 * hk.scale, hk.p((x, sd * 0.22, -0.02)),
                    hk.dir((0.35, sd * 0.8, -0.5)), "w", hk.joint)
            d.spike(f"jfang{side}{k}", 0.07 * hk.scale, 0.5 * hk.scale, hk.p((x - 0.1, sd * 0.2, 0.02), jaw=True),
                    hk.dir((0.35, sd * 0.8, 0.5)), "w", hk.jaw_joint)


PAL = palette(
    (0.70, 0.56, 0.32),            # g  sandiges Ocker
    light=(0.84, 0.72, 0.46),
    stripe=(0.45, 0.28, 0.14),     # gd/gdd: braune Querbänder
    belly=(0.97, 0.92, 0.76),      # b  heller Bauch
    mouth=(0.86, 0.42, 0.40),
    eye=(0.55, 0.85, 0.30),
)

RECIPE = dict(
    id="Nothosaurus",
    plan="MarineReptile",
    base_scale=0.95,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=4.0, body_len=2.7, neck_len=1.9, hip_x=-1.3,
                        back_z=1.1, body_rise=0.0, body_curve=1.0, body_arch=0.08, body_w=1.2, body_h=1.2,
                        tail_base=0.7, tail_end=0.12, tail_lift=-0.1, tail_bend=1.3, tail_flat=0.9, neck_angle=14,
                        neck_bend=-4, neck_w=0.8, neck_end=0.55),
        tail_joints=3, belly_from=2, hip_u=0.1, shoulder_u=0.85, stripes_on=("tail", "body"), scale_size=0.7,
    ),
    head=C(marine_head, scale=0.8, snout=1.5, width=1.05, height=0.7, jaw_open=18, eye_size=1.2, bumps=2,
           tooth_len=1.5),
    limbs=[C(flippers, front=dict(length=1.6, width=0.62, sweep=65, droop=20),
             back=dict(length=1.6, width=0.65, sweep=72, droop=18))],
    features=[],
    extras=[flank_band, fangs],
)


def build():
    return assemble(RECIPE)

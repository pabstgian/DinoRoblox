"""Majungasaurus – Madagaskars Raubsaurier: kurzer, breiter Schaedel mit dem runden Stirnknubbel, dicker Hals,
winzige Arme, kraeftiger Schwanz. Terrakotta mit dunklen Streifen und hellen Narben-Flecken. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.76, 0.46, 0.28),
    light=(0.92, 0.66, 0.46),
    dark=(0.44, 0.22, 0.14),
    darker=(0.24, 0.12, 0.08),
    belly=(0.96, 0.88, 0.72),
    mouth=(0.84, 0.38, 0.40),
    eye=(0.96, 0.84, 0.18),
)


def forehead_knob(d):
    """Runder Stirnknubbel (3 Stufen) in Knochenfarbe auf dem Schaedeldach."""
    hk = d.head
    hk.box("knob0", (0.34, 0.34, 0.1), (0.6, 0, 0.72), "gd", stretch=False)
    hk.box("knob1", (0.26, 0.26, 0.1), (0.6, 0, 0.81), "b", stretch=False)
    hk.box("knob2", (0.16, 0.16, 0.08), (0.6, 0, 0.89), "w", stretch=False)


RECIPE = dict(
    id="Majungasaurus", plan="Raptor", base_scale=1.05,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.4, body_len=2.1, neck_len=0.65, hip_x=-0.9,
                        back_z=1.9, body_rise=0.25, body_curve=1.5, body_w=1.05, body_h=1.1, tail_base=0.72,
                        tail_end=0.13, tail_lift=0.2, tail_bend=1.1, neck_angle=35, neck_bend=-4, neck_w=0.82,
                        neck_end=0.76),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.88, scale_shape="box",
    ),
    head=C(theropod_head, scale=0.86, snout=0.66, height=1.2, width=1.15, jaw_open=18, brow_horns=False, bumps=2,
           tooth_len=1.0),
    limbs=[
        C(arms, style="short", length=0.45, thick=0.85, claws=3, claw_len=0.8),
        C(biped_legs, stride=(20, -12), scale=0.92, thick=0.95, meta=1.05, foot="claw", toes=3, dew=False),
    ],
    features=[
        C(spots, kinds=("body", "tail", "neck"), n=10, size=0.17, role="gl", seed=8, lod=LOD_CORE),
    ],
    extras=[forehead_knob],
)


def build():
    return assemble(RECIPE)

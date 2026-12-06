"""Dilophosaurus – schlanker Jaeger mit zwei hohen Laengskaemmen auf dem Kopf (rot-orange), langer Hals,
smaragdgruener Koerper, Kerbe in der Oberkiefer-Schnauze (zwei Hoernchen), lange Beine. Bauplan Raptor."""
from lib import *

PAL = palette(
    (0.28, 0.58, 0.38),
    light=(0.46, 0.76, 0.52),
    dark=(0.90, 0.36, 0.12),          # gd: Kamm + Streifen leuchtend rotorange
    darker=(0.12, 0.28, 0.18),
    belly=(0.96, 0.92, 0.72),
    mouth=(0.86, 0.38, 0.42),
    eye=(1.0, 0.86, 0.12),
)

def twin_crests(d):
    """Zwei hohe, duenne Kammplatten (links/rechts) auf Schnauze und Stirn, mit hellem Rand."""
    hk = d.head
    cols = ((0.62, 0.38), (0.82, 0.66), (1.02, 0.88), (1.22, 0.84), (1.42, 0.62), (1.62, 0.34))
    for side, s in SIDES:
        for k, (x, h) in enumerate(cols):
            hk.box(f"dcr{side}{k}", (0.21, 0.07, h), (x, s * 0.2, 0.40 + h / 2), "gd", stretch=False)
            hk.box(f"dcap{side}{k}", (0.21, 0.09, 0.07), (x, s * 0.2, 0.40 + h + 0.03), "gl", stretch=False,
                   lod=LOD_DETAIL)


RECIPE = dict(
    id="Dilophosaurus", plan="Raptor", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=3, tail_len=3.9, body_len=2.0, neck_len=1.15, hip_x=-0.9,
                        back_z=1.95, body_rise=0.3, body_curve=1.6, body_w=0.82, body_h=0.88, tail_base=0.56,
                        tail_end=0.1, tail_lift=0.35, tail_bend=1.1, neck_angle=50, neck_bend=-20, neck_w=0.48,
                        neck_end=0.4),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.88, scale_shape="pyramid",
    ),
    head=C(theropod_head, scale=0.72, snout=1.15, height=0.82, width=0.78, jaw_open=18, brow_horns=False, bumps=0,
           tooth_len=0.9),
    limbs=[
        C(arms, style="long", length=0.9, thick=0.8, claws=3, claw_len=1.0, upper_a=-45, lower_a=-35, hand_a=-30),
        C(biped_legs, stride=(20, -12), scale=0.9, thick=0.82, meta=1.2, foot="claw", toes=3, dew=False),
    ],
    features=[
    ],
    extras=[twin_crests],
)


def build():
    return assemble(RECIPE)

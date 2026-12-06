"""Daspletosaurus – "schreckliche Echse": tiefer, höckeriger Schädel mit vielen Knubbeln auf Schnauze, Wangen
und Kiefer, massiger Rumpf, kleine Arme. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.47, 0.51, 0.58),            # g  Schiefergrau
    light=(0.64, 0.68, 0.74),
    dark=(0.24, 0.26, 0.31),
    darker=(0.08, 0.09, 0.11),
    belly=(0.84, 0.82, 0.76),
    mouth=(0.76, 0.34, 0.38),
    eye=(0.98, 0.35, 0.12),
)


def face_knobs(d):
    """Der typische Höckerschädel: Knubbel an Wange, Kiefer und Stirn."""
    hk = d.head
    for side, s in SIDES:
        for k in range(3):
            hk.pyramid(f"fknob{side}{k}", (0.12, 0.12, 0.1), (0.2 + 0.28 * k, 0.5 * s, 0.34 - 0.05 * (k % 2)),
                       "gdd", stretch=False, rot_=roll(-80 * s), lod=LOD_DETAIL)
        hk.pyramid(f"jknob{side}", (0.12, 0.12, 0.1), (0.55, 0.36 * s, -0.12), "gdd", jaw=True,
                   rot_=roll(-80 * s), stretch=False, lod=LOD_DETAIL)


RECIPE = dict(
    id="Daspletosaurus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=6, n_body=3, n_neck=1, tail_len=3.9, body_len=2.35, neck_len=0.6, hip_x=-1.0,
                        back_z=2.0, body_rise=0.35, body_w=1.3, body_h=1.25, tail_base=0.85, tail_end=0.15,
                        tail_lift=0.4, neck_angle=42, neck_w=0.92, neck_end=0.82),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.85,
    ),
    head=C(theropod_head, scale=1.0, snout=0.88, width=1.05, height=1.2, jaw_open=18, teeth=True,
           brow_horns=True, bumps=5),
    limbs=[
        C(arms, style="short", length=0.7, thick=0.85, claws=2),
        C(biped_legs, stride=(22, -12), foot="claw", toes=3, dew=True, thick=1.12, scale=0.98),
    ],
    features=[],
    extras=[face_knobs],
)


def build():
    return assemble(RECIPE)

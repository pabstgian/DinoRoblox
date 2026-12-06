"""Suchomimus – sehr lange, schmale Schnauze mit Nasenknolle, niedriges Rückensegel von Hals bis Schwanz,
lange Arme mit Daumenkralle, hochbeinig und schlank. Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.84, 0.70, 0.40),            # g  Wüstensand-Gold
    light=(0.95, 0.85, 0.58),
    dark=(0.30, 0.52, 0.60),       # gd Blaugrün: Streifen + Segel
    darker=(0.17, 0.27, 0.33),
    belly=(0.97, 0.93, 0.80),
    mouth=(0.84, 0.44, 0.44),
    eye=(0.90, 0.35, 0.12),
)


def thumb_claws(d):
    for side, s in SIDES:
        d.spike(f"thumb{side}", 0.11, 0.48, d.anchors[f"hand_{side}"], (0.35, s * 0.15, -0.95), "w", f"ArmLower{side}")


def nose_bulb(d):
    """Knolle an der Schnauzenspitze + niedriger Kamm vor den Augen."""
    hk = d.head
    hk.box("bulb", (0.2, 0.34, 0.16), (1.9, 0, 0.5), "gd")
    hk.box("bulbtip", (0.1, 0.2, 0.08), (2.0, 0, 0.58), "gdd", lod=LOD_DETAIL)
    for k, h in enumerate((0.1, 0.17, 0.1)):
        hk.box(f"screst{k}", (0.18, 0.06, h), (0.62 + 0.22 * k, 0, 0.44 + h / 2), "gd", stretch=False)


RECIPE = dict(
    id="Suchomimus",
    plan="BigTheropod",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=4.0, body_len=2.3, neck_len=1.0, hip_x=-1.0,
                        back_z=2.0, body_rise=0.2, body_w=0.95, body_h=1.05, tail_base=0.66, tail_end=0.13,
                        tail_lift=0.3, neck_angle=38, neck_w=0.64, neck_end=0.54),
        tail_joints=3, belly_from=2, hip_u=0.25, shoulder_u=0.86, scales_on=(),
    ),
    head=C(theropod_head, scale=0.9, snout=1.75, width=0.58, height=0.8, jaw_open=12, teeth=True,
           brow_horns=False, bumps=0, nose_ridge=False),
    limbs=[
        C(arms, style="long", length=1.05, thick=1.15, claws=2, claw_len=1.2, upper_a=-58, lower_a=28, hand_a=-45),
        C(biped_legs, stride=(22, -12), foot="claw", toes=3, dew=True, thick=0.88, scale=1.0),
    ],
    features=[
        C(sail, kinds=("tail", "body", "neck"), u_from=0.4, u_to=1.0, height=0.85, n=8, profile="hump",
          role="gd", role2="gl", spine_role="gdd", edge_role="gdd", stripes=True),
    ],
    extras=[thumb_claws, nose_bulb],
)


def build():
    return assemble(RECIPE)

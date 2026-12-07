"""Suchomimus – "Krokodil-Nachahmer": extrem lange, schmale, tief gehaltene Schnauze mit Nasenknolle, langer
waagrechter Hals (Kopf tief), dreieckiger Höckerkamm mit Spitze über der Hüfte (kein grosses Segel wie Spinosaurus,
anders als der segellose Baryonyx), schlanker Rumpf, lange schlanke Beine, lange Arme mit Daumenkralle.
Bauplan BigTheropod."""
from lib import *

PAL = palette(
    (0.84, 0.70, 0.40),            # g  Wüstensand-Gold
    light=(0.95, 0.85, 0.58),
    dark=(0.30, 0.52, 0.60),       # gd Blaugrün: Streifen + Kamm
    darker=(0.17, 0.27, 0.33),
    belly=(0.97, 0.93, 0.80),
    mouth=(0.84, 0.44, 0.44),
    eye=(0.90, 0.35, 0.12),
)


def thumb_claws(d):
    for side, s in SIDES:
        d.spike(f"thumb{side}", 0.11, 0.5, d.anchors[f"hand_{side}"], (0.35, s * 0.15, -0.95), "w", f"ArmLower{side}")


def nose_bulb(d):
    """Knolle an der Schnauzenspitze (oben + Unterkiefer) + kleiner Kamm vor den Augen."""
    hk = d.head
    hk.box("bulb", (0.24, 0.5, 0.2), (1.9, 0, 0.46), "gd")
    hk.box("lbulb", (0.26, 0.5, 0.16), (1.72, 0, -0.18), "g", jaw=True)
    for k, h in enumerate((0.1, 0.17, 0.1)):
        hk.box(f"screst{k}", (0.18, 0.06, h), (0.62 + 0.22 * k, 0, 0.44 + h / 2), "gd", stretch=False)


RECIPE = dict(
    id="Suchomimus",
    plan="BigTheropod",
    # Grösse: 1.1 = etwas grösser als der Rex, aber schlank. Nur hier ändern.
    base_scale=1.1,
    palette=PAL,
    spine=dict(
        # Rumpf fällt nach vorne ab (Hüfte = höchster Punkt), Hals fast waagrecht -> Kopf tief
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=4.2, body_len=2.3, neck_len=1.25, hip_x=-1.0,
                        back_z=2.45, body_rise=-0.28, body_curve=1.0, body_w=0.86, body_h=0.98, tail_base=0.6,
                        tail_end=0.12, tail_lift=0.55, tail_bend=1.4, neck_angle=14, neck_bend=-6, neck_w=0.6,
                        neck_end=0.48),
        tail_joints=3, belly_from=2, hip_u=0.22, shoulder_u=0.88, scales_on=(),
    ),
    head=C(theropod_head, scale=0.86, snout=2.05, width=0.52, height=0.72, jaw_open=12, tilt=-6, teeth=True,
           brow_horns=False, bumps=0, nose_ridge=False, tooth_len=0.85),
    limbs=[
        C(arms, style="long", length=1.15, thick=1.05, claws=2, claw_len=1.2, upper_a=-70, lower_a=20, hand_a=-45),
        C(biped_legs, stride=(24, -14), foot="claw", toes=3, dew=True, thick=0.8, scale=1.05, thigh=1.05,
          shin=1.12, meta=1.2),
    ],
    features=[
        # dreieckiger Höckerkamm: Spitze über der Hüfte
        C(sail, kinds=("tail", "body"), u_from=0.42, u_to=0.96, height=1.35, n=7, profile="peak",
          role="gd", role2="gl", spine_role="gdd", edge_role="gdd", stripes=True),
    ],
    extras=[thumb_claws, nose_bulb],
)


def build():
    return assemble(RECIPE)

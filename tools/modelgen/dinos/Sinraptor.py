"""Sinraptor – "chinesischer Raeuber": violetter, schlanker Hetzjaeger. Bauplan Raptor.
Form-Merkmale gegenueber den Verwandten:
- schlankster grosser Fleischfresser: hochbeinig (lange duenne Schienbeine und Mittelfuesse), schmaler Rumpf,
  duenner, hoch getragener Schwanz
- S-foermiger Hals, Kopf hoch getragen; lange, gerade, niedrige Schnauze mit zwei flachen Laengskaemmen
  (Dilophosaurus/Cryolophosaurus: hohe Kaemme; Allosaurus: Augenhoerner)
- Federstreifen (Mähne) oben auf Nacken und Ruecken statt Stacheln (Giga/Cerato: Stachelreihe)
- lange Arme mit Federn am Unterarm und 3 Krallen (raptor-artig)."""
from lib import *

PAL = palette(
    (0.52, 0.36, 0.64),
    light=(0.74, 0.60, 0.86),
    dark=(0.30, 0.18, 0.42),
    darker=(0.16, 0.09, 0.24),
    belly=(0.96, 0.90, 0.92),
    mouth=(0.88, 0.40, 0.46),
    eye=(0.98, 0.72, 0.14),
)


def tail_tuft(d):
    """Kleiner Federfächer oben an der Schwanzspitze."""
    for k, u in enumerate((0.04, 0.12, 0.2)):
        q = along(d, "tail", u)
        base = vadd(q["pos"], R(q["a"], (0, 0, q["h"] / 2)))
        tip = vadd(base, R(q["a"], (-0.32, 0, 0.22 - 0.05 * k)))
        d.beam(f"ttuft{k}", base, tip, 0.04, 0.12, "gl" if k % 2 == 0 else "gd", q["joint"])


RECIPE = dict(
    id="Sinraptor", plan="Raptor", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=2, tail_len=3.6, body_len=1.95, neck_len=1.0, hip_x=-0.85,
                        back_z=2.45, body_rise=0.22, body_curve=1.3, body_w=0.74, body_h=0.8, tail_base=0.5,
                        tail_end=0.08, tail_lift=0.55, tail_bend=1.1, neck_angle=50, neck_bend=-26, neck_w=0.48,
                        neck_end=0.44),
        tail_joints=3, belly_from=3, hip_u=0.25, shoulder_u=0.88, scale_shape="pyramid", scales_on=(),
    ),
    head=C(theropod_head, scale=0.78, snout=1.5, height=0.72, width=0.76, jaw_open=16, tilt=-4, brow_horns=False,
           bumps=0, tooth_len=0.95, nose_ridge=False),
    limbs=[
        C(arms, style="long", length=1.15, thick=0.85, claws=3, claw_len=1.4, upper_a=-40, lower_a=-30, hand_a=-30,
          feathers=3),
        C(biped_legs, stride=(24, -16), scale=1.12, thick=0.72, thigh=1.0, shin=1.25, meta=1.35, foot="claw",
          toes=3, dew=False),
    ],
    features=[
        C(head_crest, style="double", size=0.55, role="gd", edge_role="gdd"),
        C(feathers, region="neck", u_from=0.1, u_to=0.95, n=4, length=0.42, width=0.14, role="gl", role2="gd",
          lift=25, sides=False, top=True),
        C(feathers, region="body", u_from=0.15, u_to=0.95, n=5, length=0.4, width=0.14, role="gl", role2="gd",
          lift=20, sides=False, top=True),
    ],
    extras=[tail_tuft],
)


def build():
    return assemble(RECIPE)

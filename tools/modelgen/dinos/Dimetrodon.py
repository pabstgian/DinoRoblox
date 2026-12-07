"""Dimetrodon – Archetyp "synapsid" (kein Dinosaurier: Pelycosaurier). Bauplan Sprawler.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf synapsid_skull: hoher kurzer Schädel, Stirn fällt als Keil zur hohen senkrechten Schnauze, Kiefer-Stufe
  mit Säbel-Eckzähnen, ungleiche Zähne (Schneidezähne, Säbel, kleine Backenzähne), dunkles Schläfenfenster.
- Körper: niedriger Spreizbeiner-Rumpf mit gerundetem Bauch (profile="round"), kräftiger hängender Schwanz,
  riesiges Rückensegel mit Dornfortsätzen.
- kurze breite Spreizbeine mit Krallen.
Rotorange Haut, gelbe/rote Segelbahnen. Hybride bauen weiter auf der alten Fassung (dinos/_v1/Dimetrodon.py) auf.
"""
from lib import *

V1 = load_frozen("Dimetrodon")
HYBRID_RECIPE = V1.RECIPE          # load_recipe("Dimetrodon") liefert diese Fassung (Hybride bleiben gleich)

PAL = palette(
    (0.78, 0.36, 0.22),
    light=(0.96, 0.66, 0.30),
    dark=(0.50, 0.18, 0.12),
    darker=(0.28, 0.09, 0.07),
    belly=(0.96, 0.86, 0.66),
    mouth=(0.86, 0.36, 0.40),
    eye=(0.98, 0.84, 0.14),
)

RECIPE = dict(
    id="Dimetrodon", plan="Sprawler", base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=5, n_body=3, n_neck=1, tail_len=3.2, body_len=2.5, neck_len=0.4, hip_x=-1.0,
                        back_z=1.25, body_rise=0.05, body_curve=1.0, body_w=1.05, body_h=0.82, tail_base=0.62,
                        tail_end=0.1, tail_lift=-0.25, tail_bend=1.2, neck_angle=10, neck_w=0.7, neck_end=0.66),
        tail_joints=3, belly_from=3, hip_u=0.15, shoulder_u=0.86, scales_on=(), profile="round", belly_drop=0.26,
    ),
    head=C(synapsid_skull, scale=0.72, jaw_open=16, tilt=2, saber=1.1),
    limbs=[
        C(quad_legs, stride=10,
          hind=dict(scale=0.56, thick=0.95, hip_a=-10, knee=-70, ankle=80, foot="claw", toes=3),
          front=dict(scale=0.52, thick=0.9, hip_a=-10, knee=50, ankle=-30, foot="claw", toes=3)),
    ],
    features=[
        C(sail, kinds=("body", "neck"), u_from=0.0, u_to=0.98, height=2.0, n=9, profile="peak", role="gl",
          role2="b", spine_role="gdd", edge_role="gd"),
    ],
)


def build():
    return assemble(RECIPE)

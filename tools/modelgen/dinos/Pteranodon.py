"""Pteranodon – Muster für Flugsaurier (Bauplan Pterosaur, kein Zweibeiner-Läufer).

Aufbau: kurzer Rumpf, S-förmiger Hals, langer zahnloser Schnabel, nach hinten zeigender Kamm,
2 grosse Flughäute (Flugpose), kleine Hinterbeine mit Schwimmfüssen, Stummelschwanz.
"""
from lib import *

PAL = palette(
    (0.84, 0.82, 0.76),            # Körper hell sandgrau
    light=(0.95, 0.94, 0.89),
    dark=(0.86, 0.48, 0.24),       # Flughaut, Streifen, Kamm: Orange
    darker=(0.52, 0.25, 0.15),     # Kanten, Adern, Schuppen
    belly=(0.97, 0.95, 0.88),
    belly_dark=(0.93, 0.76, 0.36), # Schnabel: Horngelb
    eye=(0.98, 0.62, 0.12),
)

RECIPE = dict(
    id="Pteranodon",
    plan="Pterosaur",
    base_scale=1.0,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=2, n_neck=2, tail_len=0.5, body_len=1.05, neck_len=1.0,
                        hip_x=-0.45, back_z=2.0, body_rise=0.12, body_curve=1.0, body_w=0.6, body_h=0.56,
                        tail_base=0.3, tail_end=0.1, tail_lift=-0.05, tail_bend=1.0,
                        neck_angle=52, neck_bend=-38, neck_w=0.4, neck_end=0.32),
        tail_joints=1, belly_from=2, hip_u=0.15, shoulder_u=0.78, stripes_on=("body", "neck"),
        scales_on=("body",),
    ),
    head=C(pterosaur_head, scale=0.85, beak_len=1.15, tilt=-12, jaw_open=7, crest="back", crest_len=1.15,
           crest_h=1.1),
    limbs=[
        C(wings, style="membrane", span=3.5, chord=1.25, sweep=10, dihedral=9, wrist=0.42, panels=(4, 5),
          roles=dict(membrane="gd", membrane2="gd", vein="gdd", bone="g")),
        C(biped_legs, stride=(-72, -78), scale=0.42, thick=0.95, knee=-20, ankle=55, foot="webbed", toes=4,
          claws=True, dew=False),
    ],
    features=[
        C(feathers, region="neck", u_from=0.1, u_to=0.6, n=2, length=0.22, width=0.12, sides=False, top=True),
    ],
)


def build():
    return assemble(RECIPE)

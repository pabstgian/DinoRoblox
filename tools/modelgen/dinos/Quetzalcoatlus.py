"""Quetzalcoatlus – der Riese unter den Flugsauriern: sehr langer Hals, riesiger spitzer Speerschnabel,
kleiner Kamm, lange hohe Beine (am Boden giraffengross), gewaltige schmale Flügel. Bauplan Pterosaur.

Graubraun mit karminroten Streifen und hellem Hornschnabel.
"""
from lib import *

PAL = palette(
    (0.50, 0.47, 0.44),            # g  warmes Graubraun
    light=(0.70, 0.66, 0.60),      # gl Flughaut hell, Muskelflächen
    dark=(0.62, 0.18, 0.18),       # gd Karminrot: Streifen, Kamm, Flügelknochen
    darker=(0.20, 0.14, 0.15),     # gdd Adern, Schuppen
    belly=(0.94, 0.90, 0.80),
    belly_dark=(0.86, 0.80, 0.62), # bd Schnabel: helles Horn
    mouth=(0.80, 0.36, 0.40),
    eye=(0.95, 0.80, 0.20),
)

RECIPE = dict(
    id="Quetzalcoatlus",
    plan="Pterosaur",
    base_scale=1.15,
    palette=PAL,
    spine=dict(
        path=spine_path(n_tail=3, n_body=2, n_neck=3, tail_len=0.45, body_len=1.15, neck_len=2.3,
                        hip_x=-0.5, back_z=2.1, body_rise=0.15, body_curve=1.0, body_w=0.62, body_h=0.6,
                        tail_base=0.34, tail_end=0.1, tail_lift=-0.05, tail_bend=1.0,
                        neck_angle=60, neck_bend=-24, neck_w=0.46, neck_end=0.34),
        tail_joints=1, belly_from=2, hip_u=0.15, shoulder_u=0.78, stripes_on=("body", "neck"),
        scales_on=("body",),
    ),
    head=C(pterosaur_head, scale=1.1, beak_len=1.8, width=1.0, height=1.0, tilt=-14, jaw_open=6,
           crest="back", crest_len=0.5, crest_h=0.6),
    limbs=[
        C(wings, style="membrane", span=5.0, chord=1.2, sweep=8, dihedral=14, wrist=0.4, panels=(5, 6),
          roles=dict(membrane="gl", membrane2="g", vein="gdd", bone="gd")),
        C(biped_legs, stride=(-14, -22), scale=0.85, thick=0.95, thigh=1.0, shin=1.05, meta=1.1, knee=-22,
          ankle=30, foot="webbed", toes=4, claws=True, dew=False),
    ],
    features=[
        C(feathers, region="neck", u_from=0.1, u_to=0.8, n=3, length=0.2, width=0.1, sides=False, top=True),
    ],
)


def build():
    return assemble(RECIPE)

"""Tapejaraptor = Tapejara + Velociraptor. Tapejara-Flugsaurier mit dem riesigen Segelkamm und den breiten
Flügeln, aber mit Raptor-Zähnen im Schnabel, kräftigen Sichelkrallen-Beinen und einem Federfächer am
Schwanz; sandbraune Streifen. Bauplan Pterosaur."""
from lib import *

A = load_recipe("Tapejara")
B = load_recipe("Velociraptor")

PAL = mix_palettes(A["palette"], B["palette"], 0.35, take_from_a=("gd", "gdd", "bd", "am"))
PAL["gl"] = mix(A["palette"]["gl"], B["palette"]["gl"], 0.4)

RECIPE = hybrid(
    A, B, id="Tapejaraptor", plan="Pterosaur",
    head="a", spine="a", limbs="a", features=[],
    palette=PAL,
)
RECIPE["spine"] = dict(
    path=spine_path(n_tail=3, n_body=2, n_neck=2, tail_len=1.3, body_len=1.05, neck_len=0.85,
                    hip_x=-0.45, back_z=1.9, body_rise=0.12, body_curve=1.0, body_w=0.7, body_h=0.62,
                    tail_base=0.3, tail_end=0.1, tail_lift=-0.05, tail_bend=1.0,
                    neck_angle=50, neck_bend=-34, neck_w=0.42, neck_end=0.36),
    tail_joints=2, belly_from=1, hip_u=0.15, shoulder_u=0.78, stripes_on=("body", "neck", "tail"),
    scales_on=("body",),
)
RECIPE["limbs"] = [
    A["limbs"][0],
    C(biped_legs, stride=(-26, -38), scale=0.66, thick=0.9, meta=1.3, knee=-30, ankle=52, foot="claw", toes=3,
      sickle=True, dew=False),
]
RECIPE["features"] = [
    C(feathers, region="tail", u_from=0.0, u_to=0.6, n=3, length=0.7, width=0.18, spread=25, lift=5),
    C(feathers, region="neck", u_from=0.1, u_to=0.7, n=2, length=0.2, width=0.1, sides=False, top=True),
]


def raptor_teeth(d):
    """Kleine Raptor-Zähne entlang Ober- und Unterschnabel."""
    hk = d.head
    ln = (0.1, 0.15, 0.11, 0.14, 0.1)
    for side, s in SIDES:
        teeth_row(hk, f"rtu{side}", 1.0, 1.9, 5, 0.1 * s, 0.0, ln, 0.04, True, tilt_scale=1.5)
        teeth_row(hk, f"rtl{side}", 1.0, 1.8, 4, 0.09 * s, 0.0, ln, 0.04, False, jaw=True, tilt_scale=1.5)


RECIPE["extras"] = [raptor_teeth]


def build():
    return assemble(RECIPE)

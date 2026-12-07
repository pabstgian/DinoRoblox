"""Rhamphoraptor = Rhamphorhynchus + Utahraptor. Rhamphorhynchus-Flugsaurier mit langem dünnem Zahn-Schnabel, sehr
langem Schwanz mit grossem Rautensegel und schmalen Flügeln, dazu die Brauenhörnchen und die riesigen
Sichelkrallen-Beine des Utahraptor. Dunkles Oliv-Braun mit orangen Streifen und orangen Flügeln.
Bauplan Pterosaur."""
from lib import *

A = load_recipe("Rhamphorhynchus")
B = load_recipe("Utahraptor")

PAL = mix_palettes(A["palette"], B["palette"], 0.5, take_from_b=("gd", "am"))
PAL["g"] = mix(A["palette"]["g"], B["palette"]["g"], 0.55)
PAL["gdd"] = mix(A["palette"]["gdd"], B["palette"]["gdd"], 0.5)

RECIPE = hybrid(
    A, B, id="Rhamphoraptor", plan="Pterosaur",
    head="a", spine="a", limbs="a", features=[],
    palette=PAL,
    extras=list(A["extras"]),
)
_w = A["limbs"][0]
RECIPE["limbs"] = [
    (_w[0], dict(_w[1], roles=dict(_w[1]["roles"], membrane2="gdd"))),
    C(biped_legs, stride=(-24, -36), scale=0.66, thick=1.05, meta=1.2, knee=-30, ankle=52, foot="claw", toes=3,
      sickle=True, dew=False),
]
RECIPE["features"] = [
    C(horns, where="brow", length=0.55, base=0.14, segs=2, up=50, out=20, curve=-6, role="gdd", tip_role="w"),
    C(feathers, region="tail", u_from=0.35, u_to=0.95, n=4, length=0.4, width=0.13, spread=30, lift=5, role="gd",
      role2="gdd"),
    C(feathers, region="neck", u_from=0.1, u_to=0.9, n=2, length=0.3, width=0.12, sides=False, top=True),
]


def build():
    return assemble(RECIPE)

"""Dimorphoraptor = Dimorphodon + Velociraptor. Kleiner Dimorphodon-Flugsaurier (Membranflügel, langer Schwanz mit
Rautensegel), aber mit dem schmalen Raptor-Kopf voller Zähne und Federschopf, Federn im Nacken und kräftigen
Sichelkrallen-Beinen. Rostbraun, sandfarbene Streifen. Bauplan Pterosaur."""
from lib import *

A = load_recipe("Dimorphodon")
B = load_recipe("Velociraptor")

PAL = mix_palettes(A["palette"], B["palette"], 0.4, take_from_a=("gd", "gdd", "bd", "am"))

RECIPE = hybrid(
    A, B, id="Dimorphoraptor", plan="Pterosaur",
    head="b", spine="a", limbs="a", features=[],
    palette=PAL,
    head_kw=dict(scale=0.78, snout=1.35, tilt=-8, jaw_open=18, height=0.95, width=0.95),
    extras=list(A["extras"]),
)
RECIPE["limbs"] = [
    A["limbs"][0],
    C(biped_legs, stride=(-24, -36), scale=0.62, thick=0.82, meta=1.3, knee=-30, ankle=52, foot="claw", toes=3,
      sickle=True, dew=False),
]
RECIPE["features"] = [
    C(feather_crest, n=3, length=0.4, width=0.1),
    C(feathers, region="neck", u_from=0.0, u_to=1.0, n=2, length=0.3, width=0.12, sides=False, top=True),
]


def build():
    return assemble(RECIPE)

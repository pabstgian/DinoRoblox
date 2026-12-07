"""Archaeonychus = Archaeopteryx + Deinonychus. Archaeopteryx-Federflügel mit Krallen und lange Federfahne am
Schwanz, aber mit dem tiefen Deinonychus-Kopf samt Brauen, Federschopf und den grossen Sichelkrallen-Beinen.
Rostrot mit schwarzblauen Streifen und rostbraunen Schwingen. Bauplan Avian."""
from lib import *

A = load_recipe("Archaeopteryx")
B = load_recipe("Deinonychus")

PAL = mix_palettes(A["palette"], B["palette"], 0.8, take_from_a=("bd",), take_from_b=("g", "gd", "gdd", "am", "b"))
PAL["gl"] = A["palette"]["gl"]          # helle Schwungfedern des Archaeopteryx

RECIPE = hybrid(
    A, B, id="Archaeonychus", plan="Avian",
    head="b", spine="a", limbs="a",
    features=["a:*"],
    palette=PAL,
    head_kw=dict(scale=0.62, tilt=-6, jaw_open=16),
    extras=list(A["extras"]),
    base_scale=0.95,
)
RECIPE["limbs"] = [
    A["limbs"][0],
    C(biped_legs, stride=(18, -10), scale=0.7, thick=0.85, meta=1.3, foot="claw", toes=3, sickle=True, dew=False),
]


def build():
    return assemble(RECIPE)

"""Raptorex = Velociraptor + Tyrannosaurus rex. Schlanker, gefiederter Velociraptor-Körper (Bauplan Raptor) mit
Sichelkrallen, langen Federarmen und Federschwanz, aber dem grossen, tiefen Rex-Schädel mit Brauenhöckern und
Wangenbuckeln. Schnell und mit hohem Biss-Schaden. Olivgrün mit sandbraunen Streifen."""
from lib import *
from hybrids._p1_tools import *

A = load_recipe("Velociraptor")
B = load_recipe("TyrannosaurusRex")

PAL = mix_palettes(A["palette"], B["palette"], 0.6, take_from_a=("gd", "gdd", "b", "bd"))
PAL["g"] = (0.50, 0.60, 0.38)
PAL["gl"] = (0.68, 0.77, 0.50)

RECIPE = hybrid(
    A, B, id="Raptorex", plan="Raptor", base_scale=0.95,
    head="b", spine="a", limbs="a",
    features=["a:*"],
    palette=PAL,
    head_kw=dict(scale=0.84, snout=1.12, width=0.92, height=0.98, tilt=-2, jaw_open=18, bumps=2),
    extras=[rex_head_details(B, keep=("head",)), diet(246)],
)


def build():
    return assemble(RECIPE)

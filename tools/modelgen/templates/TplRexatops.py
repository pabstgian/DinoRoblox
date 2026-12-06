"""Vorlage Hybrid: Rexatops = Tyrannosaurus rex + Triceratops.
Rex-Körper, -Beine und -Kopf + Stirn-/Nasenhörner und Nackenschild vom Triceratops, Farben gemischt.
Echte Hybride liegen in tools/modelgen/hybrids/<HybridId>.py (gleiches Muster)."""
from lib import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Triceratops")

RECIPE = hybrid(
    A, B, id="TplRexatops", plan="BigTheropod",
    head="a", spine="a", limbs="a",
    features=["a:*", "b:horns", "b:frill"],
    palette=mix_palettes(A["palette"], B["palette"], 0.55, take_from_b=("gd", "gdd")),
)
# Horn-/Schild-Grösse an den kleineren Rex-Kopf anpassen (Parameter der übernommenen Merkmale ändern):
RECIPE["features"] = [
    (fn, dict(kw, **({"length": kw["length"] * 0.8} if fn is horns and kw.get("where") == "brow" else {})))
    for fn, kw in RECIPE["features"]
]
RECIPE["features"] = [(fn, dict(kw, width=1.7, height=1.15, tilt=50) if fn is frill else kw)
                      for fn, kw in RECIPE["features"]]


def build():
    return assemble(RECIPE)

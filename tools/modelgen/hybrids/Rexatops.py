"""Rexatops = Tyrannosaurus rex + Triceratops. Rex-Körper, -Kopf und -Beine (Bauplan BigTheropod), dazu vom
Triceratops zwei lange Stirnhörner, ein Nasenhorn und das grosse Nackenschild; Farben gemischt: Rex-Grün wird
zu Oliv, Streifen und Hornbasen kommen in Triceratops-Braun, das Schild hat helle Innenfelder."""
from lib import *
from hybrids._p1_tools import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Triceratops")

RECIPE = hybrid(
    A, B, id="Rexatops", plan="BigTheropod",
    head="a", spine="a", limbs="a",
    features=["a:*", "b:horns", "b:frill"],
    palette=mix_palettes(A["palette"], B["palette"], 0.5, take_from_b=("gd", "gdd", "b", "bd")),
    extras=[rex_head_details(A, keep=("head",)), diet(246)],
)
# Hörner und Schild an den Rex-Kopf anpassen
retune(RECIPE, horns, where="brow", length=1.4, up=24, out=14)
retune(RECIPE, horns, where="nose", length=0.5)
retune(RECIPE, frill, width=2.0, height=1.55, tilt=64, curve=12, rows=5, rim=9)


def build():
    return assemble(RECIPE)

"""Megalosuchus = Megalosaurus + Suchomimus. Gedrungener Megalosaurus-Körper mit Buckelrücken, kurzen dicken Beinen,
Borsten-Mähne und hellen Querbändern (Bauplan Raptor), dazu der lange, schmale, nach unten gebogene Schädel mit
Haken-Schnauzenspitze, der niedrige Hautkamm über der Hüfte und die auffälligen Daumenkrallen des Suchomimus.
Robuster Allrounder in Grau-Khaki mit blaugrünen Streifen."""
from lib import *
from hybrids._p1_tools import *

A = load_recipe("Megalosaurus")
B = load_recipe("Suchomimus")

PAL = mix_palettes(A["palette"], B["palette"], 0.5, take_from_a=("gl", "gdd"), take_from_b=("gd",))
PAL["g"] = (0.62, 0.55, 0.38)

RECIPE = hybrid(
    A, B, id="Megalosuchus", plan="Raptor",
    head="b", spine="a", limbs="a",
    features=[],
    palette=PAL,
    head_kw=dict(scale=0.95, snout=1.5, width=0.66, height=0.8, tilt=-8, jaw_open=14),
    extras=[extra(A, "quill_mane"), extra(A, "light_bands"), extra(B, "hooked_snout"), extra(B, "low_crest"),
            extra(B, "thumb_claws"), diet(246)],
)


def build():
    return assemble(RECIPE)

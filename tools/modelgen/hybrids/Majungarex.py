"""Majungarex = Majungasaurus + Tyrannosaurus rex. Körper, Beine und Stummelärmchen vom Majungasaurus (lang, tief,
kurze kräftige Beine; Bauplan Raptor), der Rex-Schädel mit Brauenhöckern und aufgesetztem Stirnhorn samt rauen
Knubbeln des Majungasaurus (wird bei wenig HP wütend: glühend orange Augen). Terrakotta mit dunkelgrünen Rex-Streifen."""
from lib import *
from hybrids._p1_tools import *

A = load_recipe("Majungasaurus")
B = load_recipe("TyrannosaurusRex")

PAL = mix_palettes(A["palette"], B["palette"], 0.3, take_from_b=("gd", "gdd", "pd"))
PAL["am"] = (1.0, 0.52, 0.08)

RECIPE = hybrid(
    A, B, id="Majungarex", plan="Raptor",
    head="b", spine="a", limbs="a",
    features=["a:*"],
    palette=PAL,
    head_kw=dict(scale=0.98, snout=0.8, width=1.05, height=1.12, tilt=-4, jaw_open=18, brow_horns=False, bumps=0),
    extras=[extra(A, "forehead_knob"), rex_head_details(B, keep=("head",)), diet(246)],
)


def build():
    return assemble(RECIPE)

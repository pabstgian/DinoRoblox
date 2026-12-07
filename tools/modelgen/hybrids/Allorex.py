"""Allorex = Allosaurus + Tyrannosaurus rex. Rex-Körper, -Kopf und -Beine (Bauplan BigTheropod), dazu vom Allosaurus
die grossen dreieckigen Augenhörner, die Leisten über der Schnauze, die vorgewölbte Brust, die langen Arme mit
Sichelkrallen und der Kamm aus Platten mit goldenen Spitzen. Rost-Orange mit Rex-Dunkelgrün und Gold (Krit-Chance)."""
from lib import *
from hybrids._p1_tools import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Allosaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.55, take_from_b=("b", "am"))
PAL.update(g=(0.66, 0.46, 0.24),            # Rost-Orange (Allosaurus)
           gl=(1.0, 0.78, 0.36),            # Gold
           gd=(0.20, 0.38, 0.27),           # Rex-Dunkelgrün für Streifen, Platten, Hörner
           gdd=(0.12, 0.24, 0.18))
LIMBS = [B["limbs"][0], A["limbs"][1]]            # lange Allosaurus-Arme + Rex-Beine

RECIPE = hybrid(
    A, B, id="Allorex", plan="BigTheropod",
    head="a", spine="a", limbs="a",
    features=["b:back_plates"],
    palette=PAL,
    head_kw=dict(scale=1.04, snout=1.08, width=0.95, brow_horns=None, bumps=0, nose_ridge=False, jaw_open=20),
    extras=[extra(B, "eye_horns"), extra(B, "snout_ridges"), extra(B, "broad_chest"), diet(246)],
)
RECIPE["limbs"] = [(f, dict(kw)) for f, kw in LIMBS]
RECIPE["limbs"][0][1].pop("shoulder", None)
retune(RECIPE, back_plates, n=8, height=0.8)


def build():
    return assemble(RECIPE)

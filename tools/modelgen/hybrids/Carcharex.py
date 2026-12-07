"""Carcharex = Carcharodontosaurus + Tyrannosaurus rex. Rex-Körper und -Beine (Bauplan BigTheropod, Winzig-Ärmchen),
dazu der riesige HOHE Kastenschädel des Carcharodontosaurus mit Brauenwülsten, narbiger Schnauze und übergrossen
Messerzähnen (Blutung), Doppelreihe Knochenhöcker auf Nacken und Rücken und schwarze Tigerbänder. Blutrot mit Rex-Grün."""
from lib import *
from hybrids._p1_tools import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Carcharodontosaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.7, take_from_b=("g", "gd", "gdd", "b", "bd", "am"))
PAL["g"] = (0.68, 0.22, 0.20)
PAL["gl"] = (0.90, 0.50, 0.40)                 # helle Muskelflächen
PAL["w"] = (1.0, 0.97, 0.90)

RECIPE = hybrid(
    A, B, id="Carcharex", plan="BigTheropod",
    head="b", spine="a", limbs="a",
    features=[],
    palette=PAL,
    head_kw=dict(scale=1.22),
    extras=[extra(B, "carcha_skull"), extra(B, "tiger_bands"), extra(B, "bone_knobs"), diet(246)],
)


def build():
    return assemble(RECIPE)

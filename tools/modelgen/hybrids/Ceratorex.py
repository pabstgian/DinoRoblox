"""Ceratorex = Ceratosaurus + Tyrannosaurus rex. Rex-Körper, -Beine und Winzig-Ärmchen (Bauplan BigTheropod) mit
höherem Ruderschwanz, der Rex-Schädel mit weit offenem Maul und riesigen Säbelzähnen, dazu die hohe Nasenhorn-Klinge,
zwei spitze Brauenhörner und die Reihe spitzer Knochenstacheln von Nacken bis Schwanz (ignoriert Verteidigung).
Dunkles Oliv-Grün mit blutroten Streifen."""
import copy

from lib import *
from hybrids._p1_tools import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Ceratosaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.55, take_from_b=("gd", "gdd", "pd", "am"))
PAL["gd"] = (0.78, 0.16, 0.12)                 # rote Streifen und Stachel-Spitzen
PAL["g"] = (0.30, 0.46, 0.33)

# hoher Ruderschwanz: Schwanz-Segmente (die ersten 6 Einträge) 45% höher
path = copy.deepcopy(A["spine"]["path"])
path["wh"] = [(w, h * 1.45) if i < 6 else (w, h) for i, (w, h) in enumerate(path["wh"])]

RECIPE = hybrid(
    A, B, id="Ceratorex", plan="BigTheropod",
    head="a", spine="a", limbs="a",
    features=["b:back_plates"],
    palette=PAL,
    spine_kw=dict(path=path),
    head_kw=dict(scale=1.04, jaw_open=27, tooth_len=1.65, brow_horns=False, bumps=0, nose_ridge=False, snout=1.0),
    extras=[extra(B, "nose_blade"), extra(B, "brow_spikes"), diet(246)],
)
retune(RECIPE, back_plates, n=11, height=0.55)


def build():
    return assemble(RECIPE)

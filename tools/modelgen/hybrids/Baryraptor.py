"""Baryraptor = Baryonyx + Velociraptor. Schlanker Velociraptor-Körper mit Sichelkrallen und Federschwanz (Bauplan
Raptor), dazu der schmale Krokodil-Schädel mit Nasenkamm und die riesigen Fischhaken-Daumenkrallen des Baryonyx
(stark gegen Wasser-Dinos). Olivgrün und Sand."""
from lib import *
from hybrids._p1_tools import *

A = load_recipe("Velociraptor")
B = load_recipe("Baryonyx")

PAL = mix_palettes(A["palette"], B["palette"], 0.55, take_from_b=("g", "gl", "gd", "gdd"))
PAL["b"] = (0.95, 0.90, 0.72)

RECIPE = hybrid(
    A, B, id="Baryraptor", plan="Raptor", base_scale=0.95,
    head="b", spine="a", limbs="a",
    features=["a:feathers"],
    palette=PAL,
    head_kw=dict(scale=0.74, snout=1.45, width=0.62, height=0.78, tilt=-8, jaw_open=14),
    extras=[extra(B, "nose_crest"), extra(B, "thumb_claws"), diet(246)],
)
RECIPE["features"] = [(f, kw) for f, kw in RECIPE["features"] if kw.get("region") == "neck"]
RECIPE["limbs"] = [(arms, dict(A["limbs"][0][1], claws=2, thick=1.0, length=1.1)), A["limbs"][1]]


def build():
    return assemble(RECIPE)

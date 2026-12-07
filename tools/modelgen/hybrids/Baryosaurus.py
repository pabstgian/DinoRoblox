"""Baryosaurus = Baryonyx + Mosasaurus. Tief geduckter Baryonyx-Körper mit nach vorne gestreckten Armen und riesiger
Daumenkralle, aber mit dem Echsenkopf des Mosasaurus (vorstehende Schnauzenspitze, Brauenwulst), der grossen
Haischwanz-Flosse, Rückenstacheln und heller Flankenbinde. Olivgrün trifft Petrol. Bauplan BigTheropod."""
from lib import *

A = load_recipe("Baryonyx")
B = load_recipe("Mosasaurus")
BAR = load_module("Baryonyx")
MOSA = load_module("Mosasaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.5, take_from_a=("gd", "gdd", "b", "bd"))
PAL["g"] = (0.27, 0.50, 0.42)             # Petrol-Teal (Mosasaurus) statt Oliv
PAL["gl"] = (0.42, 0.66, 0.54)

RECIPE = hybrid(
    A, B, id="Baryosaurus", plan="BigTheropod",
    head="b", spine="a", limbs="a", features=[],
    palette=PAL,
    head_kw=dict(scale=1.15, snout=1.1, width=0.8, height=0.95, tilt=-8, jaw_open=20, eye_size=0.8),
    base_scale=0.95,
)
RECIPE["features"] = [
    C(tail_fin, style="shark", height=1.8, length=1.4, thickness=0.12),
    C(back_plates, n=6, kinds=("tail", "body"), u_from=0.2, u_to=0.92, height=0.6, alternate=False,
      shape="spike", peak=0.5, min_h=0.5),
]
RECIPE["extras"] = [BAR.thumb_claws, MOSA.flank_band, MOSA.lizard_head]


def build():
    return assemble(RECIPE)

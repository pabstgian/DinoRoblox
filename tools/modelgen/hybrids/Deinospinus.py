"""Deinospinus = Deinosuchus + Spinosaurus. Wuchtiger Alligator-Körper auf vier Spreizbeinen mit dicken
Rückenschilden (Deinosuchus), aber mit dem langen Spinosaurus-Maul samt Nasenkamm und Rosette und dem
riesigen Rückensegel in Rot-Orange. Augen oben auf dem Schädel. Bauplan Sprawler."""
from lib import *

A = load_recipe("Deinosuchus")
B = load_recipe("Spinosaurus")
DEINO = load_module("Deinosuchus")
SPINO = load_module("Spinosaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.5, take_from_b=("gl", "gd", "am"))
PAL["g"] = mix(A["palette"]["g"], B["palette"]["g"], 0.55)
PAL["gdd"] = mix(A["palette"]["gdd"], B["palette"]["gdd"], 0.5)

RECIPE = hybrid(
    A, B, id="Deinospinus", plan="Sprawler",
    head="b", spine="a", limbs="a", features=[],
    palette=PAL,
    head_kw=dict(scale=1.3, snout=1.25, width=0.95, height=0.95, tilt=-2, jaw_open=16, eyes_top=True,
                 eye_size=0.85, tooth_len=1.1),
    base_scale=1.0,
)
RECIPE["features"] = [
    C(DEINO.osteoderms, n=6, size=0.46),
    C(sail, kinds=("tail", "body"), u_from=0.38, u_to=1.0, height=2.5, n=7, profile="arc", role="gd",
      role2="gl", spine_role="gdd", edge_role="gdd"),
]
RECIPE["extras"] = [A["extras"][0], SPINO.snout_crest]


def build():
    return assemble(RECIPE)

"""Kronospinus = Kronosaurus + Spinosaurus. Tonnenförmiger, hoher Kronosaurus-Rumpf mit vier riesigen Paddeln und
Stummelschwanz, aber über dem Rücken steht das gewaltige Spinosaurus-Segel in Rot-Orange und der Kopf ist das
lange Spinosaurus-Maul mit Rosette und Nasenkamm. Violett-Schiefer mit orangem Segel. Bauplan MarineReptile.
Gross (base_scale 1.2): der Wasser-Titan mit viel HP."""
from lib import *

A = load_recipe("Kronosaurus")
B = load_recipe("Spinosaurus")
KRO = load_module("Kronosaurus")
SPINO = load_module("Spinosaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.2, take_from_b=("gl", "gd", "am"))
PAL["g"] = (0.42, 0.34, 0.56)             # Violett-Schiefer (Kronosaurus), kräftiger
PAL["gdd"] = (0.12, 0.09, 0.20)

RECIPE = hybrid(
    A, B, id="Kronospinus", plan="MarineReptile",
    head="b", spine="a", limbs="a", features=[],
    palette=PAL,
    head_kw=dict(scale=1.5, snout=1.3, width=0.95, height=0.95, tilt=-2, jaw_open=20, tooth_len=1.0),
    base_scale=1.2,
)
RECIPE["features"] = [
    C(sail, kinds=("body",), u_from=0.0, u_to=1.0, height=2.3, n=7, profile="arc", role="gd", role2="gl",
      spine_role="gdd", edge_role="gdd"),
]
RECIPE["extras"] = [KRO.flank_band, KRO.barrel, SPINO.snout_crest]


def build():
    return assemble(RECIPE)

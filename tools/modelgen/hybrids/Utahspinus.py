"""Utahspinus = Utahraptor + Spinosaurus. Massiger Utahraptor-Körper (Bauplan Raptor) mit Sichelkrallen und Federarmen,
dazu Krokodil-Schnauze mit Rosette und ein hohes Rückensegel mit Flosse am Schwanz vom Spinosaurus.
Dunkelbraun-Türkis mit orangem Segel (Wasser-Bonus)."""
from lib import *
from hybrids._p1_tools import *

A = load_recipe("Utahraptor")
B = load_recipe("Spinosaurus")
SP = mod("Spinosaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.55, take_from_b=("gl", "gd", "gdd"))
PAL["g"] = (0.30, 0.46, 0.44)
PAL["gd"] = (0.88, 0.45, 0.10)

RECIPE = hybrid(
    A, B, id="Utahspinus", plan="Raptor",
    head="b", spine="a", limbs="a",
    features=["a:feathers", "b:sail"],
    palette=PAL,
    head_kw=dict(scale=0.84, snout=1.25, width=0.84, height=0.92, jaw_open=18, tilt=-4),
    extras=[SP.snout_crest, diet(246)],
)
sails = [i for i, (f, kw) in enumerate(RECIPE["features"]) if f is sail]
RECIPE["features"][sails[0]][1].update(height=2.0, n=7, u_from=0.34, u_to=0.98)
RECIPE["features"][sails[1]][1].update(height=0.45, n=3)


def build():
    return assemble(RECIPE)

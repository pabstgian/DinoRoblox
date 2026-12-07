"""Spinorex = Spinosaurus + Tyrannosaurus rex. Rex-Körper, Rex-Beine und Winzig-Ärmchen (Bauplan BigTheropod), der
Rex-Schädel mit langgezogener Krokodil-Schnauze samt Rosette, dazu das riesige Rückensegel und die Schwanzflosse
des Spinosaurus. Türkis-grüne Haut, orange Segel und Streifen (Wasser-Arena)."""
from lib import *
from hybrids._p1_tools import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Spinosaurus")
SP = mod("Spinosaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.6, take_from_b=("gl", "gd", "gdd", "b", "bd"))

RECIPE = hybrid(
    A, B, id="Spinorex", plan="BigTheropod",
    head="a", spine="a", limbs="a",
    features=["b:sail"],
    palette=PAL,
    head_kw=dict(snout=1.34, width=0.9, height=0.96, tilt=-3, jaw_open=18, bumps=0),
    extras=[SP.snout_crest, rex_head_details(A, keep=("head",)), diet(246)],
)
# Segel an den Rex-Rücken anpassen (Spinosaurus-Segel ist für einen grösseren Rumpf gebaut)
sails = [i for i, (f, kw) in enumerate(RECIPE["features"]) if f is sail]
RECIPE["features"][sails[0]][1].update(height=2.35, n=8, u_from=0.4, u_to=1.0)
RECIPE["features"][sails[1]][1].update(height=0.55, n=3)


def build():
    return assemble(RECIPE)

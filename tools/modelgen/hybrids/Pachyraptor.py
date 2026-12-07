"""Pachyraptor – Hybrid aus Pachycephalosaurus und Velociraptor (Stärke: Kopfstoss betäubt).
Schlanker Velociraptor-Körper (Raptor-Plan, Sichelkralle, Federarme, Schwanzfächer) mit dem Dickschädel des
Pachycephalosaurus: hohe helle Knochenkuppel mit Knubbelrand, dunklem Kranz und Stachelschelf hinten.
Sandbraun mit cremefarbener Kuppel und roten Augen.
"""
import re
from lib import *

A = load_recipe("Pachycephalosaurus")
B = load_recipe("Velociraptor")

PAL = palette(
    (0.76, 0.62, 0.44),            # g  Sandbraun
    light=(0.95, 0.86, 0.68),      # gl Pachy-Creme: Kuppel
    dark=(0.42, 0.27, 0.19),       # gd Braun: Streifen, Kranz
    darker=(0.24, 0.15, 0.11),
    belly=(0.97, 0.90, 0.76),
    eye=(0.92, 0.30, 0.15),
)


def lite(d):
    """Dome-Details sparsamer: Wangen- und Schnauzenknubbel weglassen."""
    d.remove(lambda p: re.match(r"(chk|snk|nosek)", p.name))


RECIPE = hybrid(
    A, B, id="Pachyraptor", plan="Raptor", head="a", spine="b", limbs="b",
    features=[
        C(feathers, region="tail", u_from=0.0, u_to=0.5, n=3, length=0.6, width=0.16, spread=25, lift=5),
        C(feathers, region="arms", n=4, length=0.55, width=0.2),
    ],
    palette=PAL,
    head_kw=dict(scale=0.8, dome=1.5, tilt=-12),
    spine_kw=dict(scales_on=()),
    extras=A["extras"] + [lite],
)
RECIPE["base_scale"] = 0.9


def build():
    return assemble(RECIPE)

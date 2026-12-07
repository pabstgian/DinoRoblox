"""Gigantstego = Gigantspinosaurus + Stegosaurus. Hoher, gewölbter Stegosaurus-Körper mit grossen Rückenplatten und
Schwanzstacheln, dazu die riesigen, nach hinten-aussen ragenden Schulterstacheln des Gigantspinosaurus und sein
kleiner Schnabelkopf. Stegosaurus-Grün mit blaugrauem Bauch-Ton, goldene Platten, knochenweisse Stacheln.
Plan Armored (Körperbau Stegosaurus)."""
from lib import *

A = load_recipe("Gigantspinosaurus")
B = load_recipe("Stegosaurus")

PAL = palette(
    (0.44, 0.58, 0.50),                 # g  Stegosaurus-Grün mit Gigantspinosaurus-Blaugrau
    light=(0.58, 0.70, 0.66),
    dark=(0.92, 0.62, 0.18),            # gd Gold-Orange (Platten)
    darker=(0.26, 0.24, 0.32),          # gdd Schiefer-Violett (Plattenadern)
    belly=(0.90, 0.90, 0.80),
    eye=(0.45, 0.92, 0.55),
)

RECIPE = hybrid(
    A, B, id="Gigantstego", plan="Armored",
    head="a", spine="b", limbs="b",
    features=["b:*", "a:shoulder_spikes"],
    extras=A["extras"],
    palette=PAL,
    base_scale=1.0,
)


def build():
    return assemble(RECIPE)

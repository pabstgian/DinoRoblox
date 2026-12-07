"""Staurikoraptor = Staurikosaurus + Velociraptor. Staurikosaurus-Läufer (langer Hals, sehr lange dünne Beine,
extrem langer Schwanz, Hakennasen-Kopf, Kreuz des Südens auf dem Rücken) mit Velociraptor-Federarmen, Sichelkrallen
an den Füssen, Federfahne am Schwanz und Federschopf am Kopf. Orange mit sandbraunen Streifen. Plan Raptor."""
from lib import *

A = load_recipe("Staurikosaurus")
B = load_recipe("Velociraptor")

PAL = palette(
    (0.90, 0.60, 0.26),                 # g  Staurikosaurus-Orange
    light=(0.96, 0.80, 0.52),
    dark=(0.50, 0.32, 0.18),            # gd Velociraptor-Streifenbraun
    darker=(0.28, 0.17, 0.09),
    belly=(0.98, 0.92, 0.76),
    mouth=(0.86, 0.40, 0.42),
    eye=(0.98, 0.80, 0.14),
)

RECIPE = hybrid(
    A, B, id="Staurikoraptor", plan="Raptor",
    head="a", spine="a", limbs="a",
    features=[
        C(feathers, region="tail", u_from=0.0, u_to=0.5, n=3, length=0.7, width=0.18, spread=25, lift=5),
        C(feathers, region="arms", n=2, length=0.6, width=0.2),
        C(feather_crest, n=3, length=0.4, width=0.1),
    ],
    extras=A["extras"],
    palette=PAL,
    base_scale=0.85,
    limbs_kw=dict(arms=dict(length=1.15, thick=0.7, claws=3, claw_len=1.1, upper_a=-35, lower_a=-55, hand_a=-30),
                  biped_legs=dict(sickle=True)),
)


def build():
    return assemble(RECIPE)

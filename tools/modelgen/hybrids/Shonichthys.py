"""Shonichthys = Shonisaurus + Ichthyosaurus. Riesiger Shonisaurus-Walkörper (hängender Bauch mit Kehlfurchen, vier
sehr lange schmale Flossen) mit dem runden Delfinkopf des Ichthyosaurus (lange Nadelschnauze, riesiges Auge mit hellem
Ring), dessen dreieckiger Rückenflosse und senkrechter Halbmond-Schwanzflosse. Schieferblau bis Delfinblau.
Plan MarineReptile (Körperbau Shonisaurus)."""
from lib import *

A = load_recipe("Shonisaurus")
B = load_recipe("Ichthyosaurus")

PAL = palette(
    (0.32, 0.45, 0.64),                 # g  Schiefer-/Delfinblau
    light=(0.52, 0.66, 0.82),
    dark=(0.18, 0.28, 0.46),
    darker=(0.10, 0.15, 0.30),
    belly=(0.90, 0.92, 0.97),
    mouth=(0.84, 0.48, 0.54),
    eye=(0.98, 0.86, 0.30),             # Ichthyosaurus-Gelb
)

whale = [e for e in A["extras"] if e.__name__ == "whale_belly"]
ichthyo = [e for e in B["extras"] if e.__name__ in ("shark_dorsal", "crescent_fluke")]

RECIPE = hybrid(
    A, B, id="Shonichthys", plan="MarineReptile",
    head="b", spine="a", limbs="a",
    features=["a:spots"],
    extras=whale + ichthyo,
    palette=PAL,
    base_scale=1.3,
    head_kw=dict(scale=1.5, jaw_open=10),
)


def build():
    return assemble(RECIPE)

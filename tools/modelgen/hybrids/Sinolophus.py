"""Sinolophus – Hybrid aus Sinraptor und Monolophosaurus (Stärke: senkt das gegnerische Tempo).
Schlanker, hochbeiniger Sinraptor-Körper (lange Federarme, S-Hals, Federmähne) mit dem Kopf voller Längskamm:
der massive, breite goldene Helmkamm des Monolophosaurus mit dunklen Kammfenstern und abruptem Abbruch
hinter den Augen. Violett mit türkisen Federn und goldenem Kamm. Bauplan Raptor.
"""
from lib import *

A = load_recipe("Sinraptor")
B = load_recipe("Monolophosaurus")

PAL = palette(
    (0.52, 0.36, 0.64),            # g  Sinraptor-Violett
    light=(0.36, 0.76, 0.74),      # gl Türkis: Federn, Kammkappen (Mono)
    dark=(0.96, 0.78, 0.18),       # gd Gold: Helmkamm + Streifen
    darker=(0.17, 0.10, 0.26),     # gdd Dunkelviolett: Kammfenster
    belly=(0.97, 0.92, 0.84),
    mouth=(0.88, 0.40, 0.46),
    eye=(1.0, 0.45, 0.10),
)

RECIPE = hybrid(
    A, B, id="Sinolophus", plan="Raptor", head="a", spine="a", limbs="a",
    features=[
        C(feathers, region="neck", u_from=0.1, u_to=0.95, n=4, length=0.42, width=0.14, role="gl", role2="gd",
          lift=25, sides=False, top=True),
        C(feathers, region="body", u_from=0.15, u_to=0.95, n=4, length=0.4, width=0.14, role="gl", role2="gd",
          lift=20, sides=False, top=True),
    ],
    palette=PAL,
    head_kw=dict(scale=0.86, snout=1.4),
    extras=A["extras"] + B["extras"],
)
RECIPE["base_scale"] = 0.95


def build():
    return assemble(RECIPE)

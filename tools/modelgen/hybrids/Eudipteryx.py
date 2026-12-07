"""Eudipteryx = Eudimorphodon + Pteranodon. Kleiner Eudimorphodon-Körper mit langem Schwanz und Rautensegel, aber
den langen, schmalen, spitzen Pteranodon-Segelflügeln und dem Pteranodon-Kopf mit langem Klingenkamm (mit den
Nadelzähnen des Eudimorphodon für die Mehrfachbisse). Meerblau, Türkis und Orange. Plan Pterosaur."""
from lib import *

A = load_recipe("Eudimorphodon")
B = load_recipe("Pteranodon")

PAL = palette(
    (0.24, 0.42, 0.62),                 # g  Eudimorphodon-Meerblau
    light=(0.80, 0.84, 0.84),           # gl Pteranodon-Hellgrau (Muskelflächen)
    dark=(0.14, 0.64, 0.66),            # gd Türkis: Flughaut, Kamm, Streifen
    darker=(0.50, 0.24, 0.14),          # gdd Pteranodon-Rostbraun: Adern, Kanten
    belly=(0.96, 0.92, 0.80),
    belly_dark=(0.93, 0.66, 0.30),      # bd Schnabel + Schwanzsegel: Orange
    mouth=(0.86, 0.34, 0.40),
    eye=(0.98, 0.70, 0.14),
)

wing_fn = [f for f, kw in B["limbs"] if f.__name__ == "membrane_wings"][0]

RECIPE = hybrid(
    A, B, id="Eudipteryx", plan="Pterosaur",
    head="b", spine="a", limbs="a",
    features=[],
    extras=A["extras"],
    palette=PAL,
    base_scale=0.85,
    head_kw=dict(scale=0.82, beak_len=1.0, tilt=-10, jaw_open=12, teeth=True, crest_len=0.9, crest_up=6),
)
# Pteranodon-Segelflügel (lang, schmal, Spitzenstachel) mit Eudimorphodon-Farben, Eudimorphodon-Beine
RECIPE["limbs"] = [
    C(wing_fn, span=3.9, wrist=0.4, chords=((0.0, 1.0), (0.4, 0.78), (0.75, 0.4), (1.0, 0.1)), sweep=8, sweep_out=20,
      dihedral=12, dihedral_out=3, panels=(4, 5), tip_spike=0.35,
      roles=dict(membrane="dark", membrane2="g", vein="gdd", bone="gl", edge="gdd", tip="gdd")),
] + [(f, kw) for f, kw in A["limbs"] if f.__name__ == "biped_legs"]
# Rollen-Namen korrigieren (membrane_wings erwartet Farbrollen-IDs)
RECIPE["limbs"][0][1]["roles"] = dict(membrane="gd", membrane2="g", vein="gdd", bone="gl", edge="gdd", tip="gdd")


def build():
    return assemble(RECIPE)

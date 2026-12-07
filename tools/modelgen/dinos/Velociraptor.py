"""Velociraptor – Archetyp "raptor" (Referenz für Dromaeosaurier: Deinonychus, Utahraptor, Microraptor;
Troodon mit raptor_skull(troodont=True)). Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf raptor_skull(cheek_feathers=True): niedrig und lang, Stirn fällt als Keil ab, Schnauze vorne wieder
  aufgebogen, grosses rundes Auge, viele kleine gekrümmte Zähne, Federplatten an den Wangen.
- Körper spine_preset("raptor"): schlank, S-Hals, steifer gerader Stabschwanz mit Federfahne.
- Federkleid feather_coat (Rumpf, Hals, Oberschenkel), Federflügel-Arme style="wingarm",
  Beine style="raptor" (2 Bodenzehen + angehobene Sichelkralle).
Sandbraun mit dunklen Streifen. Hybride bauen weiter auf der alten Fassung (dinos/_v1/Velociraptor.py) auf.
"""
from lib import *

V1 = load_frozen("Velociraptor")
HYBRID_RECIPE = V1.RECIPE          # load_recipe("Velociraptor") liefert diese Fassung (Hybride bleiben gleich)

PAL = palette(
    (0.80, 0.68, 0.48),
    light=(0.92, 0.82, 0.62),
    dark=(0.45, 0.30, 0.18),
    darker=(0.25, 0.16, 0.10),
    belly=(0.96, 0.90, 0.76),
    mouth=(0.86, 0.40, 0.42),
    eye=(0.98, 0.78, 0.12),
)


def tail_fan(d):
    """Federfahne am steifen Schwanz: Paare schmaler Federplatten seitlich, zur Spitze hin länger + Endfeder."""
    for k, u in enumerate((0.08, 0.24, 0.4)):
        q = along(d, "tail", u)
        for side, s in SIDES:
            base = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.4, 0)))
            ln = 0.62 - 0.1 * k
            d.beam(f"tfan{side}{k}", base, vadd(base, R(q["a"], (-ln * 0.75, s * ln * 0.65, 0.03))), 0.16, 0.035,
                   "gl" if k % 2 == 0 else "gd", q["joint"])
    q = along(d, "tail", 0.0)
    tip = d.anchors["tail_tip"]
    d.beam("tfanend", tip, vadd(tip, R(q["a"], (-0.55, 0, 0.02))), 0.2, 0.035, "gd", d.spine.last_tail_joint)


RECIPE = dict(
    id="Velociraptor", plan="Raptor", base_scale=0.85,
    palette=PAL,
    spine=spine_preset("raptor"),
    head=C(raptor_skull, scale=0.56, snout=1.05, jaw_open=14, tilt=2, cheek_feathers=True),
    limbs=[
        C(arms, style="wingarm", length=1.1, thick=0.8, feathers=6),
        C(biped_legs, style="raptor", stride=(18, -10), scale=0.8, thick=0.85, foot="claw", toes=3),
    ],
    features=[
        C(feather_coat, regions=("body", "neck", "thigh"), n=3, n_neck=2, n_thigh=3, rows=(62.0,),
          length=0.36, width=0.4),
        C(feather_crest, n=3, length=0.4, width=0.1),
    ],
    extras=[tail_fan],
)


def build():
    return assemble(RECIPE)

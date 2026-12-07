"""Coelophysis – Archetyp "basal" (Referenz für frühe Theropoden: Liliensternus, Herrerasaurus, Eoraptor,
Staurikosaurus, Compsognathus; mit Kamm: Dilophosaurus "double", Cryolophosaurus "fan", Monolophosaurus
"ridge", Guanlong "helmet"). Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf basal_skull: leicht und spitz, Oberkiefer mit Knick und zahnloser Lücke (subnarial notch), die
  Zwischenkiefer-Spitze hängt tiefer und läuft als Pyramide spitz aus.
- Körper spine_preset("basal"): sehr schlank, langer dünner S-Hals, peitschenlanger Schwanz.
- Arme style="grasp3" (zarte Greifhand mit 3 Fingern), Beine style="runner" (lange dünne Läuferbeine).
Blaugrau mit dunklen Streifen. Hybride bauen weiter auf der alten Fassung (dinos/_v1/Coelophysis.py) auf.
"""
from lib import *

V1 = load_frozen("Coelophysis")
HYBRID_RECIPE = V1.RECIPE          # load_recipe("Coelophysis") liefert diese Fassung (Hybride bleiben gleich)

PAL = palette(
    (0.42, 0.62, 0.68),
    light=(0.60, 0.80, 0.84),
    dark=(0.26, 0.44, 0.52),
    darker=(0.14, 0.26, 0.34),
    belly=(0.94, 0.92, 0.82),
    mouth=(0.88, 0.45, 0.50),
    eye=(0.95, 0.82, 0.15),
)


def whip_bands(d):
    """Dunkle Ringe auf dem Peitschenschwanz und am Hals (macht die Länge lesbar)."""
    for k, (kind, u) in enumerate((("tail", 0.12), ("tail", 0.3), ("tail", 0.48), ("tail", 0.66), ("neck", 0.5))):
        q = along(d, kind, u)
        d.box(f"ring{k}", (0.1, q["w"] + 0.025, q["h"] + 0.025), (0, 0, 0), "gdd", q["joint"],
              frame=Frame(q["pos"], pitch(q["a"])), lod=LOD_CORE if k % 2 == 0 else LOD_DETAIL)


RECIPE = dict(
    id="Coelophysis", plan="Raptor", base_scale=0.9,
    palette=PAL,
    spine=spine_preset("basal"),
    head=C(basal_skull, scale=0.52, snout=1.12, jaw_open=12, tilt=-4),
    limbs=[
        C(arms, style="grasp3", length=0.8, thick=0.6, claw_len=0.9),
        C(biped_legs, style="runner", stride=(20, -10), scale=0.8, thick=0.7, foot="claw", toes=3, dew=False),
    ],
    features=[],
    extras=[whip_bands],
)


def build():
    return assemble(RECIPE)

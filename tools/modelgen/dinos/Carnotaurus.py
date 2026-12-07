"""Carnotaurus – Archetyp "abeli" (Referenz für Abelisaurier und Ceratosaurier: Majungasaurus mit
horns="dome", Ceratosaurus mit horns="nose"). Bauplan Raptor.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf abeli_skull(horns="bull"): sehr kurzer, hoher Stierschädel mit stumpf-runder Nase (Keile oben und
  unten), rauer Höcker-Schädel, kleines tief liegendes Auge, kurzer Kiefer, dicke Stierhörner seitlich-aufwärts.
- Körper spine_preset("abeli"): langer tiefer Rumpf, sehr dicke Schwanzwurzel, kurzer dicker Hals;
  Reihen kegelförmiger Höckerschuppen an den Flanken (flank_knobs).
- Arme style="nub" (winzige Stummel mit 4 Fingerknubbeln), Beine style="runner" (lange Läuferbeine).
Karminrot mit dunklen Streifen. Hybride bauen weiter auf der alten Fassung (dinos/_v1/Carnotaurus.py) auf.
"""
from lib import *

V1 = load_frozen("Carnotaurus")
HYBRID_RECIPE = V1.RECIPE          # load_recipe("Carnotaurus") liefert diese Fassung (Hybride bleiben gleich)
flank_knobs = V1.flank_knobs       # Höckerschuppen-Reihen (Flanken + Schwanzwurzel), unverändert übernommen

PAL = palette(
    (0.70, 0.20, 0.18),
    light=(0.90, 0.40, 0.32),
    dark=(0.36, 0.08, 0.10),
    darker=(0.16, 0.05, 0.06),
    belly=(0.96, 0.84, 0.66),
    mouth=(0.86, 0.40, 0.42),
    eye=(1.0, 0.82, 0.12),
)

RECIPE = dict(
    id="Carnotaurus", plan="Raptor",
    base_scale=1.1,            # Grösse: 1.1 = etwas grösser als der Rex-Massstab. Nur hier ändern.
    palette=PAL,
    spine=spine_preset("abeli"),
    head=C(abeli_skull, scale=1.0, jaw_open=18, tilt=4, horns="bull", horn_len=1.05),
    limbs=[
        C(arms, style="nub", length=1.0, thick=0.9, claws=4),
        C(biped_legs, style="runner", stride=(24, -14), scale=1.02, thick=1.08, foot="claw", toes=3, dew=False),
    ],
    features=[
        C(spots, kinds=("body", "tail", "neck"), n=6, size=0.17, role="gd", seed=21, lod=LOD_DETAIL),
    ],
    extras=[flank_knobs],
)


def build():
    return assemble(RECIPE)

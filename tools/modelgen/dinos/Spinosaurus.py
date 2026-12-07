"""Spinosaurus – Archetyp "spino" (Referenz für Spinosaurier: Baryonyx, Suchomimus). Bauplan BigTheropod.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf spino_skull: lange schmale Röhren-Schnauze in 2 Stufen, breite nach oben gebogene Rosette mit
  Fangzähnen, Nasenlöcher weit hinten, Stirnkamm, gerade verzahnte Kegelzähne.
- Körper spine_preset("spino"): langer Hals, tief liegender Rumpf mit gerundetem Fassbauch (profile="round"),
  hoher Paddelschwanz mit Flossensaum; riesiges Rückensegel.
- Arme style="thumbclaw" (lang, kräftig, riesige Daumenkralle), Beine style="stubby" (kurz, Paddelfuss).
Hybride bauen weiter auf der alten Fassung (dinos/_v1/Spinosaurus.py) auf: HYBRID_RECIPE, snout_crest.
"""
from lib import *

V1 = load_frozen("Spinosaurus")
HYBRID_RECIPE = V1.RECIPE          # load_recipe("Spinosaurus") liefert diese Fassung (Hybride bleiben gleich)
snout_crest = V1.snout_crest       # von Hybriden benutzt (SP.snout_crest)

PAL = palette(
    (0.24, 0.58, 0.62),            # g  Türkis
    light=(0.93, 0.62, 0.25),      # gl Segel/Muskelflächen: warmes Orange
    dark=(0.78, 0.28, 0.16),       # gd Streifen/Segel: Rot-Orange
    darker=(0.10, 0.21, 0.27),
    belly=(0.95, 0.90, 0.72),
    mouth=(0.80, 0.38, 0.42),
    eye=(0.98, 0.78, 0.12),
)

RECIPE = dict(
    id="Spinosaurus",
    plan="BigTheropod",
    base_scale=1.25,           # Grösse: deutlich grösser als der Rex (grösster Raubsaurier). Nur hier ändern.
    palette=PAL,
    spine=spine_preset("spino", stripes_on=("body",)),   # Schwanz ohne Querstreifen (Flossensaum genügt)
    head=C(spino_skull, scale=1.0, snout=1.08, jaw_open=16, tilt=-4),
    limbs=[
        C(arms, style="thumbclaw", length=1.55, thick=1.5, claw_len=1.2),
        C(biped_legs, style="stubby", stride=(18, -10), foot="claw", toes=3, dew=False, thick=1.2, scale=0.98),
    ],
    features=[
        C(sail, kinds=("tail", "body"), u_from=0.42, u_to=1.0, height=2.7, n=9, profile="arc", role="gd",
          role2="gl", spine_role="gdd", edge_role="gdd"),
        C(sail, kinds=("tail",), u_from=0.05, u_to=0.7, height=0.55, n=4, profile="fin", role="gd",
          role2="gd", spine_role="gdd", edge_role="gdd", stripes=False),
    ],
)


def build():
    return assemble(RECIPE)

"""Torvosaurus – Archetyp "megalo" (Referenz für Megalosaurier: Megalosaurus). Bauplan BigTheropod.

Aufbau (docs/modelle.md, Abschnitt 14):
- Kopf megalo_skull: mittellang, vorne tiefer als hinten (Oberseite steigt als Keil zur hohen Schnauzenspitze,
  Zahnreihe fällt als Keil nach vorne ab), überhängende Zwischenkiefer-Spitze mit Hakenzähnen,
  Tränenbein-Buckel, schlanker Unterkiefer mit Kinn-Keil.
- Körper spine_preset("megalo"): hohe Hüfte mit Buckel (profile="hump"), Rumpf fällt nach vorne ab, kurzer
  sehr dicker Hals; doppelte Reihe dunkler Schuppenplatten (osteoderms).
- Arme style="thumbclaw" (kurz und dick, riesige Daumenkralle), Beine style="pillar".
Moosgrün mit dunklen Schuppenplatten. Hybride bauen weiter auf der alten Fassung (dinos/_v1/Torvosaurus.py) auf.
"""
from lib import *

V1 = load_frozen("Torvosaurus")
HYBRID_RECIPE = V1.RECIPE          # load_recipe("Torvosaurus") liefert diese Fassung (Hybride bleiben gleich)

PAL = palette(
    (0.40, 0.48, 0.30),            # g  Moosgrün
    light=(0.56, 0.62, 0.42),
    dark=(0.22, 0.29, 0.18),
    darker=(0.09, 0.13, 0.09),
    belly=(0.82, 0.76, 0.56),
    mouth=(0.76, 0.33, 0.34),
    eye=(0.98, 0.45, 0.10),
)


def megalo_plates(d):
    """Doppelreihe niedriger Schuppenplatten mit Höcker vom Nacken bis zur Schwanzmitte (spart den Buckel aus)."""
    for i in range(8):
        u = 0.42 + 0.56 * i / 7
        q = along(d, ("tail", "body", "neck"), u)
        sz = 0.2 + 0.14 * min(1.0, q["w"] / 1.3)
        for side, s in SIDES:
            pos = vadd(q["pos"], R(q["a"], (0, s * q["w"] * 0.32, q["h"] / 2)))
            fr = Frame(pos, rot(pitch(q["a"]), roll(-22 * s)))
            d.box(f"osd{i}{side}", (sz * 1.2, sz, 0.1), (0, 0, 0.03), "gdd", q["joint"], frame=fr, lod=LOD_DETAIL)
            d.add(f"osk{i}{side}", "pyramid", (sz * 0.8, sz * 0.7, sz * 0.55), fr.p((0, 0, 0.08 + sz * 0.27)), fr.r,
                  "gd", q["joint"])


RECIPE = dict(
    id="Torvosaurus",
    plan="BigTheropod",
    base_scale=1.08,           # Grösse: nur hier ändern
    palette=PAL,
    spine=spine_preset("megalo"),
    head=C(megalo_skull, scale=1.1, snout=1.05, tilt=-4, jaw_open=18, tooth_len=1.1),
    limbs=[
        C(arms, style="thumbclaw", length=0.75, thick=1.7, claw_len=1.1),
        C(biped_legs, style="pillar", stride=(20, -12), foot="claw", toes=3, dew=True, thick=1.08, scale=1.15,
          foot_len=1.1),
    ],
    features=[],
    extras=[megalo_plates],
)


def build():
    return assemble(RECIPE)

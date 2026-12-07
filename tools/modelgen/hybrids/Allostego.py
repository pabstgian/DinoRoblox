"""Allostego = Allosaurus + Stegosaurus. Allosaurus-Körper, -Kopf mit Augenhörnern, lange Krallenarme und Beine,
aber über Nacken, Rücken und Schwanz stehen die grossen versetzten Rückenplatten des Stegosaurus und am
Schwanzende sitzt der Stachel-Thagomizer. Farben: feuriges Rot-Orange mit grünen Platten und Goldspitzen.
Bauplan BigTheropod."""
from lib import *

A = load_recipe("Allosaurus")
B = load_recipe("Stegosaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.35, take_from_a=("g", "gl", "b", "bd", "p", "pd", "am"),
                   take_from_b=("gd",))
PAL["gd"] = (0.48, 0.60, 0.34)        # Stego-Grün: Platten + Streifen
PAL["gdd"] = (0.24, 0.20, 0.10)

RECIPE = hybrid(
    A, B, id="Allostego", plan="BigTheropod",
    head="a", spine="a", limbs="a",
    features=[],
    palette=PAL,
    spine_kw=dict(stripes_on=("tail",), scales_on=(), top_stripe=False),
    extras=list(A["extras"]),
)
RECIPE["features"] = [
    C(back_plates, n=8, kinds=("tail", "body", "neck"), u_from=0.2, u_to=0.93, height=1.55, peak=0.55,
      parts=3, lean=6, min_h=0.3, role="gd", tip_role="gl", vein_role="gdd"),
    C(tail_spikes, pairs=2, length=1.0, base=0.12, u_from=0.03, u_to=0.14, out=28, back=30, role="w"),
]


def build():
    return assemble(RECIPE)

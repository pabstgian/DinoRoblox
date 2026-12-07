"""Guanloraptor – Hybrid aus Guanlong und Velociraptor (Stärke: Kombo-Muster leichter zu treffen).
Schlanker Guanlong-Körper mit der hohen, hauchdünnen Krone auf dem langen Kopf, dazu Velociraptor-Beine mit
grosser Sichelkralle, lange Federarme und Federfächer am Schwanz. Korallenrot mit sandfarbenen Federn und
Streifenmuster. Bauplan Raptor.
"""
from lib import *

A = load_recipe("Guanlong")
B = load_recipe("Velociraptor")

PAL = palette(
    (0.90, 0.50, 0.38),            # g  Guanlong-Koralle
    light=(0.98, 0.84, 0.64),      # gl Velo-Sand
    dark=(0.58, 0.20, 0.16),       # gd Ziegelrot: Streifen, Krone
    darker=(0.26, 0.11, 0.09),
    belly=(0.99, 0.93, 0.80),
    mouth=(0.84, 0.36, 0.42),
    eye=(0.98, 0.86, 0.18),
)

def crown(d):
    """Hohe, hauchdünne Krone (Guanlong, überhöht): wächst von der Nase bis hinter den Schädel, in der Mitte am
    höchsten, mit hellen Zacken obenauf."""
    hk = d.head
    cols = ((0.30, 0.5), (0.50, 0.82), (0.70, 1.1), (0.90, 1.28), (1.10, 1.2), (1.30, 0.92), (1.50, 0.56))
    for k, (x, h) in enumerate(cols):
        hk.box(f"gcr{k}", (0.19, 0.07, h), (x, 0, 0.44 + h / 2), "gd", stretch=False)
        hk.box(f"gcrt{k}", (0.12, 0.085, 0.1), (x - 0.03, 0, 0.44 + h + 0.04), "gl", stretch=False)
    hk.box("gcrbase", (1.4, 0.12, 0.06), (0.9, 0, 0.44), "gdd", stretch=False, lod=LOD_DETAIL)


RECIPE = hybrid(
    A, B, id="Guanloraptor", plan="Raptor", head="a", spine="a", limbs="a",
    features=[
        C(feathers, region="arms", n=4, length=0.55, width=0.2, role="gl", role2="gd"),
        C(feathers, region="tail", u_from=0.0, u_to=0.5, n=4, length=0.6, width=0.16, spread=25, lift=5),
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=2, length=0.3, width=0.12, sides=False, top=True),
    ],
    palette=PAL,
    spine_kw=dict(scales_on=()),
    extras=[crown],
)
# Beine vom Velociraptor (Sichelkralle, lange Mittelfüsse), Arme vom Guanlong
RECIPE["limbs"] = [A["limbs"][0], B["limbs"][1]]
RECIPE["base_scale"] = 0.9


def build():
    return assemble(RECIPE)

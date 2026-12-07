"""Pachyrex – Hybrid aus Pachycephalosaurus und Tyrannosaurus rex (Stärke: Kopfstoss plus Biss).
Rex-Körper, -Beine und gezahnter Rex-Schädel (BigTheropod), gekrönt von der hohen, hellen Knochenkuppel des
Pachycephalosaurus mit dunklem Kranz, Knubbelrand und Stachelschelf hinten. Grüner Körper, cremefarbene Kuppel.
"""
import re
from lib import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Pachycephalosaurus")

PAL = palette(
    (0.42, 0.56, 0.40),            # g  Rex-Grün, leicht erdig
    light=(0.93, 0.84, 0.66),      # gl Pachy-Creme: Kuppel + Muskelflächen
    dark=(0.40, 0.30, 0.20),       # gd Braun: Kuppelkranz, Streifen
    darker=(0.22, 0.17, 0.12),     # gdd Knubbel
    belly=(0.95, 0.88, 0.72),
    eye=(0.92, 0.30, 0.15),        # am Pachy-Rot
)


def dome(d):
    """Hohe Knochenkuppel über dem Rex-Schädel: 4 Schichten, dunkler Kranz, Knubbelrand, Schelf mit Stacheln."""
    hk = d.head
    sc, j = hk.scale, hk.joint
    hk.box("pdome0", (1.0, 0.86, 0.2), (0.38, 0, 0.75), "gl", stretch=False)
    hk.box("pdome1", (0.8, 0.7, 0.18), (0.38, 0, 0.93), "gl", stretch=False)
    hk.box("pdome2", (0.58, 0.5, 0.14), (0.38, 0, 1.09), "gl", stretch=False)
    hk.box("pdome3", (0.32, 0.28, 0.08), (0.38, 0, 1.2), "gl", stretch=False)
    hk.box("pring", (1.06, 0.92, 0.06), (0.38, 0, 0.64), "gd", stretch=False)
    hk.box("pstripe", (0.06, 0.74, 0.05), (0.38, 0, 1.0), "gd", stretch=False, lod=LOD_DETAIL)
    # Knochenschelf hinten mit kurzen Stacheln
    hk.box("pshelf", (0.24, 0.94, 0.16), (-0.18, 0, 0.62), "gd", stretch=False)
    for k, y in enumerate((-0.4, -0.13, 0.13, 0.4)):
        d.spike(f"pshspk{k}", 0.1 * sc, (0.3 - 0.06 * abs(y)) * sc, hk.p((-0.3, y, 0.68), stretch=False),
                hk.dir((-0.8, y * 1.2, 0.45)), "gdd", j)
    # Knubbelrand der Kuppel (nach aussen)
    for sd, s in SIDES:
        for k, x in enumerate((0.0, 0.38, 0.72)):
            hk.pyramid(f"prim{sd}{k}", (0.11, 0.11, 0.13), (x, 0.52 * s, 0.76), "gdd", stretch=False,
                       rot_=roll(-70 * s))


def lite(d):
    """Rex-Details: nur Körper und Wangenhöcker behalten (Platz für die Kuppel)."""
    d.remove(lambda p: re.match(r"(bumpPO|bumpN|nrid|jscaleK[LR]|sscaleF|mscaleS|bumpJt)", p.name))


RECIPE = hybrid(
    A, B, id="Pachyrex", plan="BigTheropod", head="a", spine="a", limbs="a",
    features=[],
    palette=PAL,
    head_kw=dict(brow_horns=None, bumps=0, tilt=-8),
    spine_kw=dict(scales_on=()),
    extras=A["extras"] + [lite, dome],
)


def build():
    return assemble(RECIPE)

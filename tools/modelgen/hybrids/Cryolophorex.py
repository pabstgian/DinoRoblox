"""Cryolophorex – Hybrid aus Cryolophosaurus und Tyrannosaurus rex (Stärke: Eis-Element, verlangsamt).
Wuchtiger Rex-Körper, -Kopf und -Beine (BigTheropod) in Eisblau, dazu der breite orange Fächerkamm des
Cryolophosaurus quer über den Augen und eine Reihe weisser Frost-Kristalle statt der Rückenschuppen.
"""
import re
from lib import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Cryolophosaurus")

PAL = palette(
    (0.20, 0.38, 0.62),            # g  Gletscher-Blau
    light=(0.42, 0.64, 0.86),      # gl Eis-Hell
    dark=(0.98, 0.52, 0.12),       # gd Cryo-Orange: Fächerkamm + Streifen
    darker=(0.08, 0.15, 0.30),     # gdd tiefes Nachtblau
    belly=(0.90, 0.96, 1.0),       # b  Eisweiss: Bauch + Kristalle + Kammzacken
    eye=(0.55, 0.92, 1.0),         # am Eis-Cyan
    mouth=(0.80, 0.40, 0.52),
)


def lite(d):
    """Rex-Kopfschmuck weg (der Fächerkamm sitzt dort), Körper-Muskeln bleiben."""
    d.remove(lambda p: re.match(r"(bumpPO|bumpN|nrid|jscaleK[LR]|sscaleF|mscaleS)", p.name))


RECIPE = hybrid(
    A, B, id="Cryolophorex", plan="BigTheropod", head="a", spine="a", limbs="a",
    features=[],
    palette=PAL,
    head_kw=dict(brow_horns=None, bumps=0),
    spine_kw=dict(scale_shape="pyramid", scale_size=1.9, roles=dict(scale="b")),
    extras=A["extras"] + B["extras"] + [lite],
)


def build():
    return assemble(RECIPE)

"""Gigatops – Hybrid aus Giganotosaurus und Triceratops (Stärke: Riesen-Hornangriff).
Der riesige Giganotosaurus-Körper (BigTheropod, hochbeinig, langer Zackenkamm auf Rücken und Schwanz) mit dem
Waffenkopf des Triceratops: zwei lange Stirnhörner, Nasenhorn und ein gewaltiges Nackenschild mit Randzacken.
Stahlblauer Körper, ockerfarbenes Schild und Hornstreifen. Gross (Riese), darum die Grössenwarnung.
"""
from lib import *

A = load_recipe("Giganotosaurus")
B = load_recipe("Triceratops")

PAL = palette(
    (0.42, 0.50, 0.62),            # g  Schiefer-Stahlblau
    light=(0.86, 0.68, 0.44),      # gl Triceratops-Ocker: Schild-Innenfeld, Muskelflächen
    dark=(0.62, 0.42, 0.26),       # gd Ocker-Braun: Streifen, Schildtupfer
    darker=(0.14, 0.12, 0.16),     # gdd fast schwarz: Zacken, Hornbasis
    belly=(0.90, 0.86, 0.78),
    mouth=(0.78, 0.30, 0.36),
    eye=(0.98, 0.52, 0.10),
)

RECIPE = hybrid(
    A, B, id="Gigatops", plan="BigTheropod", head="a", spine="a", limbs="a",
    features=[
        C(horns, where="brow", length=1.2, base=0.2, segs=3, up=24, out=12, curve=-7, role="b", tip_role="w"),
        C(horns, where="nose", length=0.36, base=0.16, segs=2, up=70, out=0, curve=-10),
        C(frill, width=1.9, height=1.5, tilt=62, curve=9, rows=5, rim=9, role="gd", inner_role="gl",
          rim_role="gdd", spot_role="gl"),
    ],
    palette=PAL,
    head_kw=dict(scale=1.05, snout=1.3),
    spine_kw=dict(scales_on=("tail", "body"), muscles_on=(), scale_size=1.3),
)
RECIPE["base_scale"] = 1.2


def build():
    return assemble(RECIPE)

"""Carnotops – Hybrid aus Carnotaurus und Triceratops (Stärke: erster Treffer doppelt).
Der karminrote Carnotaurus-Läufer (kurzer hoher Stierschädel, Stummelarme, Höckerschuppen an den Flanken) mit
zwei Hornpaaren: die dicken Stierhörner seitlich und die langen Triceratops-Stirnhörner, dazu Nasenhorn und
ein Nackenschild mit goldenem Innenfeld. Bauplan Raptor.
"""
from lib import *

A = load_recipe("Carnotaurus")
B = load_recipe("Triceratops")

PAL = palette(
    (0.72, 0.22, 0.18),            # g  Karminrot
    light=(0.93, 0.74, 0.42),      # gl Triceratops-Gold: Schild-Innenfeld, Muskelflächen
    dark=(0.40, 0.10, 0.10),
    darker=(0.18, 0.06, 0.06),
    belly=(0.96, 0.84, 0.66),
    mouth=(0.86, 0.40, 0.42),
    eye=(1.0, 0.82, 0.12),
)

RECIPE = hybrid(
    A, B, id="Carnotops", plan="Raptor", head="a", spine="a", limbs="a",
    features=[
        C(horns, where="brow", length=0.95, base=0.13, segs=2, up=30, out=4, curve=-7, role="b", tip_role="w"),
        C(horns, where="nose", length=0.28, base=0.12, segs=2, up=72, out=0, curve=-10),
        C(frill, width=1.5, height=1.05, tilt=60, curve=9, rows=4, rim=9, role="g", inner_role="gl",
          rim_role="gdd", spot_role="gd"),
    ],
    palette=PAL,
    head_kw=dict(scale=0.9),
    extras=A["extras"],
)


def build():
    return assemble(RECIPE)

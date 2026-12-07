"""Stegorex – Hybrid aus Stegosaurus und Tyrannosaurus rex (Stärke: Rückschaden).
Rex-Körper, -Kopf und -Beine (BigTheropod) mit der Rückenreihe grosser orangefarbener Stegosaurus-Platten vom
Nacken bis zur Schwanzwurzel und einem Thagomizer aus vier Stacheln. Oliv-grüne Haut, orange Platten und Streifen.
"""
import re
from lib import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Stegosaurus")

PAL = palette(
    (0.46, 0.62, 0.40),            # g  Oliv-Grün (Rex-Grün + Stego-Oliv)
    light=(0.60, 0.76, 0.50),
    dark=(0.88, 0.46, 0.16),       # gd Stego-Orange: Platten + Streifen
    darker=(0.40, 0.19, 0.11),     # gdd dunkles Braun: Plattenspitzen, Augenhöhle
    belly=(0.93, 0.88, 0.70),
    eye=(0.98, 0.74, 0.18),
)


def lite(d):
    """Rex-Details etwas sparsamer, damit Platz für die Platten bleibt (Teilegrenze 250)."""
    d.remove(lambda p: re.match(r"(sscaleF|mscaleS|jscaleK[LR]|nridL|bumpN\d|bumpPOt|bumpJt)", p.name))


RECIPE = hybrid(
    A, B, id="Stegorex", plan="BigTheropod", head="a", spine="a", limbs="a",
    features=[
        C(back_plates, n=7, kinds=("tail", "body", "neck"), u_from=0.34, u_to=0.9, height=2.1, peak=0.6, parts=3,
          lean=5, min_h=0.45, tip_role="gdd", vein_role="gl", role="gd", offset=0.1),
        C(tail_spikes, pairs=2, length=1.0, base=0.13, u_from=0.03, u_to=0.14, out=40, back=30),
    ],
    palette=PAL, spine_kw=dict(scales_on=()),
    extras=A["extras"] + [lite],
)


def build():
    return assemble(RECIPE)

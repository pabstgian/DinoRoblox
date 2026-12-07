"""Daspletogorgo – Hybrid aus Daspletosaurus und Gorgosaurus (Stärke: Chance auf Doppelbiss).
Gorgosaurus-Läuferkörper (lange Stelzenbeine, hoch getragener Schwanz, S-Hals mit Zebrastreifen) trägt den
tiefen Kastenschädel des Daspletosaurus mit rauen Knubbeln, kräftigem Kinn, Stierwamme und langen Armen.
Dazu die dreieckigen Augenhörner und der orange Nasenkamm des Gorgosaurus sowie ein zweiter Zahnreihen-Zacken
(Doppelbiss) am Kinn. Grün mit schwarzen Zebrastreifen, orangem Kamm.
"""
import re
from lib import *

A = load_recipe("Daspletosaurus")
B = load_recipe("Gorgosaurus")

PAL = palette(
    (0.42, 0.66, 0.40),            # g  Grün zwischen Petrol und Limette
    light=(0.62, 0.80, 0.48),
    dark=(0.12, 0.20, 0.12),       # gd Zebra-Schwarzgrün
    darker=(0.28, 0.17, 0.10),     # gdd Hornbraun
    belly=(0.96, 0.90, 0.70),
    belly_dark=(0.80, 0.66, 0.42), # bd Knochen-Knubbel (Ocker)
    mouth=(0.80, 0.34, 0.38),
    eye=(0.98, 0.46, 0.10),        # am Orange: Auge + Nasenkamm
)


def lite(d):
    """Etwas weniger Kleinteile im Gesicht (Teilegrenze)."""
    d.remove(lambda p: re.match(r"(ck[LR]\d|jk[LR]\d|pobc[LR]|scar[LR]1|zleg)", p.name))


def double_bite(d):
    """Zweite, innere Zahnreihe: grosse Fangzähne vorne im Ober- und Unterkiefer (Doppelbiss)."""
    hk = d.head
    for k, y in enumerate((-0.14, 0.14)):
        tooth(hk, f"dbu{k}", 1.6, y, -0.06, 0.3, 0.075, True, 4 * (1 - 2 * k))
        tooth(hk, f"dbl{k}", 1.52, y * 1.1, 0.0, 0.26, 0.07, False, 6 * (1 - 2 * k), jaw=True)


RECIPE = hybrid(
    A, B, id="Daspletogorgo", plan="BigTheropod", head="a", spine="b", limbs="b",
    features=[],
    palette=PAL,
    head_kw=dict(scale=0.98, snout=0.95, width=1.0, height=1.3, tilt=-4),
    spine_kw=dict(scales_on=(), muscles_on=()),
    extras=A["extras"] + B["extras"] + [lite, double_bite],
)
# Arme vom Daspletosaurus (länger), Beine vom Gorgosaurus (Stelzen)
RECIPE["limbs"] = [A["limbs"][0], B["limbs"][1]]
RECIPE["base_scale"] = 1.0


def build():
    return assemble(RECIPE)

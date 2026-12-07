"""Euoplorex = Euoplocephalus + Tyrannosaurus rex. Rex-Körper, -Beine und Zahn-Kopf, aber der Schädel trägt
den Panzerhelm des Euoplocephalus (Augenlid-Platten, Schädelplatte, Seitenhörner) und am Schwanz sitzt die
grosse Knochenkeule; Knubbel-Platten in dichten Reihen auf dem Rücken. Farben: Rex-Grün trifft Sand/Oliv.
Bauplan BigTheropod."""
from lib import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Euoplocephalus")
EUO = load_module("Euoplocephalus")
REX = load_module("TyrannosaurusRex")

PAL = mix_palettes(A["palette"], B["palette"], 0.7, take_from_b=("gd", "gdd", "am", "bd"))

RECIPE = hybrid(
    A, B, id="Euoplorex", plan="BigTheropod",
    head="a", spine="a", limbs="a",
    features=["b:club_tail", "b:horns"],
    palette=PAL,
    spine_kw=dict(stripes_on=("tail",), scales_on=(), top_stripe=False),
    head_kw=dict(brow_horns=None, bumps=0),
)


def rex_light(d):
    """Rex-Details ohne Teile, die der Panzer ersetzt."""
    REX.rex_details(d)
    d.remove(lambda p: p.name.startswith(("sscaleF", "mscaleS", "bumpN", "jscaleKb", "nridL", "bumpPO")))


def armor_rows(d):
    EUO.studs(d, n=6, size=0.34, rows=(0.0, 0.34))


RECIPE["extras"] = [rex_light, EUO.skull_armor, armor_rows]


def build():
    return assemble(RECIPE)

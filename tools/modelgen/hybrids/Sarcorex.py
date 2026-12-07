"""Sarcorex = Sarcosuchus + Tyrannosaurus rex. Rex-Körper auf zwei Beinen mit Winzig-Ärmchen, aber der Kopf ist
die lange Krokodilsschnauze mit rundem Knubbel (Bulla) und Augen oben auf dem Schädel; über Rücken und Schwanz laufen
die Knochenschilde des Sarcosuchus. Sumpfgrün-Rex-Mischung. Bauplan BigTheropod."""
from lib import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Sarcosuchus")
SARCO = load_module("Sarcosuchus")
REX = load_module("TyrannosaurusRex")

PAL = mix_palettes(A["palette"], B["palette"], 0.5, take_from_b=("gd", "gdd", "bd", "am"))

RECIPE = hybrid(
    A, B, id="Sarcorex", plan="BigTheropod",
    head="b", spine="a", limbs="a", features=[],
    palette=PAL,
    spine_kw=dict(stripes_on=("tail",), scales_on=(), top_stripe=False),
    head_kw=dict(scale=1.15, tilt=-4),
)


def rex_light(d):
    REX.rex_details(d)
    d.remove(lambda p: p.name.startswith(("sscaleF", "mscaleS", "bump", "jscale", "nridL")))


RECIPE["extras"] = [rex_light, SARCO.sarco_face, lambda d: SARCO.osteoderms(d, n=6, size=0.4)]


def build():
    return assemble(RECIPE)

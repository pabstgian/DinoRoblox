"""Albertoraptor = Albertosaurus + Utahraptor. Schlanker, hochbeiniger Albertosaurus-Läufer mit Peitschenschwanz und
niedrigem Schädel mit Brauenhörnchen (Bauplan BigTheropod), aber lange Federarme mit grossen Krallen und Sichelkrallen
an den Füssen vom Utahraptor. Flieder mit braun-orangen Streifen (Rudel-Jäger)."""
from lib import *
from hybrids._p1_tools import *

A = load_recipe("Albertosaurus")
B = load_recipe("Utahraptor")

PAL = mix_palettes(A["palette"], B["palette"], 0.5, take_from_b=("gd", "gdd", "am"))
PAL["gd"] = (0.80, 0.42, 0.14)

RECIPE = hybrid(
    A, B, id="Albertoraptor", plan="BigTheropod",
    head="a", spine="a", limbs="a",
    features=["b:*"],
    palette=PAL,
    head_kw=dict(brow_horns=True, bumps=2),
    extras=[extra(A, "long_skull"), diet(246)],
)
RECIPE["limbs"] = [(arms, dict(B["limbs"][0][1], length=1.05, thick=0.95)),
                   (biped_legs, dict(A["limbs"][1][1], sickle=True, dew=False))]


def build():
    return assemble(RECIPE)

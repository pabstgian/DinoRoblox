"""Therizorex = Therizinosaurus + Tyrannosaurus rex. Rex-Körper, -Kopf und -Beine (Bauplan BigTheropod), aber die
Ärmchen sind lange, gefiederte Arme mit je drei riesigen Sensenklauen (zwei Treffer pro Angriff); Federn an Hals,
Rücken, Schwanz und ein Schopf auf dem Kopf. Blaugrün mit cremefarbenen Federn."""
from lib import *
from hybrids._p1_tools import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Therizinosaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.5, take_from_b=("gd", "gdd", "bd"))
PAL["g"] = (0.30, 0.55, 0.45)
PAL["gl"] = (0.86, 0.83, 0.58)          # cremefarbene Federn und Muskelflächen
PAL["b"] = (0.93, 0.88, 0.70)

RECIPE = hybrid(
    A, B, id="Therizorex", plan="BigTheropod",
    head="a", spine="a", limbs="a",
    features=[C(feathers, region="tail", u_from=0.0, u_to=0.7, n=4, length=0.8, width=0.22, spread=28, lift=8),
              C(feathers, region="neck", u_from=0.05, u_to=0.95, n=3, length=0.4, width=0.16, sides=False, top=True),
              C(feathers, region="body", u_from=0.15, u_to=0.9, n=3, length=0.6, width=0.24, spread=50, lift=-15,
                role="gl", role2="gd"),
              C(feather_crest, n=3, length=0.5, width=0.14)],
    palette=PAL,
    head_kw=dict(jaw_open=20),
    extras=[extra(B, "scythe_claws"), rex_head_details(A, keep=("head",)), lowcut("fthb", "fthn", "ftht", "armf"), diet(246)],
)
arm_kw = dict(B["limbs"][0][1], shoulder=A["limbs"][0][1]["shoulder"], length=1.7, thick=1.25)
RECIPE["limbs"] = [(arms, arm_kw), A["limbs"][1]]


def build():
    return assemble(RECIPE)

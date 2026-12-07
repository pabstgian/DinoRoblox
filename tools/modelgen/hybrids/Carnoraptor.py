"""Carnoraptor = Carnotaurus + Velociraptor. Carnotaurus-Körper und kurzer hoher Stierschädel mit zwei dicken
Stierhörnern und Flankenhöckern (Bauplan Raptor), dazu vom Velociraptor Sichelkrallen an den Läuferbeinen, lange
Federarme, Federschwanz und Federschopf zwischen den Hörnern (greift immer zuerst an). Karminrot mit Sand."""
from lib import *
from hybrids._p1_tools import *

A = load_recipe("Carnotaurus")
B = load_recipe("Velociraptor")

PAL = mix_palettes(A["palette"], B["palette"], 0.3, take_from_b=("b", "bd"))
PAL["gl"] = (0.92, 0.66, 0.40)          # sandorange Federn und Muskelflächen
PAL["gd"] = (0.34, 0.10, 0.10)

RECIPE = hybrid(
    A, B, id="Carnoraptor", plan="Raptor",
    head="a", spine="a", limbs="a",
    features=["a:*", "b:feathers", "b:feather_crest"],
    palette=PAL,
    extras=[extra(A, "bull_horns"), extra(A, "flank_knobs"), lowcut("tknob", "knob"), diet(246)],
)
retune(RECIPE, feathers, only=lambda kw: kw["region"] == "tail", n=3, length=0.45, u_to=0.4)
arm_kw = dict(B["limbs"][0][1], thick=0.9, length=1.05)
leg_kw = dict(A["limbs"][1][1], sickle=True, claws=True)
RECIPE["limbs"] = [(arms, arm_kw), (biped_legs, leg_kw)]


def build():
    return assemble(RECIPE)

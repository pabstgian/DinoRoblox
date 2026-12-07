"""Styracorex = Styracosaurus + Tyrannosaurus rex. Rex-Körper, -Beine, -Arme und Zahn-Kopf, dazu das lange gerade
Nasenhorn und die Strahlenkrone aus sechs langen Stacheln des Styracosaurus um den Nacken. Farben: Rex-Grün mit
terrakottaorangem Kragen und cremefarbenen Hörnern. Bauplan BigTheropod."""
from lib import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Styracosaurus")
STY = load_module("Styracosaurus")
REX = load_module("TyrannosaurusRex")

PAL = mix_palettes(A["palette"], B["palette"], 0.2, take_from_b=("gd", "gdd", "gl", "am", "bd"))

RECIPE = hybrid(
    A, B, id="Styracorex", plan="BigTheropod",
    head="a", spine="a", limbs="a",
    features=["b:horns", "b:frill"],
    palette=PAL,
    spine_kw=dict(stripes_on=("tail",), scales_on=(), top_stripe=True),
    head_kw=dict(brow_horns=None, bumps=0, nose_ridge=False),
)
# Nasenhorn: lang und steil (Rex-Kopf ist schon gross -> etwas kürzer als beim Styracosaurus)
RECIPE["features"] = [
    (fn, dict(kw, length=1.5, base=0.19) if fn is horns and kw.get("where") == "nose" else kw)
    for fn, kw in RECIPE["features"]]
# Schild etwas niedriger, die Krone aus langen Stacheln steht davor
RECIPE["features"] = [(fn, dict(kw, width=1.5, height=0.8, rim=0, rows=3, role="gd", inner_role="gl",
                               spot_role="gdd") if fn is frill else kw)
                      for fn, kw in RECIPE["features"]]


def rex_light(d):
    REX.rex_details(d)
    d.remove(lambda p: p.name.startswith(("sscaleF", "mscaleS", "bumpN", "jscaleKb", "nridL", "bumpPOt")))


RECIPE["extras"] = [rex_light, lambda d: STY.crown_spikes(d, width=1.5, height=0.8, length=1.5, rows=3)]


def build():
    return assemble(RECIPE)

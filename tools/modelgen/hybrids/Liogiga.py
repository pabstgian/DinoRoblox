"""Liogiga = Liopleurodon + Giganotosaurus. Schlanke Spindel mit vier langen Flügel-Paddeln und Rautenflosse
(Liopleurodon), dazu der lange, schmale Giganotosaurus-Schädel mit gezackten Brauenkämmen und riesigen Zähnen
und der Zackenkamm aus spitzen Rückenschuppen. Farben: Stahlblau-Rücken, Pfirsich-Bauch. Bauplan MarineReptile."""
from lib import *

A = load_recipe("Liopleurodon")
B = load_recipe("Giganotosaurus")
LIO = load_module("Liopleurodon")
GIGA = load_module("Giganotosaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.7, take_from_a=("b", "bd", "p", "pd"),
                   take_from_b=("gd", "gdd", "gl", "am"))
PAL["g"] = mix(A["palette"]["g"], B["palette"]["g"], 0.8)

RECIPE = hybrid(
    A, B, id="Liogiga", plan="MarineReptile",
    head="b", spine="a", limbs="a", features=[],
    palette=PAL,
    spine_kw=dict(stripes_on=("tail", "body"), scales_on=("tail", "body"), scale_shape="pyramid", scale_size=1.6),
    head_kw=dict(scale=1.3, snout=1.4, width=0.7, height=0.95, tilt=2, jaw_open=24, tooth_len=1.15),
    base_scale=1.1,
)
RECIPE["extras"] = [LIO.flank_band, LIO.spindle, LIO.diamond_fin, GIGA.giga_skull]


def build():
    return assemble(RECIPE)

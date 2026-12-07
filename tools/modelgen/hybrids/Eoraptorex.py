"""Eoraptorex = Eoraptor + Tyrannosaurus rex. Kompakter Mini-Rex: Rex-Körper, Rex-Beine und Rex-Ärmchen (kleiner
skaliert) mit dem kürzeren Eoraptor-Kopf (grosse Augen, kleine Zähne, runde Schnauze), den Federbüscheln an Hals und
Schwanz und den hellen Rückentupfen des Eoraptor. Limettengrün mit dunkelgrünen Rex-Tönen. Plan BigTheropod."""
from lib import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Eoraptor")

PAL = palette(
    (0.62, 0.72, 0.34),                 # g  Eoraptor-Limette
    light=(0.82, 0.88, 0.48),
    dark=(0.24, 0.44, 0.30),            # gd Rex-Dunkelgrün (Streifen, Höcker)
    darker=(0.14, 0.28, 0.20),
    belly=(0.98, 0.94, 0.72),
    mouth=(0.82, 0.38, 0.45),
    eye=(0.35, 0.80, 0.95),             # Eoraptor-Türkis
)

back_dots = [e for e in B["extras"] if e.__name__ == "back_dots"]


def trim_flank(d):
    """Rex-Flankenband (Detailstreifen) weglassen: spart Teile, das Modell bleibt unter 250."""
    d.remove(lambda p: p.name.startswith("sscaleF"))

RECIPE = hybrid(
    A, B, id="Eoraptorex", plan="BigTheropod",
    head="b", spine="a", limbs="a",
    features=["b:feathers"],
    extras=A["extras"] + back_dots + [trim_flank],
    palette=PAL,
    base_scale=0.78,
    head_kw=dict(scale=0.85, snout=0.95, jaw_open=18, eye_size=1.4, tooth_len=0.9),
)


def build():
    return assemble(RECIPE)

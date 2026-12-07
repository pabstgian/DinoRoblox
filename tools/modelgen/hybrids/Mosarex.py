"""Mosarex = Mosasaurus + Tyrannosaurus rex. Langer Schlangenkörper mit Paddeln, Haischwanz-Flosse, Rückenstacheln
und heller Flankenbinde (Mosasaurus), aber mit dem wuchtigen Rex-Zahnkopf samt Augenbrauen-Höckern.
Farben: Petrol des Mosasaurus mit Rex-Grün am Kopf. Bauplan MarineReptile."""
from lib import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Mosasaurus")
MOSA = load_module("Mosasaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.45, take_from_b=("gd", "gdd", "b", "bd"))

RECIPE = hybrid(
    A, B, id="Mosarex", plan="MarineReptile",
    head="a", spine="b", limbs="b", features=["b:*"],
    palette=PAL,
    head_kw=dict(scale=1.45, tilt=0, jaw_open=22, bumps=3, brow_horns=None),
)


def rex_skull(d):
    hk = d.head
    for side, s in SIDES:
        hk.box(f"bumpPO{side}", (0.3, 0.2, 0.16), (0.42, 0.36 * s, 0.7), "gdd", stretch=False)
        hk.box(f"bumpJ{side}", (0.36, 0.1, 0.2), (0.16, 0.49 * s, 0.06), "gd", stretch=False)
        hk.box(f"jscaleK{side}", (0.9, 0.04, 0.07), (0.95, 0.335 * s, -0.22), "gdd", jaw=True, lod=LOD_DETAIL)
    hk.box("jscaleKeel", (1.2, 0.44, 0.1), (0.62, 0, -0.31), "g", jaw=True)


def trim(d):
    d.remove(lambda p: p.name.startswith("flb"))


RECIPE["extras"] = [MOSA.flank_band, rex_skull, trim]


def build():
    return assemble(RECIPE)

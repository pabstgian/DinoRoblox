"""Nodorex = Nodosaurus + Tyrannosaurus rex. Rex-Körper, -Kopf und -Beine, aber der Rücken ist ein
Panzer aus Querbändern (Nodosaurus) mit langen Schulterstacheln und Seitendornen, Schädel mit kleinen
Panzerhörnern; kein Keulenschwanz (Nodosaurier). Farben: Rex-Grün trifft Nodosaurus-Blaugrau/Creme.
Bauplan BigTheropod."""
from lib import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Nodosaurus")
NODO = load_module("Nodosaurus")
REX = load_module("TyrannosaurusRex")

PAL = mix_palettes(A["palette"], B["palette"], 0.5, take_from_b=("gd", "am", "bd"))
PAL["gdd"] = mix(A["palette"]["gdd"], B["palette"]["gdd"], 0.5)

RECIPE = hybrid(
    A, B, id="Nodorex", plan="BigTheropod",
    head="a", spine="a", limbs="a",
    features=["a:*", "b:shoulder_spikes", "b:horns"],
    head_kw=dict(brow_horns=True, bumps=2),
    palette=PAL,
    spine_kw=dict(stripes_on=("tail",), scales_on=(), top_stripe=False),
    extras=[],
)


def armor(d):
    NODO.bands(d, n=6, size=0.6, rows=(0.0, 0.34))
    for p in d.parts:
        if p.name.startswith("bnk"):
            p.lod = LOD_DETAIL


def rex_light(d):
    """Rex-Details ohne die Teile, die der Panzer ersetzt."""
    REX.rex_details(d)
    d.remove(lambda p: p.name.startswith(("sscaleF", "sscaleNk", "sscaleC", "mscaleS", "bumpN", "jscaleKb", "nridL")))


RECIPE["extras"] = [rex_light, armor]


def build():
    return assemble(RECIPE)

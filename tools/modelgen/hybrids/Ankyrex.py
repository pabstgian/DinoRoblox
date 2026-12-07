"""Ankyrex = Ankylosaurus + Tyrannosaurus rex. Rex-Körper, -Kopf und -Beine (Bauplan BigTheropod) mit dem Panzer des
Ankylosaurus: dicke Osteoderm-Platten mit Kegeln und Seitenstacheln von Nacken bis Schwanz, Keulenschwanz, Hörnchen
an Schädel und Wangen. Winzig-Ärmchen bleiben. Oliv-graue Haut, orange-braune Platten."""
from lib import *
from hybrids._p1_tools import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Ankylosaurus")
AK = mod("Ankylosaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.5, take_from_b=("gd", "gdd", "bd"))


def armor(d):
    """Panzer: weniger Positionen und 2 Reihen, damit der Rex-Rücken frei bleibt (Teilebudget)."""
    AK.osteoderm(d, n=6, size=0.5, rows=(0.0, 0.3), spike_len=0.62, plate_h=0.12)


RECIPE = hybrid(
    A, B, id="Ankyrex", plan="BigTheropod",
    head="a", spine="a", limbs="a",
    features=["b:club_tail", "b:horns"],
    palette=PAL,
    head_kw=dict(brow_horns=False, bumps=0, jaw_open=20),
    extras=[armor, lowcut("osk", "armk"), diet(246)],
)
retune(RECIPE, club_tail, size=0.78)
retune(RECIPE, horns, where="skull", length=0.55, up=15, out=60)
retune(RECIPE, horns, where="cheek", length=0.4, up=-25, out=65)


def build():
    return assemble(RECIPE)

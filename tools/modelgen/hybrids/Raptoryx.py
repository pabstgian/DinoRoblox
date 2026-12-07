"""Raptoryx = Velociraptor + Pteranodon. Velociraptor-Körper mit Sichelkrallen und Federschwanz (Bauplan Avian), aber
statt der Arme zwei grosse Flughaut-Flügel mit Knick und Fingerkrallen vom Pteranodon; Schädel mit langem Schnabel,
Nadelzähnen und dem Klingenkamm nach hinten. Sandfarben mit orangen Flügeln (fliegt, sehr schnell)."""
from lib import *
from hybrids._p1_tools import *

A = load_recipe("Velociraptor")
B = load_recipe("Pteranodon")
PT = mod("Pteranodon")

PAL = mix_palettes(A["palette"], B["palette"], 0.45, take_from_b=("gd", "gdd", "bd"))
PAL["gd"] = (0.80, 0.42, 0.22)            # Flügel, Streifen, Kamm: Pteranodon-Orange
PAL["gdd"] = (0.42, 0.20, 0.12)

RECIPE = dict(
    id="Raptoryx", plan="Avian", base_scale=1.0,
    palette=PAL,
    spine=dict(A["spine"]),
    head=C(PT.pteranodon_head, scale=0.62, beak_len=0.9, tilt=-8, jaw_open=12, crest_len=0.8, crest_h=0.85,
           crest_up=4, teeth=True),
    limbs=[
        C(PT.membrane_wings, span=3.9, wrist=0.4, chords=((0.0, 1.0), (0.4, 0.78), (0.75, 0.4), (1.0, 0.1)),
          sweep=8, sweep_out=20, dihedral=9, dihedral_out=4, panels=(3, 4), tip_spike=0.3,
          roles=dict(membrane="gd", membrane2="gd", vein="gdd", bone="g", edge="gdd", tip="gdd")),
        A["limbs"][1],
    ],
    features=[
        C(feathers, region="tail", u_from=0.0, u_to=0.4, n=3, length=0.45, width=0.15, spread=25, lift=5),
        C(feathers, region="neck", u_from=0.0, u_to=1.0, n=2, length=0.3, width=0.12, sides=False, top=True),
    ],
    extras=[diet(246)],
)


def build():
    return assemble(RECIPE)

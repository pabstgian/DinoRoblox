"""Acrospinus = Acrocanthosaurus + Spinosaurus. Acrocanthosaurus-Körper (Bauplan BigTheropod) mit dem dicken
Muskelkamm, aus dem hohe, dünne Dornfortsätze mit Segelhaut wachsen (Hochstachel-Echse), der Schädel mit
langer Krokodil-Schnauze, Rosette und den Tränenbein-Leisten. Ziegelrot mit türkisem Segel (Spezial lädt schneller)."""
from lib import *
from hybrids._p1_tools import *

A = load_recipe("Acrocanthosaurus")
B = load_recipe("Spinosaurus")
SP = mod("Spinosaurus")
AC = mod("Acrocanthosaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.35, take_from_a=("g", "gl", "gd", "gdd"))
PAL["gl"] = (0.30, 0.64, 0.68)          # Segel-Haut türkis (Spinosaurus-Ton, heller)
PAL["gd"] = (0.50, 0.19, 0.13)


def ridge(d):
    """Niedrigerer Muskelkamm (Mitte): die Dornfortsätze des Segels sitzen darauf."""
    AC.RIDGE = AC.RIDGE[2:-2]
    AC.muscle_ridge(d)


RECIPE = hybrid(
    A, B, id="Acrospinus", plan="BigTheropod",
    head="a", spine="a", limbs="a",
    features=["b:sail"],
    palette=PAL,
    head_kw=dict(snout=1.42, width=0.64, height=0.86, tilt=-4, jaw_open=16),
    extras=[ridge, extra(A, "allo_skull"), SP.snout_crest, diet(246)],
)
sails = [i for i, (f, kw) in enumerate(RECIPE["features"]) if f is sail]
RECIPE["features"][sails[0]][1].update(height=1.8, n=7, u_from=0.5, u_to=0.98, profile="peak", role="gl",
                                       role2="gl", spine_role="gd", edge_role="gd")
RECIPE["features"] = [RECIPE["features"][sails[0]]]


def build():
    return assemble(RECIPE)

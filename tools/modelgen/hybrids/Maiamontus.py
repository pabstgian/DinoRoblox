"""Maiamontus = Maiasaura + Edmontosaurus. Massiger Edmontosaurus-Körper (hoher Ruderschwanz, breiter Flachschnabel)
mit dem Stirnhöcker der Maiasaura; olivgrüne Haut mit malvenfarbenen Mutter-Flecken, dazu ein heller Brustfleck.
Plan Ornithopod (Körperbau Edmontosaurus)."""
from lib import *

A = load_recipe("Maiasaura")
B = load_recipe("Edmontosaurus")

PAL = palette(
    (0.60, 0.60, 0.34),                 # g  Edmontosaurus-Oliv
    light=(0.80, 0.62, 0.76),           # gl Maiasaura-Malve (Flecken, Muskelflächen)
    dark=(0.46, 0.30, 0.46),            # gd dunkle Malve (Edmontosaurus-Flecken, Streifen)
    darker=(0.25, 0.17, 0.24),
    belly=(0.97, 0.91, 0.78),
    belly_dark=(0.80, 0.70, 0.52),
    mouth=(0.84, 0.43, 0.46),
    eye=(0.55, 0.90, 0.45),             # Maiasaura-Grün
)


def heart_patch(d):
    """Heller 'Mutter'-Fleck an der Brust: gestufter Block (Herzform) unter der Schulter."""
    q = along(d, "body", 0.8)
    fr = Frame(q["pos"], pitch(q["a"]))
    for side, s in SIDES:
        d.box(f"hrt{side}", (0.42, 0.05, 0.3), (0.05, s * (q["w"] / 2 + 0.015), -q["h"] * 0.05), "b", "Body",
              frame=fr)
        d.box(f"hrtc{side}", (0.2, 0.06, 0.16), (0.05, s * (q["w"] / 2 + 0.02), -q["h"] * 0.05), "gl", "Body",
              frame=fr)


def nape_ridge(d):
    """Niedriger Nackenkamm aus Hautplatten (Edmontosaurus-Kamm) vom Kopf bis zur Schulter."""
    for k in range(5):
        q = along(d, ("neck", "body"), 0.55 + 0.09 * k)
        fr = Frame(q["pos"], pitch(q["a"]))
        h = 0.2 - 0.02 * k
        d.box(f"nrg{k}", (0.22, 0.1, h), (0, 0, q["h"] / 2 + h / 2 - 0.02), "gd", q["joint"], frame=fr)


RECIPE = hybrid(
    A, B, id="Maiamontus", plan="Ornithopod",
    head="b", spine="b", limbs="b",
    features=["a:*", "b:*"],
    extras=[e for e in A["extras"]] + [heart_patch, nape_ridge],
    palette=PAL,
    base_scale=1.05,
)
# Edmontosaurus-Flachschnabel, aber etwas höherer, runderer Kopf wie bei der Maiasaura
RECIPE["head"] = (RECIPE["head"][0], dict(RECIPE["head"][1], height=1.02, scale=0.8))


def build():
    return assemble(RECIPE)

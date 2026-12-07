"""Iguanorex = Iguanodon + Tyrannosaurus rex. Schlanker blauer Iguanodon-Körper (lange Arme mit Daumenstachel,
Rückenstacheln, Hufbeine), aber mit dem wuchtigen Zahn-Kopf des Rex samt Augenbrauen-Höckern. Farben: Iguanodon-Blau
mit Rex-Grün am Kopf. Bauplan Ornithopod."""
from lib import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Iguanodon")
IGU = load_module("Iguanodon")

PAL = dict(B["palette"])
for r in ("p", "pd", "w", "k"):
    PAL[r] = A["palette"][r]
PAL["gd"] = A["palette"]["gd"]            # Rex-Grün: Rückenstacheln + Streifen
PAL["gdd"] = A["palette"]["gdd"]
PAL["bd"] = (0.86, 0.74, 0.46)            # Hornschnabel
PAL["am"] = A["palette"]["am"]

RECIPE = hybrid(
    A, B, id="Iguanorex", plan="Ornithopod",
    head="a", spine="b", limbs="b",
    features=["b:back_plates"],
    palette=PAL,
    head_kw=dict(scale=0.95, tilt=-8, jaw_open=18, bumps=2),
    limbs_kw=dict(arms=dict(length=1.4, thick=1.45)),
    spine_kw=dict(scales_on=()),
)


def rex_skull(d):
    """Rex-Schädelhöcker (Augenbrauen, Wangen)."""
    hk = d.head
    for side, s in SIDES:
        hk.box(f"bumpPO{side}", (0.3, 0.2, 0.16), (0.42, 0.36 * s, 0.7), "gdd", stretch=False)
        hk.box(f"bumpJ{side}", (0.36, 0.1, 0.2), (0.16, 0.49 * s, 0.06), "gd", stretch=False)
        hk.box(f"jscaleK{side}", (0.9, 0.04, 0.07), (0.95, 0.335 * s, -0.22), "gdd", jaw=True, lod=LOD_DETAIL)
    hk.box("jscaleKeel", (1.2, 0.44, 0.1), (0.62, 0, -0.31), "g", jaw=True)


def beak_and_thumbs(d):
    """Hornschnabel an der Schnauzenspitze + grosse Daumenstacheln (Iguanodon)."""
    hk = d.head
    hk.box("beakU", (0.34, 0.68, 0.2), (1.8, 0, 0.3), "bd")
    hk.box("beakUh", (0.14, 0.5, 0.14), (1.96, 0, 0.14), "bd")
    hk.box("beakL", (0.3, 0.5, 0.12), (1.72, 0, -0.1), "bd", jaw=True)
    for side, s in SIDES:
        h = d.anchors[f"hand_{side}"]
        j = f"ArmLower{side}"
        d.box(f"thumbbase{side}", (0.2, 0.16, 0.2), vadd(h, (0.02, s * 0.1, 0.0)), "gdd", j)
        d.spike(f"thumb{side}", 0.2, 1.0, vadd(h, (0.04, s * 0.16, 0.05)), (0.35, s * 0.7, 0.6), "w", j)


RECIPE["extras"] = [rex_skull, beak_and_thumbs]


def build():
    return assemble(RECIPE)

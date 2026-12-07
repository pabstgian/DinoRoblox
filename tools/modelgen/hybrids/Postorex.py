"""Postorex = Postosuchus + Tyrannosaurus rex. Aufrecht laufender Krokodil-Verwandter auf vier Säulenbeinen mit
den erhabenen Rückenschilden des Postosuchus, aber mit einem gewaltigen Rex-Schädel (Brauen-Höcker, tiefer
Unterkiefer, riesige Zähne) – der erste Biss. Farben: Rex-Grün trifft Postosuchus-Sand. Bauplan Sprawler."""
from lib import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Postosuchus")
POST = load_module("Postosuchus")

PAL = mix_palettes(A["palette"], B["palette"], 0.5, take_from_b=("b", "am"))
PAL["g"] = (0.56, 0.46, 0.30)             # Postosuchus-Braun
PAL["gl"] = (0.72, 0.62, 0.42)
PAL["gd"] = A["palette"]["gd"]            # Rex-Grün: Streifen + Rückenplatten
PAL["gdd"] = (0.20, 0.17, 0.10)

RECIPE = hybrid(
    A, B, id="Postorex", plan="Sprawler",
    head="a", spine="b", limbs="b", features=[],
    palette=PAL,
    head_kw=dict(scale=1.12, tilt=-5, jaw_open=22, bumps=3, tooth_len=1.25),
    base_scale=1.0,
    spine_kw=dict(scales_on=()),
)


def rex_skull(d):
    hk = d.head
    for side, s in SIDES:
        hk.box(f"bumpPO{side}", (0.3, 0.2, 0.16), (0.42, 0.36 * s, 0.7), "gdd", stretch=False)
        hk.pyramid(f"bumpPOt{side}", (0.16, 0.14, 0.12), (0.42, 0.36 * s, 0.82), "gdd", stretch=False,
                   lod=LOD_DETAIL)
        hk.box(f"bumpJ{side}", (0.36, 0.1, 0.2), (0.16, 0.49 * s, 0.06), "gd", stretch=False)
        hk.box(f"jscaleK{side}", (0.9, 0.04, 0.07), (0.95, 0.335 * s, -0.22), "gdd", jaw=True, lod=LOD_DETAIL)
    hk.box("jscaleKeel", (1.2, 0.44, 0.1), (0.62, 0, -0.31), "g", jaw=True)


RECIPE["extras"] = [rex_skull, POST.osteoderms]


def build():
    return assemble(RECIPE)

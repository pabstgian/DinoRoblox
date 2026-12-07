"""Plesiorex = Plesiosaurus + Tyrannosaurus rex. Breiter Schildkröten-Rumpf mit vier grossen Flügel-Paddeln und
langem Schwanenhals (Plesiosaurus), der Hals trägt den wuchtigen Rex-Zahnkopf mit Augenbrauen-Höckern.
Farben: Plesiosaurus-Oliv mit orangen Platten, Rex-Grün am Kopf. Bauplan MarineReptile."""
from lib import *

A = load_recipe("TyrannosaurusRex")
B = load_recipe("Plesiosaurus")
PLE = load_module("Plesiosaurus")

PAL = mix_palettes(A["palette"], B["palette"], 0.5, take_from_b=("gd", "gdd", "b", "bd"))

RECIPE = hybrid(
    A, B, id="Plesiorex", plan="MarineReptile",
    head="a", spine="b", limbs="b", features=["b:*"],
    palette=PAL,
    head_kw=dict(scale=1.1, tilt=6, jaw_open=22, bumps=2, brow_horns=None),
)
RECIPE["spine"] = dict(RECIPE["spine"])
RECIPE["spine"]["path"] = spine_path(n_tail=3, n_body=3, n_neck=3, tail_len=1.8, body_len=3.0, neck_len=3.3,
                                     hip_x=-1.5, back_z=1.3, body_rise=0.0, body_curve=1.0, body_arch=0.15,
                                     body_w=2.4, body_h=1.38, tail_base=0.85, tail_end=0.18, tail_lift=-0.05,
                                     tail_bend=1.2, tail_flat=0.8, neck_angle=40, neck_bend=-12, neck_w=0.8,
                                     neck_end=0.6)


def rex_skull(d):
    hk = d.head
    for side, s in SIDES:
        hk.box(f"bumpPO{side}", (0.3, 0.2, 0.16), (0.42, 0.36 * s, 0.7), "gdd", stretch=False)
        hk.box(f"bumpJ{side}", (0.36, 0.1, 0.2), (0.16, 0.49 * s, 0.06), "gd", stretch=False)
    hk.box("jscaleKeel", (1.2, 0.44, 0.1), (0.62, 0, -0.31), "g", jaw=True)


RECIPE["extras"] = [PLE.flank_band, rex_skull]


def build():
    return assemble(RECIPE)
